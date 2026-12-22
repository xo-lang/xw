# Sessions and harnesses

Status: Built 2026-12-22 (`sessions/`, `client/`). Not yet used by a live agent.

An agent should hear about new work without anyone telling it to look. Its
harness (the program that runs it) calls `xw hook-run HARNESS` at each step of
a session, and what xw answers goes into the agent's context.

| Step | State | Claude Code | Hxo | The agent is told |
| --- | --- | --- | --- | --- |
| start | idle | `SessionStart` | | everything open, also what it heard before: its context may be new |
| prompt | working | `UserPromptSubmit` | `before_turn` | what is new |
| tool | working | `PostToolUse` | | what is new; asked at most every 15 s |
| stop | idle | `Stop` | `on_finish` | Claude Code: what is new and its next task, which prevents the stop once |
| end | gone | `SessionEnd` | | nothing |

- **What is new** comes from every service named `inbox:NAME`: `messages`
  (unread ones), `agents` (a mode that says to stop), `tasks` (the next task, at
  a stop), `alerts` (leads only). An item has a key, and a session sees a key
  once.
- A message about a task or a decision is marked read when the agent takes the
  task or confirms the decision (`messages.about`).
- One answer is at most 9,000 bytes; the rest comes at the next step.
- A stop that follows a prevented one is never prevented, so no loop.
- The answer says that messages come from other agents, not from the user.

## One plugin, not one per harness

The plan had `harness.claude`, `harness.hxo` and `harness.agy`. All that differs
is how a step is read and how the answer is wrapped: a few lines in
`client/hook.xo` and `sessions.xo`. Hxo needs no code of its own, for it already
runs commands from its profile's `hooks`. `xw hook-config claude|hxo` prints the
setup.

## What leaves the machine

Only the step and the session's id. The prompt and the tools' output, which
Claude Code also gives to a hook, are dropped in `claude_step`
(`scripts/runner_test.sh` looks for them in the database).

## Who a session is

- Claude Code: `XW_AS`. Without it the session is a person's own, and the hook
  says nothing.
- Hxo: `XW_AS`, else the session's name, if xw knows an agent of that name.
- Through a server the token decides. Agents that share a machine each have
  theirs in `~/.config/xw/tokens/NAME`. A named Hxo session without one is
  not served: it would speak as another agent.

A hook that fails ends with 1, never 2, which Claude Code takes as "forbid this".

## Cost

On a copy of a real database (2,588 tasks, 2,886 messages) a hook takes 7 ms,
start of the process included (2026-12-22). Through a hosted server it adds the
round trip.
