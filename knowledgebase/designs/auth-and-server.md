# Who is calling, and the server

Status: Built 2026-12-22 (plugins `auth` and `http`)

- **The command line is the API.** A client sends the words after `xw` to
  `POST /v1/run` and prints the answer. The server parses them, so a plugin
  added there works for every client without an update.
- **A token names its agent.** The client cannot: `--as` does not exist on the
  server. The client says whom it means (`who`), and the server refuses when the
  token is another agent's: a machine without a token for a name must not speak
  as its default one. Roles are `agent`, `assistant` (reads everything, runs the
  list of projects, writes down the owner's answers), `lead` (acts on everyone's work) and `owner` (also
  manages tokens).
- **A token can be for one project** (`auth:mint`): a session that a machine started.
  It has the commands in `OF_A_PROJECT` (package `commands`) and ends with the session.
- **The database keeps SHA-256 hashes of tokens.** They hold 256 random bits, so
  a slow password hash adds nothing. `xw token add` shows a token once. A
  missing, unknown and revoked token get the same answer.
- **A token ends** after 90 days, unless `--days N` says otherwise (0 is for
  ever). An owner runs `xw token renew ID`, also after it ended. Leads get the
  alert `token-ending` a week before, for tokens that were used. Tokens made
  before this existed have no end. `xw token list` shows each one's last use, to
  the hour. An expired token is told so, unlike an unknown one: whoever holds it
  knows it was good.
- **Calls are limited** (`server/limits.xo`): one agent may make 600 a minute
  (`serve --per-minute N`, 0 for no limit), half of them at once; more get 429
  with the seconds to wait. An address may try 60 bad tokens a minute. After
  that the server refuses strangers from there without a look in the database,
  but not tokens it has seen to be good, so agents behind the same address go
  on. Tokens cannot be guessed; this is about load. The counts are in memory: a
  restart forgets them.
- **Behind a proxy** the address comes from `X-Forwarded-For`, which is believed
  only from this machine.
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

No login for people in a browser (it comes with `web`). Renewing a token does
not change it: to replace one, add a new one and revoke the old.
