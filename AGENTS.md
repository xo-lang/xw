# Working on Workstream

Rules for anyone working in this repository, person or agent.

## Written to be public

The repository is private now and is meant to become public, history
included. Never commit account ids, tokens, private hostnames, addresses,
personal paths, or details of private projects. Those belong in untracked
configuration. `scripts/leakcheck.sh` must pass before every commit and
push.

## Everything is a plugin

- The kernel loads configuration, mounts plugins, routes calls and shuts
  down. Everything else is a plugin.
- A plugin owns its tables, migrations, commands, alert checks, status
  section and web panel. Another plugin calls its services and never reads
  its tables.
- What must change in one transaction belongs in one plugin.

## The knowledgebase (required)

[knowledgebase/](knowledgebase/README.md) holds what the code does not say
at a glance. Look for files on your area by name before you start, and
update them in the same change as the code. Every new file gets a line in
its folder's `README.md`.
