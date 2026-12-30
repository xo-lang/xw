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
5. Nothing is typed into the tab. Its settings (`settings.json` in that folder, beside its
   owner's own) make it run `xw hook-run claude` at each step, so it hears answers, notes
   and messages as every agent does, and `xw wake-run` wakes it when it is idle
   ([sessions-and-harnesses.md](sessions-and-harnesses.md)). That service must run on
   the machine. With a real session it took 4 to 10 seconds, also in auto mode (2026-12-29).

## Blocked, and why

Each says what to do: Crosswalk is not running, or lets no program interrupt its tabs;
Claude is signed out (looked at every 5 minutes); no report in 2 minutes, for
instance because Claude asks whether to trust the folder; the tab was closed, or Claude
ended in it; the approved hours are over.

## The end

- `done` closes nothing: the owner may want a change. `project start NAME NOTE` lets the same
  session go on while the approved hours last. A done project takes no place in `max`.
  After those hours, a restart of `project-run` or the closing of its tab, the same command
  asks for a new approval, and the conversation goes on in a new tab.
- `cancelled` interrupts the session at once.
- `xw brief` then offers to close the tabs, at most once a day, and says how many files are
  not committed. The assistant asks, and calls `project_close` after a yes.
- The machine closes the tab it opened, never while the session works, and the group when
  nothing else is in it. No file is deleted. The machine keeps the conversation's number (`tab.json`).

## Limits

- The tab gets no key to Crosswalk's API, with which it could type into the others
  (`crosswalk_key: false`). A Crosswalk from before 2026-12-29 gives it one all the same. Without it,
  hooks of the owner's that call Crosswalk do nothing in these tabs.
- Claude Code shows "stop hook problem" when news came just as it finished. Nothing is wrong.
- A restart of `project-run` forgets the approval: the tab stays, and the project is
  blocked, or done, until it is started and approved again.
- Only Claude Code, and only one tab for a project, until teams start their workers.
- The words Claude Code shows are how the trust question is known. When a new version
  words it differently, the reason is less exact.

## Alternatives

- Typing answers into the tab, as it was for a day: a second way to do what messages do, and
  it depended on what the screen looked like.
- `claude -p` only: no way to follow or steer it from the Claude app.
- A plugin inside Crosswalk: it would tie Workstream to one terminal. Another one is
  another `terminal` here.
