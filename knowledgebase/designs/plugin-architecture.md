# Plugin architecture

Status: Accepted 2026-12-22 (built on Ambient, everything is a plugin); the
plugin list is a draft. Built so far: `tasks`, `messages`,
`auth`, `http`, `agents`, `decisions`, `asks`, `import`, `sessions`,
`schedule`, `jobs`, `holds`, `claims`, `policy`, `alerts`, `status`, `search` and `panel`
([the screen](panel.md), which takes the place of `web`).

| Layer | Plugins |
| --- | --- |
| Base | `store.sqlite`, `auth`, `http`, `cli`, `events`, `policy` |
| Work | `tasks`, `decisions`, `asks`, `messages`, `holds`, `claims`, `agents` |
| Automation | `schedule`, `jobs`, `alerts`, `status`, `search` |
| Clients | `sessions` (all harnesses, [why](sessions-and-harnesses.md)), `mcp`, `panel` |

- These are compiled in. An organization's own operations (its build
  gates, hosts and releases) are a separate plugin that runs as its own
  process, so this repository never needs them.
- About 20 plugins, not one per command: finer pieces turn simple queries
  into chains of calls.
- Workstream is its own server, not part of Hxo. Other agent harnesses use it too,
  and its state must outlive any one harness process.

## What the kernel holds

The database (`ambient/store`), the durable events (`ambient/events`) and the
command registry (`commands/`) are values the kernel makes and hands to each
plugin, not plugins: every plugin needs them, and a transaction or a command's
handler cannot pass through a JSON service. What a plugin adds to them leaves
with it, and its contract covers them (`cmd:NAME` for commands).

## Rules the first slice settled

- **With or without a server.** A command opens the database itself, delivers
  the events that are due, and ends; or it is sent to a server, which delivers
  events as they come. See [auth-and-server.md](auth-and-server.md).
- **`tasks` does not know `messages`.** It publishes `tasks.assigned`;
  `messages` turns that into a message.
- A service trusts the `by` it is given, so only plugins with a grant to
  call `tasks:add` can add tasks as someone.
