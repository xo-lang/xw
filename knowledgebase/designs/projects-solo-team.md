# Projects, run by a solo or a team

Status: Steps 1 to 3 built 2026-12-29 (plugin `projects`, role `assistant`, MCP tools,
`xw project-run`); teams that start their workers proposed

The owner talks to one assistant, by voice or text. It starts work, and says
how work is going. The work itself is done by one session, or by a lead with
workers. This names those parts, and says what Workstream needs for them.

It replaces the parts "Left out on purpose" and `projects` of
[skills-and-started-sessions.md](skills-and-started-sessions.md). Its rules about
what a machine may run stay.

## The words

| Word | Means |
|---|---|
| **Workspace** | everything in one Workstream: all projects and agents |
| **Project** | one piece of work with a goal and an end |
| **Solo** | a project that one session does |
| **Team** | a project with a lead, who hands out its tasks, and workers |
| **Assistant** | who the owner talks to, about the whole workspace. It does no project work |

Someone who only talks to the assistant needs none of the other words.

"Team" has meant all agents until now. That becomes "workspace" in the help, the
MCP tools and these designs. The code's own names can follow later.

## Examples

"Have a solo fix the login bug." The assistant adds a project with that goal. One
session starts, works, and reports. The project is done.

"Put a team on the redesign, a strong model leading and two fast ones working."
A lead starts, writes the tasks and starts its workers. It checks what they
did and reports for the project.

"What is going on?" The assistant reads the brief: what is blocked on the owner
first, then what is done, underway and waiting.

## Projects

The plugin `projects` holds a project's name, goal, [state](#states), its folder on a machine, its members and its reports. Tasks and
questions get an optional project.

- **Solo or team is not a setting.** A project with a lead is a team. So a solo
  that grows becomes a team when a lead is added, and nothing is moved.
- A session that is handed over makes a team of two: [crosswalk.md](crosswalk.md#handing-the-work-over).
- A task without a project works as it does today.
- One that repeats at set times each day: [repeating-projects.md](repeating-projects.md).

## States

Each word ends the sentence "the project is ...", and says who acts next. A state
that changes nothing about what someone does next is not worth having.

| State | Means | Who acts next | Tells the owner |
|---|---|---|---|
| `planned` | not started | nobody yet | no |
| `underway` | being worked on | the solo or the team | no |
| `waiting` | paused for another agent or project, which it names | that one | no |
| `blocked` | cannot go on until the owner answers or repairs something | the owner | **yes** |
| `done` | the goal is reached | nobody | **yes** |
| `cancelled` | ended without reaching it; the last report says why | nobody | no |

```
planned  -> underway, cancelled
underway -> waiting, blocked, done, cancelled
waiting  -> underway, blocked, cancelled
blocked  -> underway, cancelled
done     -> underway, when a machine did it and its owner wants more
```

- **`blocked` always means blocked on the owner.** Whether it is a question or
  something broken is in the report. To people it is shown under "Needs you".
- **`waiting` never does.** It becomes `blocked` when it cannot end by itself: what
  it waits for was cancelled or is gone, two wait for each other, or it took
  longer than the project's limit. That is a day, unless the assistant sets another
  when it adds or changes the project, by how urgent it is.
- **In a team the lead comes first.** The project stays `underway` while anyone can go
  on, and is `blocked` only when the lead cannot solve it either.
- A task's state `blocked` is wider: a task can be blocked on anything. A blocked
  task does not block its project by itself.
- `cancelled` is final, and so is `done`, but for a project that a machine did: its owner may
  want a change. `project start NAME NOTE` lets it go on, with a new approval that shows the
  note unless the old one still holds. Any other work is a new project that names the old one.
  Both leave the usual lists after a while and can still be found, so there is no
  `archived`. A project that fails is `blocked` until the owner decides, so there is
  no `failed`.

### Starting a planned project

- By default it starts only when the owner says so.
- "After the login fix" is a detail of `planned`, not a state of its own. It starts by
  itself when that project is `done`. If that one is cancelled, it stays
  `planned` and the owner is asked.
- Such a project is approved when it is set up, not when it starts, or it would
  stop at night for an approval. A change to what was approved asks again.
- A start on a date can come later, from `schedule`.

### As built

- `since` is kept through news about the same state, so a report cannot restart the
  clock of a wait. Waiting for something else is a new wait.
- Nothing runs on a clock: whoever looks at projects ends the waits that took too
  long, and so do the hooks of every agent.
- Only leads and the assistant add, change, start and cancel. Whoever runs a project
  reports on it. `project start` also lets a blocked one go on after a repair.
- A name is used once, so that a report always means one project.
- A task can name its project (`task add --project`). Nothing about a project's state
  follows from its tasks.
- Agents hear of their project through `inbox:projects`: that it is theirs, what
  someone else said about it, and that it is cancelled.
- Briefs less than an hour apart tell the same, so one that got lost on its way is not
  missed. Each caller has their own.
- `xw msg send PROJECT TEXT` (MCP: `send`) reaches whoever runs it, also after it is done
  while its tab is open. It refuses, and says why, when nobody would hear it. What the owner
  or the assistant sends is marked as the owner's by the role of their token.
- `project start --wait` and `project wait` answer when there is something to say.
- `project look` (MCP: `project_look`) shows the assistant or a lead what a session does right
  now: its machine is asked (`starts looks`, `starts seen`) and answers from Claude Code's own
  record and the tab's screen. It is kept in memory for a minute and never stored, because it
  can hold anything. Outputs of commands are left out and what looks like a key is masked,
  which can miss one.
- A session that is idle for 15 minutes while its project is underway has stopped without a
  word: the project is blocked, so its owner hears of it. Agents it started count as work.
- The owner is notified when a session began to work, and when a project is blocked or
  done: once for each state, by the project's machine, or by any for one without a machine
  (`notify` in `projects.json`: a program that gets `{project, state, since_ms}`; the state is `answered` when a session wrote back to the owner's own words, which counts for the newest answer of each).
- The owner's phone can show how all projects stand and what was said of them: `show` in
  `projects.json` is a program that gets `{projects: [...]}` (`xw starts all`) when it
  changes and once a minute.
- Models, replies and tokens (`client/usage.xo`) come from Claude Code's record on the
  project's machine, for the phone and in `project look`. Workstream does not store them.
- The owner can look at a project's files on their phone (`files` in `projects.json`,
  `client/files.xo`): a program brings what the phone wants and takes the file back. They
  never pass through Workstream's server. Only folders in which projects may work are open,
  whatever folder the server names; nothing is written, links are not followed, and names
  that usually hold keys (`.env`, `*.pem`, `secrets`) are neither shown nor opened. A key in
  a file with another name is shown.
- The same program may print what the owner answered to a blocked project:
  `{answers: [{id, project, report, text}]}`. It is called at each beat while one is blocked.
  Each goes to its project once (`xw starts answer`), and the next list says what became of it
  (`took: [{id, why}]`). Only the project's own machine can bring one, and only for the newest
  report. It answers the open question; without one the project goes on with those words, or
  asks for a new start when its approval has ended.
- With `report` 0 it is a message to the project's session (`xw starts tell`), which hears it
  like one from the assistant, also when the project is done. Its `id` is its key, so that one
  brought twice counts once. `hears` says whether a session would hear one now; while one
  would, the program is called at each beat.
- A done project whose session rested and then works for 10 seconds is `underway` again, though
  the session has not said so (`starts again`): one thought for a minute before it reported.
  If it stops without a report, the project is done as it was (`starts rest`), and nobody is
  notified again.
- Whoever starts a project hears why its machine refused, or why the owner could not be
  asked (`starts held`): "waits for approval" alone once hid that the phone never got it.
- A start notes whether its sessions run in a tab or in the background, for the phone.
- Done means that the owner is asked nothing, since they look no further. A session that would
  end with a question is told to ask it (`xw ask`) and report blocked: one asked only in its
  tab was missed.

## Reports

A report is a headline that can be read aloud, and at most 1,000 bytes more. It
sets the state, so that the two cannot disagree. Everyone who runs a project,
solo or lead, reports in the same way:

| State | The report says |
|---|---|
| `underway` | what was reached. Rare: a real milestone, or when the owner asked for news |
| `waiting` | for whom, and for what |
| `blocked` | what the owner has to do. A question (`asks`) belongs to it when there are choices |
| `done` | what came of it, and where it is |
| `cancelled` | why |

- A worker reports to its lead by ending its task, not to the owner.
- When a question is answered, its project is `underway` again and its session is told.
- A session that ends without a report makes its project `blocked`, so no
  work stops unnoticed.

**The assistant reads reports, never sessions.** So it can answer when a session
has ended or its machine is off. `xw brief` (MCP: `brief`) gives what is `blocked`
first, then what ended since the last brief, then the rest that has started.
Planned projects are told when asked for.

## Who may do what

Roles are the token's and hold for the whole workspace. A place in a project is
new, and holds in that project only.

| Who | May |
|---|---|
| owner | everything, and tokens |
| `lead` (role) | act on everyone's work, as now |
| `assistant` (new role) | read everything, add and start projects, message anyone, write down the owner's answers |
| a project's lead | add, assign and check that project's tasks, start its workers, answer their questions |
| a project's worker, or a solo | its own tasks, questions and reports |

- The assistant is not a `lead`: it reads web pages and mail, which may try to
  steer it. It cannot change policies, holds, agents or tokens.
- What it writes down for the owner is marked as relayed, as today.
- A worker's question goes to its lead. The lead answers, or passes it to the owner.

## Starting sessions

A started session is an agent of its own, named after its project
(`redesign-lead`, `redesign-1`). Its token is made for that start, works in that
project only, and ends with the session.

- **Which model** is a name that the machine knows, such as `strong` or `fast`. Its
  `runner.json` says which harness and model that is. The server sends only the
  name, never a command line.
- **The owner approves every project before it starts**, see [Approvals](#approvals).
- How to work and report is part of the program that starts a session. A team's lead
  gets its own text.
- A start is never repeated by itself. A lead may start a worker again. When a lead
  or a solo dies, its project is `blocked`, and the owner decides.

## Approvals

What needs an approval depends on what the work can touch, not on its size.

| What | Approval on the owner's phone |
|---|---|
| starting a project, solo or team | once for each project: goal, folder, models, how many sessions at most, and for how long |
| a lead starting workers within that | none |
| going beyond what was approved | again |
| signing in, changing something on a website, sending a message, spending, deploying, deleting what cannot be brought back | each time, showing exactly what will happen |

- **The machine enforces this, not the assistant**, which can be misled. The assistant
  and the leads can ask for an approval and never give one.
- **A spoken yes answers a question and approves nothing.** "Keep the old menu" is an
  answer. Everything in the table takes the phone.
- Only sign-ins, changes on websites and new skill versions are approved this way
  today. For the rest, a started session must not hold the keys itself (deploying,
  mail, chat), or it could go around the question.

### Loosening it later

Every start is approved at first (the owner, 2026-12-29). Later the owner may allow
solos to start by themselves in named folders, up to a time and a number at once.
That permission is itself approved on the phone and kept on the machine. Teams, other
folders and the last row of the table go on asking. To decide it on facts, each
request keeps its answer, and whether the project was then `done` or `cancelled`.

## Order of work

1. `projects` with states, reports and `brief`, and the word "workspace". Useful at once with sessions
   that people open themselves.
2. The role `assistant`, and the MCP tools for projects.
3. Solo: a session started for a project, approved on the phone.
4. Team: a project's lead, and workers it starts.

## How a solo is started

`xw project-run` on the machine (package `client`; its setup is `projects.json`):

1. `project start NAME` of a project with `--model`, `--machine` and `--folder` only
   notes that a start is wanted. The project stays as it is.
2. The machine that is named, and no other, sees it. It checks folder, model, hours and
   number of sessions against its own setup, and refuses what does not fit without
   asking anyone. A folder that is not there may be new: right in one of `new_in`, with a
   plain name. It is made after the yes, never before, and is allowed from then on
   (`~/.local/state/xw/folders-made.json`). What was there already stays closed.
3. It asks its owner through the program in `approve`. The owner sees all that the
   session will be told, word for word.
4. After a yes it says `starts begin` with what was approved. Workstream refuses if the
   project was changed meanwhile, and otherwise answers a token.
5. The session works in a box, gets its text on standard input, and reports with `xw`.
6. When it ends, its token ends. After an answer from the owner the next one starts under the
   same approval, up to the number and hours that were approved.

- **The approval is nowhere on the disk.** It is in the memory of `project-run`. So there
  is nothing to forge, and after a restart of that program the owner is asked again.
  This is what [skills.md](skills.md), "What this does not stop", left open.
- **The box** (`client/box.xo`) is macOS's sandbox, closed by default. A session can
  change the project's folder and a folder of its own that is removed afterwards, read the
  system and the compilers named in `read`, and reach port 443. It cannot read the
  user's other files, keys or tokens, talk to other programs, services or the keychain, or
  reach this machine's own ports. `scripts/projects_test.sh` tries 26 ways out.
- **What runs later outside is closed too:** git's hooks and configuration, and the
  folders that tell editors and agents what to run. The files it writes are still
  to be read before they are run.
- **Its token** speaks as `NAME-1`, for that project, with eight commands, `msg ack` and `msg reply`, and only to who wrote to it:
  what it has to say is a report or a question.
- The instructions are part of the program, not a skill on the server: nobody
  can change them from there.
- A machine silent for 10 minutes has lost its session: the project is `blocked`.

What this does not stop: a session can send what is in its folder to any server, and so
can whatever misleads it. It holds the key of its own model. Allow no folder that has
secrets in it. A program of the owner's that is not in a box can do all that it could before.

Not built: approving a
project that starts after another one ahead of time (it asks when its turn comes);
machines other than macOS.

## Not known yet

- Whether two workers in one folder need a copy each. For git, likely a worktree
  for every worker, which the lead merges.
- What a team may cost. A limit on sessions and time is simple; one on tokens needs
  each harness to tell what it used.
- Whether Claude's voice mode calls custom connectors. Step 2 is the first that
  can be tried by voice.

## Alternatives

- **Every lead gets the role `lead`:** nothing to build, and then each lead can change
  every other project's work.
- **The assistant talks to the sessions directly:** fresher, but it hears nothing
  from one that ended, and has to read much to say little.
- **Solo and team as two kinds of thing:** clearer in a table, and then a solo that
  grows has to be made again.
- **A state `stuck` beside one for questions:** both end with the owner acting, so
  the word did not say whether to act. The report tells which it is.
