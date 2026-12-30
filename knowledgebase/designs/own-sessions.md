# The owner's own sessions

Sessions of Claude Code and agy that the owner opened themself, in a window of their own. They are no
projects: they have no goal, are never done, and Workstream starts and closes none of them. In xw they are
`window`s, with names that start with `my-`.

There are two steps, and the owner takes the second one.

1. **Seen.** `xw project-run` tells Workstream every 5 seconds which are open on its machine: name, folder,
   program, and whether each is busy. Nothing that was said in them. `xw window list` shows them to a lead and the
   owner's assistant, and Cordove under "Your sessions".
2. **Connected.** `xw window connect NAME` asks the owner on their phone, through the program `connect` in
   `projects.json` (`broker approve-connect` in cordove, which says in its own words what it allows). From
   then on the assistant and the owner write to it (`xw msg send my-shop ...`), its answers come back as
   messages, and `xw window show` tells its last steps, with keys hidden as in `xw project look`.

`xw window disconnect` takes it back. There is no interrupting, no other model and no closing: for that
a session has to be a project.

## Whose word counts

The machine keeps which sessions are connected (`~/.local/state/xw/windows.json`), by the conversation's id, and
sends and shows nothing of another one, whatever Workstream says. The approval outlives the program and
the window: the same conversation, opened again, is still connected. That file is no secret and no lock: whoever
can write it as this user can also write to those sessions directly.

## How a message goes

Nothing is set up in the session: no hooks, no rules, no `xw`.

- **Claude Code**: `~/.claude/sessions/PID.json` names each session, its state and the socket on which it
  takes messages of other programs. Claude treats such a message as from another program, not as its user's own: it
  answers and works, and may ask at its screen before something risky.
- **agy**: the open window's own service (`GetAllCascadeTrajectories`, `SendUserCascadeMessage`), as in
  [crosswalk.md](crosswalk.md). There it counts as the user's message. The window is known once an agent in it has
  run an xw command. agy does not tell which conversations are on a screen, so those count in which the owner
  wrote within 48 hours and that are not archived.

Neither is an API. A version that changes it loses the list or the messages, and nothing else.

The message carries `Workstream message #N`. The machine finds that in the session's own record, and what
follows says how far it is: **delivered** when it was handed over, **read** once the model has gone on,
**answered** with the last thing it says in that turn. When the owner stops it or writes something else first,
no answer is passed on, for what it says then is about something else. After a day nobody waits any more.
Several messages that one turn answers get the answer once.
