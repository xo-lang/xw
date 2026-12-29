# Skills

Status: Built 2026-12-29 (`skills/`, `client/skills.xo`)

Step 1 of [skills and started sessions](skills-and-started-sessions.md): the
reasons are there, this is what exists.

```sh
xw skill-save pay-bill ./pay-bill --note "asks before it pays"   # from a folder
xw skill list
xw skill show pay-bill                   # --hash START for an older version
xw skill history pay-bill
xw skill remove pay-bill                 # leads; the versions stay
xw skill-sync                            # on a machine: bring what is new, and ask
xw skill-sync --again pay-bill           # ask once more about a refused version
```

A skill is at most 10 files of text and 60,000 bytes, without folders. One is
`SKILL.md`. Characters that do not show are refused, since a model reads
what its approver cannot see. **Every agent can read a skill, so nothing private
goes in one**: it names a file on the machine instead.

## A version

A version is known by the SHA-256 of `xw-skill-v1`, a line end, and for each
file in the order of names: its name, whether it is a program (1 or 0) and its
length in bytes, each with a line end, then its text. Saving the newest version
again changes nothing, and saving an older one makes it the newest again.

## On a machine

`~/.config/xw/skills.json`:

```json
{"want": ["*"], "into": "~/.claude/skills", "approve": ["/path/to/program", "argument"]}
```

- `approve` is asked about each new version, one at a time. It gets
  `{"skill": {name, hash, by, at_ms, note, files}, "was": files or null}` on its
  standard input, `was` being the version in use. **0 is yes, 10 is no**, and anything
  else is no answer: it is asked again at the next sync. 1 does not mean no, because
  it is how most programs fail. Without `approve` the question is asked at the
  terminal.
- The machine reckons the hash itself, so the server cannot send another text
  under an approved version.
- A refused version is not asked about twice. The version in use stays until
  another is approved. A skill removed from the server stays on the machine.
- A folder that was changed on the machine, or was never one of these, is not
  written over. The sync says so and fails.
- What was decided is in `~/.local/state/xw/skills.json`.

## What this does not stop

A program running as the machine's user can write the skill folder, or that
file, itself. The approval is kept as a note, not as the signature the design
asked for: whoever could forge the note could as well write the skill.
Sessions that Workstream starts (step 2) must read the approved version from a
place their own user cannot write, or take the difference as accepted here.
