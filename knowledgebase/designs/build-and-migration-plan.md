# Build and migration plan

Status: Accepted 2026-12-22

Workstream replaced an older private system that was in daily use. The old one kept
running until this one had taken over each part, and stopped on 2026-12-23.

1. Done on a branch, not released: Ambient: permissions, contracts, safe unmount, then `store` and `events`.
2. A first slice here: the kernel, `store.sqlite`, `events`, `cli`, `tasks`
   and `messages`. It passes if:
   - a new task still delivers its message when the process is killed
     between the two;
   - removing `messages` leaves `tasks` working, and the event arrives once
     it is back;
   - listing a queue is about as fast as in the old system.

   All three hold (2026-12-22): `scripts/process_test.sh` (505 tasks, 505
   messages, 14 checks that found the message still to come); the kernel's
   tests; and `xw queue` in 6 ms with 3,000 tasks stored. The old system
   took 150 ms, but over the internet. Through a server on the same machine
   the new one takes 4 ms; compare again when it is hosted.
3. The other plugins. Enough for step 5 since 2026-12-22: the work plugins,
   `sessions`, `schedule`, `alerts` and `status`. `jobs`, `holds`,
   `claims` and `policy` since 2026-12-23. `panel` took the place of `web`, and
   `jobs` with `sessions` that of `notify`.
4. Done: an importer from the old database, rehearsed on that day's data
   ([result](team-plugins.md)).
5. Skipped by the owner's choice (2026-12-22): both systems side by side.
   Problems are fixed as they show up instead.
6. Done 2026-12-23: the switch. Tasks, messages, decisions, questions, agents,
   sessions, waking (Claude Code, Hxo, agy), the schedule and the record of
   [jobs](jobs.md) run here. On 240 jobs of one day `jobs` gave the same times,
   waits and exit codes as the old system. A small script on the agents' machine
   sends each command to the right system. [Holds and claims](holds-and-claims.md) followed on the same day, after 2,940
   checks of real changes and 137 claims gave the old answers. Then
   [policy](policy.md) (17 versions, the same answers) and the news of ended
   jobs (all 5,978 that the old system told in four days), and the alerts that
   scripts raise, with the questions they ask before a run.
   Thirteen days of the old system's events gave the same alerts, minute by
   minute; six more were from a rule that it had dropped itself. The old
   system was stopped on the same day, after its last use was gone: step times,
   race coverage and the JSON of what ran come from `jobs`, with the same counts,
   totals and maxima (405 gates of a week). Batch plans, timing windows, release
   steps and transcript counts had no users left and were not rebuilt. Its
   database is kept.
7. A scan of the whole history for secrets and private names, a security
   review of login, tokens and the web UI, a license, then public.
8. The old repository is archived, not deleted.

## Reusing code from the old private repository

Decided by the owner, 2026-12-22: allowed, as long as nothing sensitive is
in it. For each file or function brought over:

1. Read it whole before it is added here.
2. Leave behind anything about one organization: hosts, addresses, accounts,
   paths, agent names, internal tools and task numbers, in code, comments,
   tests and sample data. What a plugin needs of these is configuration.
3. Run `scripts/leakcheck.sh` before the commit
   ([how it works](../infrastructure/leak-check.md)). History counts: what
   was committed once is published later.

2026-12-23: the [security review](security.md) and the license (MIT) are done. Left
before the public release: an Ambient version that `xo.mod` can name. There are no
release binaries for now; build from source.
