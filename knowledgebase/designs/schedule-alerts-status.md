# Schedule, alerts and status

Status: Built 2026-12-22 (`schedule/`, `alerts/`, `status/`, `client/runner.xo`);
the schedule became central the same day

## Schedule

One schedule for all machines, kept with the rest of Workstream. A lead sets the jobs:

```sh
xw schedule set backup --at 05:00 --at 17:00 --zone America/New_York --needs disk -- /srv/jobs/backup --all
xw schedule set sweep --every 30m --timeout 10m --again -- /srv/jobs/sweep
```

A machine becomes a runner with `xw --as NAME schedule-run`, once a lead has
said `xw schedule admit NAME`. Its `~/.config/xw/runner.json` says what may run
there:

```json
{"allow": ["/srv/jobs/"], "labels": ["disk"], "max": 4}
```

- **Any free machine takes a job.** Runners ask every 15 s; the first with room
  (`max`) that has the labels a job `--needs` gets it, the longest waiting job
  first. `--on NAME` ties a job to one machine. `max: 0` lets a machine finish
  what it runs and take nothing new.
- **Each machine decides what may run on it.** Its `allow` list names programs,
  folders (ending in `/`) or `*`, and the runner checks it again before each
  start. So a stolen lead's token can start only what a machine already allows,
  though with any arguments: allowing `sh` allows everything. Keep secrets out
  of the arguments, for every agent can read the schedule.
- **Only admitted runners get jobs**, for a runner also says how they ended.
- **A job runs on one machine at a time.** A runner silent for 10 min has lost
  its jobs. It stops them by itself after 8 min without an answer (also a
  laptop that wakes up), so another machine can start them safely.
- A lost job counts as failed. With `--again` it starts over, once: a job that
  takes its machine down must not take them all.
- `every` counts from the last start. `at` needs a zone, for "local" means
  nothing when any machine may run it. A new `at` job waits for its next time,
  and a time that was missed is made up once. A paused job skips its times.
- A job gets no shell and no input. Its output stays on the machine that ran it,
  in `~/.local/state/xw/jobs/NAME.log` (the last run, at most 20 MB); Workstream learns
  the exit code only.
- With `--send-log`, Workstream also gets the last 4 KB of what a *failed* run printed;
  leads read it with `xw schedule log NAME`. It is off unless asked for, since
  output can hold secrets. Only the last run's is kept.
- At its timeout (1 h unless set), or when the runner is stopped, a job and its
  children get SIGTERM, and SIGKILL 5 s later. What a job leaves behind when it
  ends is killed too: a job cannot start a service.
- A job that starts something on purpose to go on after it needs a program in
  between that gives it a process group of its own. The same program is the
  place to say which scripts and variables the schedule may use on a machine:
  allow only it, not a shell or `env`.
- **Not covered:** a runner that is itself killed (SIGKILL) cannot stop its
  jobs, and one may start again while the old process still runs. The same can
  happen for up to one beat when two machines use the same name; the older
  runner then stops.

Until 2026-12-22 each machine kept its own jobs and commands in a file, and the
server knew only names and times. The owner chose one central schedule, so that
a job can run on whichever machine is free; the `allow` list keeps the last word
with the machine.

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
| `stranded` | open work has waited 1 h for an agent that is paused, retired or without a session; one alert an agent. Mode `external` is left out: Workstream does not see its sessions |
| `job-failed` | a job's last run failed; stands until one passes |
| `job-waiting` | no machine that is up can run a job, or it waits 30 min for a free one |
| `no-runner` | there are jobs, and no machine was heard of for 10 min |
| `token-ending` | a token in use ends within a week, or ended this week |
| `broken-check` | a check itself fails |

- The checks run when someone looks: at most once a minute for a lead's hook,
  each time for `xw alerts` and `xw status`. There is no background pass, so
  this works without a server; nobody is told while no lead's session runs.
  That is for `notify`.
- `xw alert resolve ID REASON` hides an alert while its problem goes on, and for
  a week if it comes back.
- `xw alert raise KEY TEXT` and `clear KEY` are for scripts: that is how an
  organization's own checks get in without code here.
- `xw alert set SOURCE --data LIST` is for a script that looks at everything in
  one pass. The list, of `{key, kind, agent, text}`, becomes exactly what is open
  from that source: a new problem is raised, a known one keeps its number and its
  age, and one the list leaves out is over. So such a script keeps no state of
  its own, and one that restarts cannot leave an alert behind. The caller is part
  of the key: nobody clears what another one sees. At most 100 at a time.
- `xw alerts --json` is the same list for programs.

The old system had about 30 kinds. In its last two weeks most were about one
organization's builds and hosts, and the two most frequent kinds (536 alerts)
were mostly (420) filed without telling anyone. Only the ones above are general.

## Status

`xw status` joins every service `status:NAME`: agents, open questions, alerts,
the schedule. A plugin with nothing to say is left out.

## Open names

`inbox:*`, `check:*` and `status:*` are found by prefix
(`Ambient.active_services`), so a new plugin takes part without a change here.
