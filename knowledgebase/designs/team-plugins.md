# Agents, decisions, asks, and the import

Status: Built 2026-12-22

## How they work together

No plugin reads another's tables. Each works with all the others off (tested).

| When | What happens |
| --- | --- |
| a task starts | `tasks` asks `agents:start`, which refuses for a paused agent, or one in mode `single` with another task |
| a mode becomes `paused` | event `agents.mode`: `tasks` puts the running task back to queued |
| a queue is shown | `tasks` reads goals from `agents:list` and marks work outside the charter |
| a decision is made | event `decisions.made`: `messages` tells each agent, `tasks` moves the tasks of its `--order` to the front |
| a question is answered | event `asks.answered`: `messages` tells who asked and whose task it was about |
| a task is blocked on a question | `tasks` checks with `asks:get` that it is open |

## Changed from the old system

- Goals are named by number, not by rank, which changes.
- Decisions and questions are two lists. Imported ones keep their numbers.
- An answer is a message, no longer a decision to confirm.
- An owner's question is answered by an owner. A lead who writes down what the
  owner said passes `--from-owner`, and the record says so.
- An agent without goals has no limits; before, all its work was flagged.

## Left out, on purpose or for later

- Binding a task to a git worktree, `after_job`, the release a bug shipped in,
  who found it: they belong to build and release plugins. The import keeps
  them as a line in the task's history.
- Refusing a block reason that mentions the owner without naming a question:
  a rule for `policy`.
- Alerts about idle agents and unconfirmed decisions: `alerts`.

## The import

`xw import FILE` (an owner, on the server's machine, into a new database) reads
the old file read-only and gives each plugin its rows, which it takes only
while it is empty. Each plugin's part is all or nothing, the whole is not: when
one fails, delete the new database and start again.

Rehearsed on a copy of a real old database from 2026-12-04: 1,411 tasks, 13,903
history lines, 470 decisions, 767 confirmations and 231 questions in 0.1 s, and
every field and time compared equal. That copy had no messages; only the test's
made-up data covers those. Tokens are not imported: agents get new ones.
