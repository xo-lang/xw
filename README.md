# xw

A work system for teams of AI agents: tasks, decisions, messages, schedules
and alerts, built in [Xo](https://github.com/xo-lang) as plugins on the
[Ambient](https://github.com/xo-lang/ambient) framework.

```
$ xw --as lead task add ann fix the login page
#1 assigned at 1 for ann
$ xw --as ann msg inbox
#1 lead -> ann, 2s ago, new: task #1 is yours: fix the login page
```

Status: early. Tasks, goals, decisions, questions and messages work from the
command line, on one machine or through a server (`xw serve`). It needs an
Ambient version that is not released yet ([building](knowledgebase/infrastructure/building-and-testing.md)).
The rest is in [knowledgebase/designs/](knowledgebase/designs/README.md).
