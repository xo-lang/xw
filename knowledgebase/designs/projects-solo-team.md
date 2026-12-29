# Projects, run by a solo or a team

Status: Proposed 2026-12-29. Nothing here is built.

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

"What is going on?" The assistant reads the brief: what is done, what is stuck,
and what waits for the owner.

## Projects

The plugin `projects` holds a project's name, goal, state (`open`, `done`,
`dropped`), its folder on a machine, its members and its reports. Tasks and
questions get an optional project.

- **Solo or team is not a setting.** A project with a lead is a team. So a solo
  that grows becomes a team when a lead is added, and nothing is moved.
- A task without a project works as it does today.

## Reports

Everyone who runs a project, solo or lead, reports in the same way:

| Kind | When |
|---|---|
| `done` | the goal is reached: what came of it, and where it is |
| `stuck` | it cannot go on, and why |
| `decide` | it needs an answer; the report belongs to a question (`asks`) |
| `news` | worth knowing, nothing to do. Rare |

A report is a headline that can be read aloud and at most 1,000 bytes more. A
worker reports to its lead by ending its task, not to the owner.

**The assistant reads reports, never sessions.** So it can answer when a session
has ended or its machine is off. `xw brief` (MCP: `brief`) gives what waits for the
owner first, then the newest report of each open project. A session that ends
without a report makes a `stuck` one by itself.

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
- **The owner approves a project once, before its first start**, on the phone: goal,
  folder, models, and how many sessions at most and for how long. A lead can start
  workers within that without asking again. Anything more is a new question.
- The rule that only a task with an approved skill is started stays. Two general
  skills, `solo` and `team-lead`, say how to work and report. They are
  approved like any other.
- A start is never repeated by itself. A lead may start a worker again; a dead lead
  or solo is `stuck`, and the owner decides.

## Order of work

1. `projects` with reports and `brief`, and the word "workspace". Useful at once with sessions
   that people open themselves.
2. The role `assistant`, and the MCP tools for projects.
3. Solo: a session started for a project, approved on the phone.
4. Team: a project's lead, and workers it starts.

## Before step 3

The approval kept on a machine can be changed by any program of the same user
([skills.md](skills.md), "What this does not stop"). For skills that a person
uses, this was accepted. A machine that starts sessions by itself needs an
approval that those sessions cannot write.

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
