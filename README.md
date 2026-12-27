<div align="center">

# postgres

**A PostgreSQL database in [Kolay](https://github.com/ademcck/kolaylang), used like the built-in `sqlite`.**

[Guide](docs/guide.md) · [Examples](examples) · [For AI tools](docs/llm.md)

</div>

```
import postgres

struct User { id: int, name: str, age: int? }

let db = postgres.open()?                    // the address is in the setting DATABASE_URL
let limit = 18
let adults: List<User> = db.query("select * from users where age >= {limit}")?
let id = db.insert("users", ["name": "Ada"])?
```

Changes that count together:

```
db.transaction(t => {
    t.run("update accounts set amount = amount - {sum} where id = {from}")?
    t.run("update accounts set amount = amount + {sum} where id = {to}")?
})?
```

## Install

```sh
kolay add ademcck/postgres --allow net,env
```

It needs `net` to reach the database and `env` to read its address. It needs Kolay 0.11 or newer and nothing else, no C library and no other program. The tests run with PostgreSQL 16.

Put the address into a file named `.env` in the folder where you run your program, and never into git:

```sh
DATABASE_URL=postgres://user:password@host/database
```

Hosting services show this address in their settings.

## What you can rely on

- **Values never become a part of the query.** What is in `{}` is sent beside it. A query that was put together somewhere else does not compile.
- **Exact numbers stay exact.** A `numeric` column, such as a price, is never silently turned into a `float`.
- **Encrypted, and the server is checked.** Only a database on your own computer is reached without encryption, or one where you ask for it with `?sslmode=disable`.
- **The password stays secret.** It is not in errors, not in a printed value, and is only sent to old servers that ask for it as it is.
- **Made for web servers.** Many tasks can use one `Db`. It keeps a few connections open, replaces lost ones, and stops commands that take too long.

## What is not there yet

- `copy`, `listen` and `notify`
- Reading a large result piece by piece, all rows come at once
- Signing in with a certificate, Kerberos or a cloud token

## Tests

They need `initdb` from PostgreSQL and `openssl`, and start a server of their own:

```sh
cd tests
sh server.sh /tmp/postgres-test         # prints the two settings to use
kolay test main.kly
```

## License

[MIT](LICENSE-MIT) or [Apache 2.0](LICENSE-APACHE), as you like.
