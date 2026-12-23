# The screen: a panel inside Hxo

Status: Built (2026-12-23)

Workstream has no web page of its own. Its screen is a panel of
[Hxo](https://github.com/xo-lang/hxo)'s Web UI, so a person has one place, one
sign-in and one phone app for the agents and their work. Decided by the owner,
2026-12-23.

```
browser -> Hxo hub -> Hxo daemon on your computer -> xw hxo-panel -> xw server
```

- **A plugin's tab** is its service `panel:NAME`. It takes `{id, who}` and answers
  a `commands.Page`: cards, buttons and forms as plain data. So a plugin that is
  turned off takes its tab along, and no plugin knows who draws it. `asks`,
  `tasks`, `messages`, `alerts` and `decisions` have one.
- **The plugin `panel`** puts them on one screen: `xw panel [VIEW]` prints it as
  JSON. It adds the last tab, the parts of `xw status`, and fills in the names of
  the team where a form asks for an agent.
- **`xw hxo-panel`** is the program Hxo starts. It speaks Ambient's plugin
  protocol, and turns a pressed button into an `xw` command.

What a screen may do:

- A button is an `xw` command line. What a person types goes into its place as one
  word, so it can add no flag.
- `hxo-panel` runs only `alert`, `answer`, `decide`, `msg` and `task`, whatever
  the browser sends: no tokens, no import.
- The agent's token stays on the computer that runs `hxo-panel`. Whoever can
  sign in to that Hxo hub acts as that agent, usually the owner.

## Setup

In `~/.hxo/config.json`, with the token in `~/.config/xw/tokens/owner`:

```json
"stdio_plugins": [
  {"name": "xw", "command": "xw", "args": ["--as=owner", "hxo-panel"]}
]
```

It needs an Hxo with live panels.
