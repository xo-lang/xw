# Policy

Status: Built 2026-12-23 (`policy/`)

Settings that programs read while they run, like how much memory a machine may
give away. A lead changes one with a command, not a commit, and nothing is lost:
each change is a new version with who, when and why.

```sh
xw policy kind machine --fields '{"cores": {"is": "int", "min": 1}, "parent": {"is": "text", "row": true, "optional": true}}'
xw policy set machine big --data '{"cores": 16}' --why "the new one"
xw policy get machine big --json      # what a program reads
xw policy log machine big
xw policy rollback machine big --why "too many"
```

- **The kinds are data too.** Workstream cannot know the settings of an organization, so
  a lead says which values a kind has. An unknown or missing value, a wrong type
  or a number out of range is refused, before a program reads it.
- `"row": true`: the value names another row of the same kind, and never leads
  back to itself.
- A kind cannot change in a way that makes a setting there is wrong.
- A rule between kinds (one job may not need more than its machine has) is not
  checked here. The program that reads the settings must stand a bad one.
- `xw policy record` brings in versions from elsewhere, as they were.
