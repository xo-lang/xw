# Building and testing

Last verified: 2026-12-28, with xo 0.66.7.

`xo` fetches [Ambient](https://github.com/xo-lang/ambient), the framework
Workstream is built on, in the version that `xo.mod` names. To try a change to
Ambient first, point an `xo.work` (ignored by git) at your copy:

```
xo preview

use .
use PATH/TO/ambient
```

```sh
xo check ./...
xo test --real ./...
xo build --release -o bin/xw .
scripts/process_test.sh     # real processes, started together and killed; about 15 s
scripts/server_test.sh      # a real server, killed under load; about 5 s
scripts/runner_test.sh     # hooks as harnesses call them, and the job runner; about 15 s
scripts/wake_test.sh        # names for running sessions, and waking idle ones; about 5 s
scripts/security_test.sh    # a server that lies, and a name without a token; about 2 s
scripts/skills_test.sh      # what a machine takes from the server, and what not; about 5 s
scripts/projects_test.sh    # sessions started for projects, and what they cannot reach; macOS, about 10 s
scripts/crosswalk_test.sh   # sessions in tabs, with a pretend Crosswalk, Claude and agy; macOS, about 40 s
scripts/windows_test.sh     # the owner's own sessions, seen and connected; macOS, about 10 s
scripts/leakcheck.sh        # before every commit and push
```

`XW_DB` and `XW_CONFIG` point the program at another database and
configuration, `XW_AS` is the default for `--as`.
`XW_SERVER` and `XW_TOKEN` send it to a server; an empty `XW_SERVER` keeps it
here whatever the configuration says.
