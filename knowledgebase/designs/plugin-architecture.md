# Plugin architecture

Status: Proposed. The owner decided on 2026-12-22 that xw is built on
Ambient and that everything is a plugin; the plugin list is a draft.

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

## Needed from Ambient

Plugins that do I/O in their handlers (accepted and prototyped there),
typed service contracts, permissions per plugin, safe unmount, and durable
events (not designed yet).
