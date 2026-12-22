# Plugin architecture

Status: Accepted 2026-12-22 (built on Ambient, everything is a plugin); the
plugin list is a draft. Built so far: `tasks` and `messages`.

| Layer | Plugins |
| --- | --- |
| Base | `store.sqlite`, `auth`, `http`, `cli`, `events`, `policy` |
| Work | `tasks`, `decisions`, `asks`, `messages`, `claims`, `agents` |
| Automation | `schedule`, `jobs`, `alerts`, `status`, `notify` |
| Clients | `harness.claude`, `harness.agy`, `harness.hxo`, `mcp`, `web` |

- These are compiled in. An organization's own operations (its build
  gates, hosts and releases) are a separate plugin that runs as its own
  process, so this repository never needs them.
- About 20 plugins, not one per command: finer pieces turn simple queries
  into chains of calls.
- xw is its own server, not part of Hxo. Other agent harnesses use it too,
  and its state must outlive any one harness process.

## What the kernel holds

The database (`ambient/store`), the durable events (`ambient/events`) and the
command registry (`commands/`) are values the kernel makes and hands to each
plugin, not plugins: every plugin needs them, and a transaction or a command's
handler cannot pass through a JSON service. What a plugin adds to them leaves
with it, and its contract covers them (`cmd:NAME` for commands).

## Rules the first slice settled

- **One process per command** for now: it opens the database, runs the
  command, delivers the events that are due, and ends. A delivery that fails
  waits for the next command. A server comes with `http`.
- **Identity is claimed, not proven:** `--as NAME`, with leads listed in the
  configuration. Anyone who can write the database file can be anyone. `auth`
  must come before a server listens.
- **`tasks` does not know `messages`.** It publishes `tasks.assigned`;
  `messages` turns that into a message.
- A service trusts the `by` it is given, so only plugins with a grant to
  call `tasks:add` can add tasks as someone.
