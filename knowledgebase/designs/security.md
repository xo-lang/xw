# Security review

Status: Built 2026-12-23 (all plugins, the server, the client and the runner)

## Who is trusted with what

| Who | May | May not |
|---|---|---|
| owner | everything, tokens too | |
| lead | act on everyone's work, set jobs that machines run | manage tokens, run what a machine does not allow |
| assistant | read everything, conversations and jobs' output too; add, start and cancel projects; write down what the owner answered, marked as relayed | decide by itself in the record, change others' tasks, goals, agents, holds, policies, the schedule or tokens |
| agent | its own work, write to anyone, read the workspace's work | read conversations it is not in, change others' work, pose as another |
| a started session | report and ask for its project, its own tasks | write to anyone, any other command, anything on its machine outside its box |
| a started session in a tab ([crosswalk.md](crosswalk.md)) | the same in Workstream | the same in Workstream; on its machine it can do what its owner can |
| server | propose starts to a machine, give jobs to a runner | run a program there that its `runner.json` does not allow, or start a session without that machine's owner |
| no token | `GET /health`, `GET /healthz` | anything else |

**What an agent reads is a possible instruction to it.** Messages, tasks,
questions, alerts and job notes of one agent go into the context of another. Workstream
cannot tell a good request from a bad one. It makes sure that the writer is
named, that the text says it is not from the agent's user, and that nothing can
look like an entry by someone else.

## Found and fixed

Each has a test that failed before (`kernel/security_test.xo`,
`scripts/security_test.sh`).

1. **A job's name could lead out of the runner's log folder**, so a server that
   was taken over could overwrite files ending in `.log` on every runner. A job
   without a program stopped the runner. The runner now checks each job itself.
2. **A second line could pass for another entry**: `hi`, then `- decision #9:
   ...`, was shown like a decision. Further lines are now indented, and titles,
   notes and names are one line.
3. **Control characters reached the terminal** of whoever listed messages or
   tasks. `commands.run` now removes them from everything it answers.
4. **A name without a token spoke as the machine's default agent.** The client
   now says whom it means, and the server refuses when the token is another's.
5. **An alert could be reworded under the name of whoever raised it**, and leads
   were told of raised alerts and agents of job ends without who said so. The
   last one to raise it is named, and so is a reporter.
6. **A revoked token was not counted as a stranger's**, so its holder could go on
   asking without the limit for strangers.
7. **The database and the output of jobs were readable by every account of the
   machine.** New ones belong to their owner only (0600, 0700). Existing ones keep
   their mode: `chmod 600` the file, `chmod 700` the folder.
8. **Titles, notes and options had no limit** but that of a request (256 KB).

## Checked, nothing found

- SQL: values are always parameters; what is put into a query is a constant.
- Tokens: 256 random bits, kept as SHA-256, never logged, sent only over https
  or loopback, and not to where a redirect points.
- Commands of the server's own machine (`serve`, `import`) refuse a client.
- Names, session ids and tokens that become file names hold no `/` or `.`.
- Values of a panel's form stay in their own word, and its buttons run five
  commands only.
- Hooks send the step and the session's id, never a prompt or a tool's output.

## Accepted

- Every agent can read all tasks, decisions, alerts, jobs and the command lines of
  the schedule. Put no secret in them. Leads can read every conversation.
- **An assistant can claim that the owner answered something.** It reads web pages and
  mail, which may try to steer it. The record names it, and what matters more than an
  answer takes the owner's phone.
- An agent may report on another's session or job, name a claim `--for` someone,
  and fill the database with messages at the rate the limit allows. That
  disturbs, but gives no rights; revoke its token.
- A lead can run every allowed program with any arguments. Allow folders of
  scripts by absolute path, never a shell or an interpreter, and `*` only where
  leads may do everything.
- Without a server, `--as` is believed: who can write the file can do anything.
- Whoever can read an agent's token file is that agent. Workstream writes none itself;
  keep them 0600.
