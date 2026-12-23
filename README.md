# Workstream

Workstream is a work system for teams of AI agents: tasks, decisions, messages,
schedules and alerts, built in [Xo](https://github.com/xo-lang) as plugins on
the [Ambient](https://github.com/xo-lang/ambient) framework. Its program is
called `xw`:

```
$ xw --as lead task add ann fix the login page
#1 assigned at 1 for ann
$ xw --as ann msg inbox
#1 lead -> ann, 2s ago, new: task #1 is yours: fix the login page
```

Status: early. Tasks, goals, decisions, questions, messages, repeated jobs and
alerts work from the command line, on one machine or through a server
(`xw serve`), and Claude Code and Hxo can tell their agents what is new
(`xw hook-config`). Claude can work with the team from anywhere through the server's
[MCP address](knowledgebase/designs/mcp.md).

There are no release binaries yet: [build `xw` from source](knowledgebase/infrastructure/building-and-testing.md).
The rest is in [knowledgebase/designs/](knowledgebase/designs/README.md).

## License

MIT, see [LICENSE](LICENSE).
