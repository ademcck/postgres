# Guide

## Opening

```
let db = postgres.open()?                                             // reads DATABASE_URL, also from the file .env
let db = postgres.open("postgres://ada:secret@db.example.com/shop")?  // only for a try, a password does not belong into code
```

Special characters in the password are written with `url.encode(password)`.

| Setting | Meaning |
|---|---|
| `size: 10` | The largest number of connections. All programs together must stay below what the server allows. |
| `timeout: 30.0` | How many seconds a command may take. Then the server is told to stop it. `0.0` is without end. |
| `wait: 10.0` | How long to wait for a connection, a new one or a free one. |
| `trust: ""` | The certificate of a server that uses its own, as PEM text: `trust: fs.read("ca.pem")?`. Amazon RDS and Supabase offer theirs for download. |

At the end of the address you can write `?sslmode=disable` for a server in your own network without encryption, for example between containers. `application_name` and `options` are passed on. `channel_binding` is accepted and has no effect, the certificate of the server is always checked instead.

One `Db` is enough for a whole program. It can be used in many places and tasks.

## Asking

```
let users: List<User> = db.query("select * from users where city = {city}")?
let user: User = db.one("select * from users where id = {id}")?       // no row is an error
let maybe: User? = db.one("select * from users where id = {id}")?     // no row is none
let count: int = db.one("select count(*) from users")?
let pairs: List<(int, str)> = db.query("select id, name from users")?
let row: Map<str, json.Value> = db.one("select * from users limit 1")?
```

The type on the left decides how a row is read: a struct by the names of the columns, a tuple by their order, any other type from a single column. An empty column takes the default of the field. The type always has to be written.

Do not put quotes around `{}`. For a part of a text write `like {"%{word}%"}`, for a list `where id = any({ids})`. PostgreSQL finds the type of a value from its place. Where it cannot, name it: `select {n}::int`.

The names of tables and columns cannot be values. For a query that is made elsewhere there is `db.raw(text)?`. Never put anything from outside into it.

## Changing

```
let changed = db.run("update users set city = {city} where id = {id}")?
let id = db.insert("users", User(name: "Ada"))?
let id: int = db.one("insert into orders (item) values ({item}) returning id")?
db.script("create table a (x int); create table b (y int)")?
```

`insert` takes a struct or a map. Fields that are `none` are left to the database. It gives the primary key if that is a single whole number, otherwise 0.

## Changes that count together

```
let mut order = 0
db.transaction(t => {
    order = t.insert("orders", ["customer": customer])?
    for item in items { t.run("insert into items (order_id, name) values ({order}, {item})")? }
})?
```

If the function fails, nothing of it stays, and the error is passed on. `fail "..."` inside does the same on purpose. If a command failed and the function goes on anyway, `transaction` fails too, because PostgreSQL keeps nothing after an error.

Inside, use `t` and not `db`: `db` would take another connection, which does not see the changes. A transaction that does nothing for 60 seconds is ended by the server.

## Steps for the tables

```
db.migrate([
    "create table notes (id bigint generated always as identity primary key, text text not null)",
    "alter table notes add column done bool not null default false",
])?
```

Each step runs once and is remembered in the table `_steps`. Never change a step that has run somewhere, add a new one at the end. Several programs can start at the same time.

## Types

| PostgreSQL | Kolay |
|---|---|
| `smallint`, `int`, `bigint` | `int` |
| `real`, `double precision` | `float` |
| `numeric` | `str`, or `int` if it is whole. For a `float` write `price::float8`, then it may be rounded. |
| `bool` | `bool` |
| `text`, `varchar`, `uuid`, `inet`, `interval` and others | `str` |
| `date`, `timestamp`, `timestamptz` | `date.Date`, or `str` |
| `bytea` | `List<byte>` |
| `json`, `jsonb` | your own struct, list or map, or `json.Value` |
| arrays such as `int[]` | `List<int>`, with `List<int?>` if some can be missing |
| an enum made with `create type` | an `enum` with the same names |

- **Money:** store it as `numeric`, give it as a text such as `"19.90"`, let the database calculate, and read it as `str`. Another way is whole cents in an `int`. `sum` of a `bigint` and `avg` are `numeric` too.
- **Dates:** `timestamptz` is the best choice, it keeps the moment. The date comes back in UTC, `d.to_zone("Europe/Istanbul")?` turns it into local time. `timestamp` has no zone, so the clock time in UTC is stored. `date` takes the day as it is on the calendar of the given date.
- **json:** a `str` that is given to a `jsonb` column is stored as a json text. If the text already is json, write `{text}::text::jsonb`.
- **Floats:** `NaN` and infinite values are stored as null, because Kolay writes them so in json. Reading them is an error, unless you read a `str`.
- Lists and structs in a `text` column are stored as json, as `sqlite` does.

## Errors

They start with `postgres: ` and end with the code of PostgreSQL, if it has one:

```
match db.insert("users", ["mail": mail]) {
    ok(id) => print("welcome")
    err(e) => {
        if postgres.code("{e}") == "23505" { print("this address is taken") } else { fail "{e}" }
    }
}
```

| Code | Meaning |
|---|---|
| `23505` | The value already exists |
| `23503` | It points to a row that does not exist, or something still points to it |
| `23502` | A value is missing |
| `40001`, `40P01` | Two transactions got into each other's way, try again |

[All codes](https://www.postgresql.org/docs/current/errcodes-appendix.html). What PostgreSQL reports as details is left out, because it repeats what is stored in the row.

If a connection is lost in the middle of a command, nobody knows whether the command still ran. So it is not repeated on its own.

## Coming from sqlite

| `sqlite` | `postgres` |
|---|---|
| `sqlite.open("app.db")?` | `postgres.open()?` |
| `query`, `one`, `run`, `insert`, `script`, `raw`, `tables` | the same |
| `db.begin()?` ... `db.commit()?` | `db.transaction(t => { ... })?`, because `db` has several connections |
| `let rows = db.query(...)?` without a type | write the type: `let rows: List<Map<str, json.Value>> = ...` |
| `integer primary key` | `bigint generated always as identity primary key` |
| a price in a `real` column | `numeric`, read as `str` |
| `insert or replace` | `insert ... on conflict (id) do update set ...` |

## With a pooler

It works behind PgBouncer and the poolers of hosting services, also in transaction mode, because it leaves nothing behind in a connection. `set` in `db.run` only reaches one of the connections, use `set local` in a transaction.
