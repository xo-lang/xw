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

## Gemini

agy (Google's Antigravity on the command line) runs in a tab the same way:

    "gemini": {"run": ["/Users/me/.local/bin/agy"], "harness": "agy", "terminal": "crosswalk"}

Its own `--model` in `run` picks another one than its owner's default (`agy models`). What differs:

| | Claude Code | agy (1.6.6, tried 2026-12-30) |
|---|---|---|
| Followed from a phone | the Claude app | Antigravity, or its web page |
| Signed in | `claude auth status` | `agy login --status` |
| Commands | as its owner set it | `auto` mode: in agy's own sandbox, without a network; it asks before a risky one runs outside. Only this project's `xw` runs outside without asking |
| Trust in the folder | asked in the tab, once | given with the approval, which says so |
| The conversation's id | chosen here | chosen by agy; its first hook writes it to `session` in the tab's folder (`hook-run agy --tab`) |
| Hooks | in `settings.json` | `hooks/.agents/hooks.json` in the tab's folder, added with `--add-dir` |
| Its helper agents' tokens | counted | not counted: its record does not name them |

- All settings are for the session (`--settings`): nothing in its owner's `~/.gemini` changes, but that
  each project of ours is one of agy's too, a small file `~/.gemini/config/projects/xw-NAME.json`
  (`--project`). We write it at a start and remove it with the tab, and touch no other. (With
  `--new-project` agy makes one with an id that only it knows, which stayed for ever.) The default
  project may bring other folders, which the session could then write to.
- `--no-server`, always: agy's server goes on with every interrupted conversation.
- Remote Control is typed (`/remote-control on`), the only thing that is: started with
  `--remote-control`, agy forgets what `--prompt-interactive` told it (1.6.6), and the first real
  project stood still. It is typed while the first hook waits for it (the file `follow`), for at any
  other time a question for permission could be open, which the Enter would answer with yes.
- agy's own shared server (`agy remote-control start`, then `agy --server`) is not used: it goes on
  with every interrupted conversation, and whether it keeps to the settings of one session was not tried.
- The session may not write to the tab's folder: hooks run outside the sandbox.

### In the agy that is open already

When its owner has an agy open, the session is a conversation in it (`client/join.xo`, tried
2026-12-30), and has no tab: one instance in Antigravity's list. `"join": false` in the model
always opens a tab.

- An open agy is known when an agent in it has run an `xw` command, which notes its address and
  token (`~/.local/state/xw/sessions`). Of several, the one noted last. The agy of another
  project's tab is not one.
- It is started with `agy agentapi new-conversation`, agy's own command, and goes on by a message.
  The folder and the hooks come with an agy project, `~/.gemini/config/projects/xw-NAME.json`.
- **That window's permissions hold, not ours**: with "always proceed" it asks nothing. The approval says so.
- Its hooks say whether it works (`state`). A conversation that a person starts in the same agy
  project is theirs: the hooks ignore it (`joined` has the id of ours).
- The window closed: the project is blocked, and started again it goes on in a tab, or in
  another open agy. Cancelled: `CancelCascadeInvocation`, and the window stays. `project close`
  archives the conversation (`UpdateConversationAnnotations`; nothing is deleted) and removes our
  agy project; a new start brings both back.
- agy's id for a model is needed: `--model` in `run`, else the one its owner chose in agy.

## What happens

1. The approval is the same. The phone says that the session is not kept to its folder.
2. `claude auth status` must name a claude.ai login: Remote Control takes no other.
3. A group with the project's name and folder is made, and a tab `NAME-1` in it. The tab
   runs a script in `~/.local/state/xw/tabs/NAME/`, where the project's token is too, so
   Crosswalk never sees the token. If Crosswalk runs it again (after a restart of the Mac),
   it resumes the conversation.
4. The session reports with the `xw` in that folder, first of all that it is underway.
5. Nothing is typed into the tab (but for one word to agy, see above, and one fixed line after a stop, see below). Its settings (`settings.json` in that folder, beside its
   owner's own) make it run `xw hook-run claude` at each step, so it hears answers, notes
   and messages as every agent does, and `xw wake-run` wakes it when it is idle
   ([sessions-and-harnesses.md](sessions-and-harnesses.md)). That service must run on
   the machine. With a real session it took 4 to 10 seconds, also in auto mode (2026-12-29).

## What it is told

The first message is only the goal (and, later, what its owner wants now). How it works and reports are
standing rules (`rules` in the tab's folder): `--append-system-prompt-file` for Claude Code, and for agy
`hooks/.agents/rules/xw.md`, always on. A conversation that a person starts in the same agy project
gets those rules too. The approval shows the message and the rules.

`xw project add NAME --waits` has no goal: the session opens with "Wait for your tasks." and does nothing, and
its owner gives it the tasks there. It is underway ("waits for your tasks"), and its silence is not taken for
stuck until its first report. In agy it runs `xw inbox` once, without which no message could reach it.
Only for a model in a tab. Tried with Claude and with agy, in a tab and in an open window, 2026-12-30.

## Stopping its step for a message

A message waits for the step that the session is in, which can take minutes: hooks run only
between steps. `xw msg send NAME --now TEXT` (its owner or their assistant only) stops that step, and the
session reads the message at once, with its conversation intact. Tried with both 2026-12-30.

- Claude Code: Crosswalk's interrupt, then one fixed line is typed. After a stop Claude goes on only for its
  own user, and what comes by its messaging socket is not that. The message itself comes by the hook.
- agy: `CancelCascadeInvocation`, and once the step has ended (it answers 500 before) a message.
- At most 3 tries, 15 s apart, by the program that watches the session (`break_in` in `client/join.xo`).

## Another model

`xw project set NAME --model M` while its session runs (`client/swap.xo`, tried with both 2026-12-30):

- **The same program** (the two models differ in nothing but `--model`): the same conversation goes on, and nobody is
  asked, for it may do what it could before. A step it is in is stopped, and it is told to go on.
- **Another program**: the session is stopped and its tab closed. A new start waits for the owner's
  approval. Each program's conversation is kept (`others` in `tab.json`), so going back resumes the old one.
- A model that the machine does not have, or agy does not know: the project keeps the one it had, and
  whoever asked reads why.
- Claude Code gets a new tab with `--resume` and the new `--model`, only after the old process has ended:
  its last hook would otherwise say that the new session is gone, and nothing would wake it.
- agy takes the model with a message, for that message only (`requestedModel`). So it goes with every one
  that we send (the file `model` in the tab's folder, also read by `wake-run`). **What a person types in agy itself
  runs on the model chosen there.**

## Where it runs

`project-run` tells Workstream what its machine has (`starts offers`): its models, and the folder its projects are in
(the first of `new_in`, else of the `folders` that end in /). So `--machine` is needed only when several have the
model, and `--folder` may be a name in that folder, or left out: then it is the project's name. The answer says the
whole path, and so does the approval, which still decides (`projects/place.xo`).

## Handing the work over

`xw project handover NAME --model M` (`projects/team.xo`; `project_handover` for the Assistant), tried with both
2026-12-30, each way. For when a model is too slow, or cannot be changed:

- The new session is a project of its own, `NAME-2`, `part_of` the other: its own approval, tab, model and
  end. So everything true of a session is true of it. It opens with "Wait for your tasks."
- When its tab is open, Workstream stops the first one and tells it to brief the new one with
  `xw project tell NAME-2 "..."`. The first project then waits for the second, and costs nothing. `tell` works
  only inside a team; a session still writes to nobody else.
- The first leads: it answers questions, is woken when the work is done, checks it, and reports. It cannot
  report done while the other is at work. The owner hears of the project once, from its lead; of a
  worker only when that is blocked.
- A message inside the team is read once its session reports or writes after it was given it: nobody has to
  answer or ack it. One of the owner's is read when it is answered.
- `xw project promote NAME-2` swaps the two, without an approval: nobody gets a right they did not have.
- **A lead that does not answer is not waited for.** Gone, or no briefing after 5 minutes: the new one leads, gets the goal,
  and reads the rest with `project show`. No look at the result after 10 minutes: Workstream reports the project
  done, and says that nobody checked it.
- The end of the lead's project ends its workers', and closing one closes the tabs of all.
- The new session does not count against `max`: the first one stands still for it.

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
- A wish to close stays until the machine has closed the tabs or says why not (`starts tabs --kept`): other
  news of them, such as files not committed, does not undo it.
- The machine closes the tab it opened, never while the session works, and the group when
  nothing else is in it. No file is deleted. The machine keeps the conversation's number (`tab.json`).

## Limits

- The tab gets no key to Crosswalk's API, with which it could type into the others
  (`crosswalk_key: false`). A Crosswalk from before 2026-12-29 gives it one all the same. Without it,
  hooks of the owner's that call Crosswalk do nothing in these tabs.
- Claude Code shows "stop hook problem" when news came just as it finished. Nothing is wrong.
- A restart of `project-run` forgets the approval: the tab stays, and the project is
  blocked, or done, until it is started and approved again.
- Only Claude Code and agy, and only one tab for a project, until teams start their workers.
- The words on the screen are how a trust or permission question is known. When a new version
  words it differently, the reason is less exact.

## Alternatives

- Typing answers into the tab, as it was for a day: a second way to do what messages do, and
  it depended on what the screen looked like.
- `claude -p` only: no way to follow or steer it from the Claude app.
- A plugin inside Crosswalk: it would tie Workstream to one terminal. Another one is
  another `terminal` here.
