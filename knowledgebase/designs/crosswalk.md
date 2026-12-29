# Sessions in tabs of Crosswalk

Status: Built 2026-12-29 (`client/tab.xo`, `xw project close`, the MCP tool
`project_close`). Read [projects-solo-team.md](projects-solo-team.md) first.

A solo's session can be Claude Code in a tab of Crosswalk instead of `claude -p` in the
box. Its owner can look in, steer it and answer it, on the Mac and in the Claude app (Remote
Control). A model in the machine's `projects.json` says so:

    "claude": {"run": ["/Users/me/.local/bin/claude"], "terminal": "crosswalk"}

| | In the box (`terminal` left out) | In a tab (`"terminal": "crosswalk"`) |
|---|---|---|
| Good for | routine work, alone | work to follow and steer |
| Kept to its folder | yes | no: it can do what its owner can, and asks as Claude Code is set to |
| Model sign-in | a token in `secrets` | the owner's own `claude auth login` |
| A question | ends the session; the next one reads the reports | the same session waits, and remembers |

## What happens

1. The approval is the same. The phone says that the session is not kept to its folder.
2. `claude auth status` must name a claude.ai login: Remote Control takes no other.
3. A group with the project's name and folder is made, and a tab `NAME-1` in it. The tab
   runs a script in `~/.local/state/xw/tabs/NAME/`, where the project's token is too, so
   Crosswalk never sees the token. If Crosswalk runs it again (after a restart of the Mac),
   it resumes the conversation.
4. The session reports with the `xw` in that folder, first of all that it is underway.
5. An answer, or `project start NAME NOTE`, is typed into the tab once its prompt is empty.
   Never into a question: Enter there would allow something.

## Blocked, and why

Each says what to do: Crosswalk is not running, or lets no program write to its tabs;
Claude is signed out (looked at every 5 minutes); no first report in 2 minutes, for
instance because Claude asks whether to trust the folder; the tab was closed, or Claude
ended in it; the approved hours are over.

## The end

- `done` closes nothing: the owner may want a change. `project start NAME NOTE` lets the same
  session go on while the approved hours last. A done project takes no place in `max`.
- `cancelled` interrupts the session at once.
- `xw brief` then offers to close the tabs, at most once a day, and says how many files are
  not committed. The assistant asks, and calls `project_close` after a yes.
- The machine closes the tab it opened, never while the session works, and the group when
  nothing else is in it. No file is deleted, and `claude --resume` still has the
  conversation.

## Limits

- Crosswalk gives every tab a key to its API, with which a session can type into the
  others. A choice for each session is being made in Crosswalk.
- A restart of `project-run` forgets the approval: the tab stays, and the project is
  blocked until it is started and approved again.
- Only Claude Code, and only one tab for a project, until teams start their workers.
- The words Claude Code shows are how a free prompt and the trust question are known.
  When a new version words them differently, an answer waits, or the reason is less exact.

## Alternatives

- `claude -p` only: no way to follow or steer it from the Claude app.
- A plugin inside Crosswalk: it would tie Workstream to one terminal. Another one is
  another `terminal` here.
