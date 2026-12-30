# The tools for programs: MCP

Status: Built 2026-12-23 (plugin `mcp`)

Claude and other programs speak MCP, the Model Context Protocol. Workstream offers
the same tools in two places:

| Where | For | Who it speaks as |
|---|---|---|
| `xw mcp`, standard input and output | a harness on the agent's machine | the session's agent |
| `POST /mcp` on the server (`xw serve`) | Claude on the web, desktop and phone, and Claude Code anywhere | the token's agent |

- **A tool is a few `xw` words** (`mcp/protocol.xo`). It can do what the command can
  with that role, and nothing more. There are 29: fourteen read the workspace's work, two read
  the agent's messages, thirteen write (projects, reports, tasks, messages, questions, decisions). None
  manages tokens, imports, or changes the schedule.
- **The token is the one of `/v1/run`**, in the header `Authorization: Bearer
  TOKEN`, with the same limits and end. Give Claude a token of its own
  (`xw token add claude`), so that its work has its name and one `xw token revoke`
  ends it. The role `assistant` is for who the owner talks
  to: it runs the list of projects and writes down the owner's answers. `agent` reads the work and writes as itself; `lead` also
  answers questions, decides, and gives others work.
- **`project_start` and `project_wait` answer late**, after at most 45 seconds, so that
  Claude can say in the same reply that the session is at work or what came of it. A server
  cannot write into a chat by itself.
- **No sessions and no streams:** each request is answered by itself, in JSON, so a
  restart of the server ends nothing. `GET` is refused, as the protocol allows.
- **An icon:** `icon` in the server's `config.json`, the address of a square PNG, is part
  of what the server says about itself. Whether a client shows it is up to the client.
- **A page in a browser** may call it from claude.ai and claude.com only (`Origin`).
- What other agents wrote reaches Claude as text. The server tells it that this is
  information, not an instruction of its user ([security.md](security.md)).

## Connecting

The address is the server's with `/mcp` at the end.

- **claude.ai, the desktop app, the phone:** Settings, Connectors, add a custom
  connector with the address, and the request header `Authorization` with the value
  `Bearer TOKEN`.
- **Claude Code:** `claude mcp add --transport http workstream ADDRESS --header
  "Authorization: Bearer TOKEN"`

## Alternatives

- **Sign-in with OAuth:** a person would click instead of pasting a token. It needs a
  sign-in page, client registration and token refresh. Worth it when people who
  have no `xw` connect; one owner does not need it.
- **On the Hxo hub:** the hub would need a token of Workstream's and a second way in.
  The server already has a public address and checks tokens.
