# Projects that repeat

Status: Built 2026-12-30 (`projects/repeat.xo`, `client/repeat.xo`)

Some work has no end: sort the email each morning, look at the bills each month. It is a project
like any other, with times.

```sh
xw project add mail --model claude --at 09:00,21:00 "Sort the email. CLAUDE.md in the folder says how"
xw project start mail                    # the first run, which the owner approves
xw project set mail --at 08:00           # other times
xw project set mail --pause 2027-01-05   # runs again on that day; "on" until further notice, "-" goes on
xw project start mail                    # a run now
xw project set mail --at -               # repeats no more
```

- **A run is a new session**, with a conversation of its own. One long session would read more
  with each run and mix them up. What the next run must know is in `NOTES.md` in the folder, which each
  session is told to read first and to keep.
- **The project is `done` between runs**, so no new state is needed. The session of the last run stays, and hears
  its owner for up to 36 h: "do all but the third" goes to the one that wrote the list.
- **When the next run is due, that session is closed first.** While it works, or for 10 min after it last said
  something, the run waits.
- **A time that was missed is made up once**, as when the Mac slept, but not within an hour of the next.
  The machine asks what is due, so nothing piles up while it is off.
- **One that is blocked runs all the same**: the new session sees the open question in `xw project show`.

## One yes for all runs

The owner approves the first run, and reads there that it repeats. The machine keeps that yes in
`~/.local/state/xw/runs-approved.json` with the goal, folder, model and limits, and starts a later run by itself only when
all of them are the same, no note came with it, and the last run began at least 30 min ago. So a
stolen token can change the times, and no more. Other times and a pause need no new yes.

It is on the disk, unlike other approvals, or runs would stop at each restart of `xw project-run`.
A session in a tab could change that file, but it can already start programs.

## Alternatives

- **The central schedule** (`xw schedule`) starts programs, and only a lead sets it. Its rule for times
  of a day is used here.
- **A project for each run:** the list fills up, and there is no one place to answer.
- **A state `sleeping`:** it says nothing that the next run's time does not.
