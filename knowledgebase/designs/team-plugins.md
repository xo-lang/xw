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

## The import

`xw import FILE` (an owner, on the server's machine, into a new database) reads
the old file read-only and gives each plugin its rows, which it takes only
while it is empty. Each plugin's part is all or nothing, the whole is not: when
one fails, delete the new database and start again.

Rehearsed on a copy of the live old database on 2026-12-22: 2,588 tasks, 25,228
history lines, 2,886 messages, 669 decisions, 1,129 confirmations and 298
questions in 0.15 s. Every field and time compared equal, and so did the order
of the queues. Agents then get a message for each task they have not taken and
each decision of the last week they have not confirmed (10). Tokens are not imported: agents get new ones.
