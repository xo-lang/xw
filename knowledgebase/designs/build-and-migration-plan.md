# Build and migration plan

Status: Proposed (2026-12-22)

xw replaces an existing private system that is in daily use, so the old one
keeps running until this one is proven.

1. Ambient: permissions, contracts, safe unmount, then `store` and `events`.
2. A first slice here: the kernel, `store.sqlite`, `events`, `cli`, `tasks`
   and `messages`. It passes if:
   - a new task still delivers its message when the process is killed
     between the two;
   - removing `messages` leaves `tasks` working, and the event arrives once
     it is back;
   - listing a queue is about as fast as in the old system.
3. The other plugins: work, clients, automation.
4. An importer from the old database, rehearsed on a backup copy.
5. Both systems side by side, this one read-only, with their output
   compared.
6. The switch, in a quiet window, with the old system ready to return to.
7. A scan of the whole history for secrets and private names, a security
   review of login, tokens and the web UI, a license, then public.
8. The old repository is archived, not deleted.

## Open

- Whether reviewed code from the old private repository may be reused here,
  given that this repository becomes public. Until the owner decides,
  nothing is copied.
