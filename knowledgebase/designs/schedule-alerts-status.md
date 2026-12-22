# Schedule, alerts and status

Status: Built 2026-12-22 (`schedule/`, `alerts/`, `status/`, `client/runner.xo`)

## Schedule

`xw schedule-run` runs the jobs in `~/.config/xw/schedule.json`:

```json
{"jobs": [
  {"name": "backup", "run": ["/usr/local/bin/backup", "--all"], "at": ["05:00", "17:00"]},
  {"name": "sweep", "run": ["./sweep.sh"], "dir": "/srv/app", "every": "30m", "timeout": "10m"}
]}
```

- **The server never sends a command to a machine.** It knows a job's name and
  times, and answers which are due. So a stolen token, or a lead, can start a
  job early or pause it, but not make a machine run anything else.
- `every` counts from the last start. `at` are local times; a new job waits for
  its next one, and a time that was missed is made up once.
- A job never runs twice at once: it starts late instead. A paused job skips
  its times.
- A job gets no shell and no input. Its output stays in
  `~/.local/state/xw/jobs/NAME.log` (the last run, at most 20 MB); xw learns
  the exit code only.
- At its timeout (1 h unless set), or when the runner is stopped, a job and its
  children get SIGTERM, and SIGKILL 5 s later. What a job leaves behind when it
  ends is killed too: a job cannot start a service.
- A runner that is killed cannot stop its jobs. The next one reports them as
  failed and may start one again while the old process still runs.
- The file is read at every beat (15 s). While it has a mistake nothing starts,
  and the log says why.

## Alerts

A plugin reports what is wrong *now* through a service `check:NAME`; `alerts`
remembers since when. When a check no longer reports a problem, its alert ends.

| Kind | When |
| --- | --- |
| `untaken` | an agent at work has not taken a task for 15 min |
| `unconfirmed` | an agent at work has not confirmed a decision for 15 min |
| `blocked` | a task is blocked for 2 h, and not on an open question |
| `off-charter` | a task serves none of its agent's goals |
| `idle` | an agent in mode `continuous` is idle for 30 min with a task it could start |
| `job-failed` | a job's last run failed; stands until one passes |
| `runner-gone` | a runner was silent for 10 min |
| `broken-check` | a check itself fails |

- The checks run when someone looks: at most once a minute for a lead's hook,
  each time for `xw alerts` and `xw status`. There is no background pass, so
  this works without a server; nobody is told while no lead's session runs.
  That is for `notify`.
- `xw alert resolve ID REASON` hides an alert while its problem goes on, and for
  a week if it comes back.
- `xw alert raise KEY TEXT` and `clear KEY` are for scripts: that is how an
  organization's own checks get in without code here.

The old system had about 30 kinds. In its last two weeks most were about one
organization's builds and hosts, and the two most frequent kinds (536 alerts)
were mostly (420) filed without telling anyone. Only the ones above are general.

## Status

`xw status` joins every service `status:NAME`: agents, open questions, alerts,
the schedule. A plugin with nothing to say is left out.

## Open names

`inbox:*`, `check:*` and `status:*` are found by prefix
(`Ambient.active_services`), so a new plugin takes part without a change here.
