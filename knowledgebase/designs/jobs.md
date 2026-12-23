# Jobs

Status: Built 2026-12-23 (`jobs/`)

What ran, how long it waited, and why it failed. Workstream starts none of these jobs
(the [schedule](schedule-alerts-status.md) has its own): whoever runs builds
and tests reports them, and agents and leads ask here.

```sh
xw job report --data '[{"id": "ci-91", "name": "full", "kind": "gate", "agent": "ann", "queued_ms": 1798020000000}]'
xw job list --since 2h        # what runs and waits now, and what waited longest
xw job steps --since 7d       # step and test times, memory, what failed and whose failure it is
xw job usual full             # how long the newest runs of the same work took
xw job show ci-91
```

- **One record, whatever ran.** A build, a slot on a machine and a test gate are
  the same thing with a different `kind`. The names, machines and rules of one
  organization stay in its reporter, outside this repository.
- **Reports add up.** The same `id` again adds what is new, so a reporter can
  say "queued", "started" and "ended" as it learns them, or all at once, and can
  repeat a report whose answer was lost. Only who reported a job can change it.
- **Never the command line.** `what` is a word or two for the work: command
  lines hold secrets, and every agent can read this.
- A kind can hold another (a gate runs in a slot), so nothing adds up kinds.

## Whose failure it is

An agent whose gate fails must know whether to look at its own change.

| Word | Meaning |
| --- | --- |
| `flake` | the same version passed all of that later, or each failing test did |
| `main` | the main line itself, or each failing test failed there last time too |
| `stopped` | nobody knows how it ended |
| `untested` | it failed without naming a test |
| `own` | none of these: the change's |

A later pass counts only if it ran the same steps. The system before this one
took any later pass of that version, and called a real failure of one platform a
flake because another platform's part passed.

## Alerts and news

- One alert for a place where jobs wait over an hour, not one a job: what
  blocks them is the same. One a job was about 35 a day in the team's history,
  half of what its lead was woken for.
- One for a job that runs twice as long as the last 30 of the same work, if
  there were at least 5, and for at least 30 minutes.
- With `tell`, the agent hears of the end in its session, and an idle session is
  woken for it: at most the newest 8 of the last half hour, and no failure that a
  later run of the same job made good.
- Such a line says FAILED only if a step failed, and then names the tests. Else it
  says which code a job ended with: a test that runs before its fix should not
  pass.

Limits: 200 jobs in a report, 2,000 steps and tests a job; kept for 90 days.
