#!/bin/sh
# Fails when anything sensitive is in the files or the whole history: secrets
# (gitleaks), home directory paths and public IPv4 addresses, and the private
# strings listed one per line in an untracked file. Prints where, never what.
#
#   scripts/leakcheck.sh [REPO]
#
# XW_PRIVATE_LIST names the list (default ~/.config/xw/private-strings.txt;
# blank lines and # comments are skipped). No list, or no gitleaks, fails.
set -eu
repo=${1:-$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)}
list=${XW_PRIVATE_LIST:-$HOME/.config/xw/private-strings.txt}
command -v gitleaks >/dev/null || { echo "leakcheck: gitleaks not found" >&2; exit 2; }
[ -s "$list" ] || { echo "leakcheck: no private list at $list" >&2; exit 2; }
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
grep -vE '^[[:space:]]*(#|$)' "$list" > "$tmp/list" || { echo "leakcheck: the private list is empty" >&2; exit 2; }
cd "$repo"
bad=0

gitleaks git --no-banner --redact --log-level error . >"$tmp/gl" 2>&1 || { echo "leakcheck: gitleaks found a secret in the history"; cat "$tmp/gl"; bad=1; }

# Files to be committed (tracked, or new and not ignored).
git ls-files -co --exclude-standard | while IFS= read -r f; do
	[ -f "$f" ] || continue
	mkdir -p "$tmp/tree/$(dirname "$f")"; cp "$f" "$tmp/tree/$f"
done
mkdir -p "$tmp/tree"
gitleaks dir --no-banner --redact --log-level error "$tmp/tree" >"$tmp/gl" 2>&1 || { echo "leakcheck: gitleaks found a secret in the files"; cat "$tmp/gl"; bad=1; }

# Every commit's message and patch, one file a commit, named by its hash.
mkdir "$tmp/hist"
commits=$(git rev-list --all --count)
for c in $(git rev-list --all); do git show --format=%B --text "$c" > "$tmp/hist/$c"; done

home='/(Users|home)/[a-z][a-z0-9_-]+/'
# An address on its own: allowed ones (loopback, private, documentation) go first.
okip='(127|10|0|255)(\.[0-9]{1,3}){3}|192\.168(\.[0-9]{1,3}){2}|192\.0\.2\.[0-9]{1,3}|198\.51\.100\.[0-9]{1,3}|203\.0\.113\.[0-9]{1,3}'
public_ips() { perl -ne 'BEGIN { $ok = shift } while (/(?<![0-9.])((?:[0-9]{1,3}\.){3}[0-9]{1,3})(?![0-9]|\.[0-9])/g) { print "$ARGV:$.\n" if $1 !~ /^(?:$ok)$/ } close ARGV if eof' "$okip" $(find . -type f | sed 's/ /?/g'); }
for where in tree hist; do
	cd "$tmp/$where"
	hit=$(grep -rlFi -f "$tmp/list" . || true)
	[ -z "$hit" ] || { echo "leakcheck: a private string is in ($where):"; echo "$hit"; bad=1; }
	hit=$(grep -rnE "$home" . | grep -vE '/(Users|home)/(me|you|user|runner)/' | cut -d: -f1,2 || true)
	[ -z "$hit" ] || { echo "leakcheck: a home directory path is in ($where):"; echo "$hit"; bad=1; }
	hit=$(public_ips | sort -u)
	[ -z "$hit" ] || { echo "leakcheck: a public IPv4 address is in ($where):"; echo "$hit"; bad=1; }
done
[ "$bad" = 0 ] || exit 1
echo "ok: leakcheck passed ($commits commits)"
