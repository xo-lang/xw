# Holds and claims

Status: Built 2026-12-23 (`holds/`, `claims/`)

Two small plugins for agents that work on one repository at the same time.

## Holds

A lead holds paths while something there must not change. Workstream cannot stop a
change itself: whatever puts changes on the main line asks first.

```sh
xw hold add "src/http/ docs/*.md" the rewrite lands first
xw hold check --paths "$(git diff --name-only main...)" --change fix-login   # fails and says why when held
xw hold check --paths "..." --ok 3                                           # a lead let it pass hold 3
xw hold release 3
```

- A path covers itself and all that is under it; `*` is any run of characters,
  slashes too.
- `@NAME` is a group that only the checking script can work out, like all files
  that one program is built from. Workstream answers which groups live holds name, and
  the script says with `--groups` which of them the change touches. Without that
  word the check fails: a guess would let a held change in.
- With `--json` the answer is `{held, ask}` and a hold is no failure, so a script
  can tell "held" from "no answer". What it does without an answer is its choice.
- `--ok` is not checked: whoever asks could as well not ask. A hold prevents
  accidents, not bad will.
- A held change is an alert for the leads for two hours after its last try, until
  the hold is released.

## Claims

The next number of a series, like decisions or error codes. Agents who look for
the highest number in their own copy of the files take the same one.

```sh
xw claim next adr --after 41 --digits 4 http client   # 0042
xw claim next E09 --after 22 --digits 2 --prefix E09  # E0923
```

- The number is one more than `--after` (what the caller saw in the files) and
  every claim of the series. One transaction reads and writes it.
- A claim is never removed, so a number never means two things, also when the
  work it was for is dropped.
- `xw claim record` brings in claims from elsewhere, and can be repeated.
