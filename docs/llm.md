# The package `postgres` for PostgreSQL

For AI tools that write Kolay. Read [Kolay's own page](https://github.com/ademcck/kolaylang/blob/main/docs/llm.md) first. Add the package with `kolay add ademcck/postgres --allow net,env`.

```
import postgres

struct User { id: int, name: str, age: int? }

let db = postgres.open()?                                              // DATABASE_URL, also from .env
db.migrate(["create table users (id bigint generated always as identity primary key, name text not null, age int)"])?
let id = db.insert("users", ["name": "Ada"])?                          // gives the primary key
let limit = 18
let adults: List<User> = db.query("select * from users where age >= {limit}")?
let user: User? = db.one("select * from users where id = {id}")?       // none if there is no row
let count: int = db.one("select count(*) from users")?
let changed = db.run("update users set age = {limit} where id = {id}")?
db.transaction(t => {                                                  // all or nothing, use 't' inside
    t.run("delete from users where id = {id}")?
})?
```

## All functions

```
postgres.open(url: str = "", size: int = 10, timeout: float = 30.0, wait: float = 10.0, trust: str = "") -> Db!
postgres.code(error: str) -> str                    // postgres.code("{e}") == "23505" is a value that already exists
struct postgres.Db
    .run(self, q: sql.Query) -> int!
    .query<T>(self, q: sql.Query) -> List<T>!
    .one<T>(self, q: sql.Query) -> T!
    .raw<T>(self, text: str) -> List<T>!
    .insert<T>(self, table: str, row: T) -> int!
    .script(self, text: str) -> void!
    .transaction(self, work: fn(Session) -> void!) -> void!
    .tables(self) -> List<str>!
    .migrate(self, steps: List<str>, name: str = "app") -> int!
    .close(self)
struct postgres.Session                             // the 't' of a transaction
    .run  .query  .one  .raw  .insert  .script      // as above
```

## Rules

- Write the query as a text in the call, with values in `{}`. Do not write `$1` or `?`, and no quotes around `{}`. A text from a variable does not compile. A part of a text: `like {"%{word}%"}`. A list: `= any({ids})`.
- The type of the result has to be written on the left.
- There is no `begin` and no `commit`. `transaction` gives nothing back, set a `let mut` variable of the outside in it.
- `numeric` is read as `str`, never as `float`. Give money as text: `{"19.90"}`. For a float write `x::float8` in the query. `avg(x)` and the `sum` of a `bigint` are `numeric`.
- `timestamptz` and `date` fit `date.Date`, in UTC. `jsonb` fits structs, lists, maps and `json.Value`. `bytea` is `List<byte>`. `int[]` is `List<int>`.
- Never write the address with its password into the code. It belongs into `DATABASE_URL`.
- One `Db` for the whole program is enough, it can be used by many tasks and handlers.
