# Designs

Each file starts with a `Status:` line: Proposed, Accepted, Built, or
Superseded by `<file>`. A reversed design is never deleted.

- [plugin-architecture.md](plugin-architecture.md): the kernel, the plugins and what each owns (Accepted).
- [build-and-migration-plan.md](build-and-migration-plan.md): the order of work, from the Ambient changes to the public release (Accepted).
- [auth-and-server.md](auth-and-server.md): tokens, roles, and why the command line is the API (Built).
- [team-plugins.md](team-plugins.md): `agents`, `decisions`, `asks`, how plugins cooperate, and the import (Built).
- [crosswalk.md](crosswalk.md): a project's session (Claude or Gemini) in a tab that its owner can follow and steer, and what closes it (Built).
- [own-sessions.md](own-sessions.md): the sessions that the owner opened themself: which are seen, and how one is connected and written to (Built).
- [sessions-and-harnesses.md](sessions-and-harnesses.md): how Claude Code and Hxo tell an agent what is new (Built).
- [schedule-alerts-status.md](schedule-alerts-status.md): repeated jobs, what is wrong now, and the overview (Built).
- [panel.md](panel.md): the team's work on a screen, inside Hxo and on its hub (Built).
- [jobs.md](jobs.md): what ran, how long it waited, and whose failure it is (Built).
- [holds-and-claims.md](holds-and-claims.md): paths nobody may change now, and numbers nobody takes twice (Built).
- [security.md](security.md): who is trusted with what, what the review found, and what is accepted (Built).
- [policy.md](policy.md): settings that programs read, checked and with every change kept (Built).
- [mcp.md](mcp.md): the tools for Claude and other programs, on the machine and on the server (Built).
- [skills.md](skills.md): instructions with every version kept, and each machine asking its owner before it uses one (Built).
- [skills-and-started-sessions.md](skills-and-started-sessions.md): instructions kept in Workstream, and sessions it starts to do a task (Proposed).
- [projects-solo-team.md](projects-solo-team.md): work done by one session or by a lead with workers, and the assistant that tells the owner about it (Built, but for teams that start their workers).
