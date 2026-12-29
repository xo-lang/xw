# Skills, projects and started sessions

Status: Proposed 2026-12-29; step 1 is built, see [skills.md](skills.md)

The owner speaks to an assistant (Claude, by voice or text) that is connected to
Workstream. It creates a project, a task, a schedule or a skill there, and
Workstream starts a session on a machine to do the work. Today
Workstream records work, and can only wake a session that is already open.

Left out on purpose, for later: leads that hand out such work, and agents
registered on demand (now in [projects-solo-team.md](projects-solo-team.md)). Until then every started session is one agent, `worker`.

## An example

"Do the phone bill every month when a new one is there."

1. The assistant saves a schedule: every day at 10:00, skill `phone-bill`.
2. The machine that may run it does so at 10:00. The skill's own check finds
   no new bill, so nothing is started, and nothing is said.
3. One day there is a bill. Workstream makes a task, and the machine starts a
   session with the skill and the task.
4. The session works, and asks for approval on the owner's phone where that is needed.
   It ends the task, or blocks it on a question to the owner.

## What is new

| Plugin | Holds |
|---|---|
| `skills` | named instructions, every version kept |
| `starts` | which task a machine is doing in a session it started, and how that ended |
| `projects` | a name, a goal, and the tasks, schedules and skills that belong to it |

`schedule` gains a second kind of job: one that makes a task, instead of
starting a program.

### Skills

A skill is a folder of text files as Claude Code reads them: `SKILL.md`, and at
most a few small files beside it. One may be `check`, a program that says by its
exit code whether there is work (0 yes, 1 no).

- `xw skill save NAME DIR`, `show`, `list`, `history`. A version is never
  changed, and is known by the hash of all its files.
- `SKILL.md` says in its header what the skill needs: tools, folders, other
  skills. That is a request. The machine decides.
- **No private facts.** Every agent can read a skill, and it is on the server. It
  says where on the machine the private part is, such as a file of names and
  account numbers.

### Started sessions

A task that names a skill can be started. Runners take it as they take jobs:
one machine at a time, by label or by name, up to its `max`.

- The runner writes the approved skill into a new folder and starts the harness
  there without a terminal, as the agent `worker`, with a time limit.
- The task's words are given as the request, with who wrote it. The skill has the
  steps.
- **A start is never repeated by itself.** A session that dies may have done half of
  something. The task is then blocked, with the reason, and a person or a
  lead starts it again. A skill may say `again: safe`.
- A session that ends without ending its task blocks it too.
- What a session printed stays on the machine, as a job's output does.

### From the assistant

New MCP tools: list, show and save skills; list, add and change projects;
list, set, pause and remove schedules; start a task. **A schedule made this way
can only make tasks.** Programs stay with the command line and a lead.

## Who may make a machine do what

A skill is a program written in English. With this, whoever can write one, or
an assistant misled by a web page, could steer a session on the owner's
machine. The server and the tokens cannot prevent that, so the machine does:

1. **A machine runs only skill versions approved for it.** Approval is a signature by
   the owner's phone over the skill's name and hash, checked and kept on the
   machine. The server never vouches for it, so a stolen token, or the server itself,
   can propose a skill but not run one. A changed skill is a new
   version and waits; the approved one stays in use.
2. **The phone shows** the name, who wrote it, what it asks for, and the text, or
   what changed since the approved version.
3. **The machine's `runner.json` has the last word**, as with programs: which tools
   and folders a started session can have at all. The skill's list can only
   narrow that.
4. **Only a task with an approved skill is started.** Its words can still
   mislead the session, within those limits. Changes on websites and sign-ins have their
   own approval, outside of Workstream.
5. A machine asks about one skill at a time, and about a version once, so
   nobody can wear the owner down with requests.

Approving is a small interface, a program that `runner.json` names: it gets the
skill and answers with yes or no. The owner's is their phone app's service. The default
is a question at the machine's terminal. So Workstream needs to know nothing of
the phone.

## Order of work

1. `skills`, with approval on the machine.
2. `starts`: a session from a task. First real use: the phone bill.
3. Schedules that make tasks, with `check`.
4. `projects`, and the MCP tools for all of it.
5. Sign-in with OAuth ([mcp.md](mcp.md)), for assistants that take no token.

Each is useful by itself. The MCP tools come after the approval, so that there is no time
in which a remote assistant can write what a machine runs unasked.

## Not known yet

- Whether Claude's voice mode calls custom connectors: nothing found in its
  help pages. To be tried with the tools there are.
- ChatGPT: reports say that custom connectors take OAuth or nothing, and
  that personal plans may only read. Unverified; check before step 5.

## Alternatives

- **Skills only as files on the machine:** works for one, and an assistant elsewhere
  can neither see nor add them.
- **Approval kept on the server:** simpler, and then who holds the server or a
  lead's token holds every machine.
- **A schedule that starts the harness as a program:** possible now, but the
  prompt is then an argument that every agent can read, nothing records what came of it, and
  allowing the harness in `runner.json` allows it with any prompt.
- **A session that is always open and is woken:** its context grows with every
  task and mixes them, and it must be kept alive.
