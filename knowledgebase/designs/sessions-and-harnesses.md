# Sessions and harnesses

Status: Built 2026-12-22 (`sessions/`, `client/`). Not yet used by a live agent.

An agent should hear about new work without anyone telling it to look. Its
harness (the program that runs it) calls `xw hook-run HARNESS` at each step of
a session, and what Workstream answers goes into the agent's context.

| Step | State | Claude Code | Hxo | agy | The agent is told |
| --- | --- | --- | --- | --- | --- |
| start | idle | `SessionStart` | | `SessionStart` | everything open, also what it heard before: its context may be new |
| prompt | working | `UserPromptSubmit` | `before_turn` | `PreInvocation` (each model call) | what is new |
| batch | working | `PostToolBatch` | | | what is new; asked at most every 15 s |
| stop | idle | `Stop` | `on_finish` | `Stop` | Claude Code and agy: what is new and its next task, which prevents the stop once |
| end | gone | `SessionEnd` | | | nothing |

- **What is new** comes from every service named `inbox:NAME`: `messages`
  (unread ones), `agents` (a mode that says to stop), `tasks` (the next task, at
  a stop), `alerts` (leads only). An item has a key, and a session sees a key
  once.
- **Read is a pop with a confirmation.** Put before a session, a message is *delivered*. It is *read* once the
  model has gone on after it (`messages:seen`): Claude Code's `PostToolBatch` or `Stop`, or agy's `PreInvocation`
  with `invocationNum` above 0, or `Stop` with `NO_TOOL_CALL`. Interrupted or failed (a quota), neither program
  says any of these, so the message stays delivered: nobody thinks it was read. Not `PostToolUse`: with several
  tools at once, the second one comes before the model saw what the first one brought. Older setups with it
  still work, and confirm at the stop.
- Read is not done: what waits for an answer or an ack stays in the inbox, and is told again after the context was
  cut. Only what a team writes to each other is settled by reading. The owner sees *answered* once the session
  wrote back.
- A message about a task or a decision is marked read when the agent takes the
  task or confirms the decision (`messages.about`).
- One answer is at most 9,000 bytes; the rest comes at the next step.
- A subagent's steps are not the session's: both Claude Code and agy say when it is one.
- A stop that follows a prevented one is never prevented, so no loop.
- The answer says that messages come from other agents, not from the user, but for those
  "from your owner": sent with the token of an owner or the assistant.

## One plugin, not one per harness

The plan had `harness.claude`, `harness.hxo` and `harness.agy`. All that differs
is how a step is read and how the answer is wrapped: a few lines in
`client/hook.xo` and `sessions.xo`. Hxo needs no code of its own, for it already
runs commands from its profile's `hooks`. `xw hook-config claude|hxo|agy` prints the
setup.

`xw mcp` gives a harness the team's work as MCP tools, as the session's agent
([mcp.md](mcp.md)). Everything else is the command line.

## What leaves the machine

Only the step and the session's id. The prompt and the tools' output, which
Claude Code also gives to a hook, are dropped in `claude_step`
(`scripts/runner_test.sh` looks for them in the database).

## Waking an idle session

A hook runs only when a session takes a step, so an idle one would never hear of
a message. `xw wake-run`, on the agents' machine, asks every 15 s which idle
sessions have something they were not told (`xw sessions --waiting`) and gives
each a one-line notice, never the news itself; the hook then brings that.

| Harness | How |
| --- | --- |
| Claude Code | its own messaging socket, named in `~/.claude/sessions`. Not an API: a version with another protocol number is left alone |
| Hxo | a line in the session's mailbox, under Hxo's lock, while a terminal or the daemon holds the session (its beat in `~/.hxo/active/ID.host` is under 30 s old) |
| agy | a message to the process that holds the conversation, on this machine. Not an API either. Its address and token are known only to the commands an agent runs, so each `xw` command notes them (in the session's file, mode 600) |

- The same news is told at most 3 times, 10 min apart. An alert alone wakes
  nobody. A session that says it works and was silent for 30 min counts as idle:
  an interrupted turn has no stop.
- Two ways to agy were tried on 2026-12-23 and dropped. Typed into its terminal,
  the notice started a second conversation, for the terminal showed another one
  than the agent's. `agy --conversation ID --print` starts a second process, and
  what is said there is lost when the first one goes on. `agy server start` goes
  on with every interrupted conversation, so nothing may start it.
- A session in the middle of a step hears nothing until that step ends. For a project's session,
  `xw msg send --now` stops the step ([crosswalk.md](crosswalk.md)).
- Nothing starts a session that was closed: its news waits for its next start.

## Who a session is

- `xw register NAME`, run in a session, makes it that agent without a restart.
  The note is a file on the machine (`~/.local/state/xw/sessions/ID.json`), and
  only a name this machine may speak as is taken. A new session id (Claude
  Code's `/clear`) needs it again. `XW_AS` comes first.
- Claude Code and agy: `XW_AS` or the registered name. Without it the session is a person's own, and the hook
  says nothing.
- Hxo: the same, else the session's name, if Workstream knows an agent of that name.
- Through a server the token decides. Agents that share a machine each have
  theirs in `~/.config/xw/tokens/NAME`. A named Hxo session without one is
  not served: it would speak as another agent.

A hook that fails ends with 1, never 2, which Claude Code takes as "forbid this".

## Cost

On a copy of a real database (2,588 tasks, 2,886 messages) a hook takes 7 ms,
start of the process included (2026-12-22). Through a hosted server it adds the
round trip.
