# Who is calling, and the server

Status: Built 2026-12-22 (plugins `auth` and `http`)

- **The command line is the API.** A client sends the words after `xw` to
  `POST /v1/run` and prints the answer. The server parses them, so a plugin
  added there works for every client without an update.
- **A token names its agent.** The client cannot: `--as` does not exist on the
  server. Roles are `agent`, `lead` (acts on everyone's work) and `owner` (also
  manages tokens).
- **The database keeps SHA-256 hashes of tokens.** They hold 256 random bits, so
  a slow password hash adds nothing. `xw token add` shows a token once. A
  missing, unknown and revoked token get the same answer.
- **Plain HTTP stays on the machine.** `serve` listens on loopback unless
  `--wide` is given; put a TLS proxy in front. A client refuses to send its
  token over `http` beyond loopback unless `allow_http` is set, and follows no
  redirect.
- **`serve` is a local command:** a server refuses to run it for a client.

## Without a server

`xw` opens the database file itself, and `--as` is believed: whoever can write
the file can change everything anyway. `owners` and `leads` in the
configuration give the roles.

## The first owner

On the server's machine: put your name in `owners`, then
`xw --as NAME token add NAME --role owner`.

## Not done

No limit on requests per client, no token expiry, no login for people in a
browser (it comes with `web`).
