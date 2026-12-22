# Leak check

Last verified: 2026-12-22

`scripts/leakcheck.sh` must pass before every commit and push. It checks the
files and every commit's message and patch for:

- secrets (gitleaks, which it needs on `PATH`);
- home directory paths and public IPv4 addresses;
- the private strings in an untracked list, one per line:
  `~/.config/xw/private-strings.txt`, or the file `XW_PRIVATE_LIST` names.

It names the file or commit, never the string. With no list or no gitleaks
it fails instead of passing unchecked. It cannot recognize a sensitive fact
nobody listed, so it does not replace reading the code.

`scripts/leakcheck_test.sh` plants each kind of leak in a scratch
repository.
