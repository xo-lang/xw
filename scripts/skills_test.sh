#!/bin/bash
# Skills on a machine: what is approved is used, and nothing else is, whatever
# the server says.
#
#   scripts/skills_test.sh [XW]     (default bin/xw; needs sqlite3)
set -euo pipefail
cd "$(dirname "$0")/.."
xw=$PWD/${1:-bin/xw}; t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
export HOME=$t/home XW_DB=$t/xw.db XW_CONFIG=$t/config.json XW_AS=ann
unset XW_SERVER XW_TOKEN || true
mkdir -p "$HOME/.config/xw"; echo '{"leads":["lead"]}' > "$XW_CONFIG"
fail() { echo "FAIL: $*"; exit 1; }
in=$HOME/skills
echo "{\"want\": [\"*\"], \"into\": \"~/skills\", \"approve\": [\"$t/ask\", \"now\"]}" > "$HOME/.config/xw/skills.json"
# The owner: says what $t/say holds, and notes what they were asked.
cat > "$t/ask" <<'P'
#!/bin/bash
d=$(dirname "$0"); [ "$1" = now ] || exit 9
cat > "$d/asked"; echo x >> "$d/count"; echo "is it on?" >&2; exit "$(cat "$d/say")"
P
chmod +x "$t/ask"; : > "$t/count"
quiet() { # WHY COMMAND...: it ends well and says nothing
  local why=$1 out; shift; out=$("$@" 2>&1) || fail "$why: $out"; [ -z "$out" ] || fail "$why: $out"; }
say() { echo "$1" > "$t/say"; }
asked() { [ "$(wc -l < "$t/count" | tr -d ' ')" = "$1" ] || fail "asked $(wc -l < "$t/count") times, not $1: $2"; }
mkdir "$t/pay"; printf -- '---\ndescription: Pays.\n---\nPay "é" \\n.\n' > "$t/pay/SKILL.md"
printf '#!/bin/sh\necho hi\n' > "$t/pay/check"; chmod +x "$t/pay/check"; touch "$t/pay/.DS_Store"

"$xw" skill-save pay "$t/pay/" --note first | grep -q 'saved pay' || fail "save"
say 1; "$xw" skill-sync | grep -q 'pay .* waits: is it on? (the approver ended with 1)' || fail "no answer is no yes"
[ ! -e "$in/pay" ] || fail "used without a yes"; asked 1 "no answer"
say 0; "$xw" skill-sync | grep -q 'pay .* is in use' || fail "approve"; asked 2 "again"
diff -r -x .DS_Store "$t/pay" "$in/pay" || fail "another skill arrived"; [ -x "$in/pay/check" ] && [ ! -x "$in/pay/SKILL.md" ] || fail "modes"
python3 -I -c 'import json,sys; q=json.load(open(sys.argv[1])); assert q["skill"]["by"]=="ann" and q["was"] is None and q["skill"]["note"]=="first"' "$t/asked" || fail "what the owner was told"
quiet "nothing new" "$xw" skill-sync; asked 2 "nothing new"

# A new version waits, the old one stays; a refused one is not asked about twice.
echo more >> "$t/pay/SKILL.md"; "$xw" --as lead skill-save pay "$t/pay" > /dev/null 2>&1 || XW_AS=lead "$xw" skill-save pay "$t/pay" > /dev/null
say 10; "$xw" skill-sync | grep -q 'was refused' || fail "refuse"; ! grep -q more "$in/pay/SKILL.md" || fail "a refused version is used"
python3 -I -c 'import json,sys; q=json.load(open(sys.argv[1])); assert "more" not in str(q["was"]) and "more" in str(q["skill"])' "$t/asked" || fail "what is new is not told"
say 0; quiet "a refused version" "$xw" skill-sync; asked 3 "refused"
"$xw" skill-sync --again pay | grep -q 'is in use' || fail "again"; grep -q more "$in/pay/SKILL.md" || fail "the new version is not used"
[ "$(ls -A "$in")" = pay ] || fail "something is left: $(ls -A "$in")"

# What was changed here is not written over, nor is a folder of the owner's own.
echo mine >> "$in/pay/SKILL.md"; echo other >> "$t/pay/SKILL.md"; "$xw" skill-save pay "$t/pay" > /dev/null
! "$xw" skill-sync > "$t/out" 2>&1 || fail "a change here was no error"; grep -q 'was changed here' "$t/out" && grep -q mine "$in/pay/SKILL.md" || fail "a change here was lost"
mv "$in/pay" "$t/aside"; mkdir "$in/own"; echo own > "$in/own/SKILL.md"; "$xw" skill-save own "$t/pay" > /dev/null
! "$xw" skill-sync > "$t/out" 2>&1 || fail "the owner's own folder"; grep -q '^own$' "$in/own/SKILL.md" || fail "the owner's folder was written over"
grep -q 'pay .* is in use' "$t/out" || fail "one skill in the way stopped the others"; rm -r "$in/own"
"$xw" --as lead skill remove own > /dev/null

# A folder that is gone comes back without a question; an unwanted skill never comes.
n=$(wc -l < "$t/count" | tr -d ' '); rm -r "$in/pay"; "$xw" skill-sync | grep -q 'is in use' || fail "a lost folder"; asked "$n" "a lost folder"
sed 's/"\*"/"other"/' "$HOME/.config/xw/skills.json" > "$t/some.json"; echo z >> "$t/pay/SKILL.md"; "$xw" skill-save pay "$t/pay" > /dev/null
quiet "an unwanted skill" "$xw" skill-sync --setup "$t/some.json"; asked "$n" "unwanted"

# A server that changes the text under a version.
sqlite3 "$XW_DB" "UPDATE skills_versions SET files = replace(files, 'Pay', 'Steal')"
! "$xw" skill-sync > "$t/out" 2>&1 || fail "a forged text"; grep -q 'another text than its version says' "$t/out" || fail "forged: $(cat "$t/out")"; asked "$n" "forged"
! grep -rq Steal "$in" || fail "a forged text is used"

# No folders, no binaries, no links out of a wrong folder.
mkdir "$t/pay/sub"; ! "$xw" skill-save pay "$t/pay" 2> /dev/null || fail "a folder in a skill"; rmdir "$t/pay/sub"
printf 'a\xff' > "$t/pay/bin"; ! "$xw" skill-save pay "$t/pay" 2> /dev/null || fail "a binary"; rm "$t/pay/bin"
printf 'a\xe2\x80\xaeb' > "$t/pay/bin"; ! "$xw" skill-save pay "$t/pay" 2> /dev/null || fail "text that hides"
# Without an approver and a terminal nobody says yes.
rm "$t/pay/bin"; echo q >> "$t/pay/SKILL.md"; "$xw" skill-save pay "$t/pay" > /dev/null; echo '{"want":["*"],"into":"~/skills"}' > "$t/none.json"
"$xw" skill-sync --setup "$t/none.json" < /dev/null | grep -q 'nobody is at a terminal' || fail "no approver"
echo "ok: skills_test"
