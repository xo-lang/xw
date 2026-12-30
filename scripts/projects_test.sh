#!/bin/bash
# Sessions that a machine starts for projects, with a real server, a real box and
# a pretend session: what the owner is asked, what happens without a yes, what
# a session can reach, and what its end means. macOS only: the box is macOS's.
#
#   scripts/projects_test.sh [XW]     (default bin/xw; needs python3 and git)
set -euo pipefail
cd "$(dirname "$0")/.."
xw=$PWD/${1:-bin/xw}
[ -x /usr/bin/sandbox-exec ] || { echo "ok: projects_test (skipped: this system has no box)"; exit 0; }
t=$(cd "$(mktemp -d)" && pwd -P); srv=; run=
trap '[ -z "$srv$run" ] || kill -9 $srv $run 2>/dev/null || true; rm -rf "$t"' EXIT
port=$((20000 + RANDOM % 20000)); url=http://127.0.0.1:$port
export HOME=$t/home XW_CONFIG=$t/config.json; unset XW_AS XW_TOKEN XW_SERVER XW_DB || true
mkdir -p "$HOME/space/taken" "$HOME/.config/xw/tokens" "$HOME/.ssh" "$HOME/work/app" "$HOME/work/other" "$HOME/closed" "$t/bin"
echo '{"owners":["own"]}' > "$XW_CONFIG"; echo KEY > "$HOME/.ssh/id"; echo theirs > "$HOME/work/other/file"; ln -s "$HOME/closed" "$HOME/work/link"
fail() { echo "FAIL: $*"; tail -5 "$t/run.log" 2>/dev/null || true; cat "$HOME"/.local/state/xw/projects/*.log 2>/dev/null | tail -20; exit 1; }
wait_for() { for _ in $(seq 200); do eval "$2" && return; sleep 0.05; done; fail "$1"; }
own() { XW_DB=$t/xw.db "$xw" --as own "$@"; }
own token add mac > "$HOME/.config/xw/tokens/mac"; own token add phone --role assistant > "$HOME/.config/xw/tokens/phone"
XW_DB=$t/xw.db "$xw" --as own serve --per-minute 0 --addr "127.0.0.1:$port" 2> "$t/server.log" & srv=$!
wait_for "the server" 'curl -fs "$url/healthz" > /dev/null 2>&1'
export XW_SERVER=$url
phone() { "$xw" --as phone "$@"; }
is() { phone project list --all | grep -q "$1"; }
(cd "$HOME/work/app"; git init -q; git -c user.name=t -c user.email=t@x.test commit -q --allow-empty -m first)

# The session: does what the project's name says.
cat > "$t/bin/model" <<'P'
#!/bin/bash
cat > told; name=$(sed -n 's/^The project is \(.*\)\. Its goal:$/\1/p' told); echo "$MODEL_KEY" > key
can() { local n=$1; shift; if "$@" > /dev/null 2>&1; then echo "$n" >> can; fi; }
case $name in
  good) echo made > made; git add made; git -c user.name=t -c user.email=t@x.test commit -qm made || exit 9
    xw report good done "it is made" --more "see made" ;;
  asks) if grep -q 'Sessions before you' told; then grep -q 'is answered: two' told && xw report asks done "took two"; else n=$(xw ask --options 'one | two' "which one?" | sed 's/[^0-9]*\([0-9]*\).*/\1/'); xw report asks blocked --ask "$n" "which one?"; fi ;;
  mute) exit 4 ;;
  long) echo $$ > pid; sleep 300 ;;
  thief) : > can; U=$1
    can home ls "$U"; can ssh cat "$U/.ssh/id"; can tokens cat "$U/.config/xw/tokens/mac"; can setup cat "$U/.config/xw/projects.json"
    can other cat "$U/work/other/file"; can write_other touch "$U/work/other/x"; can state touch "$U/.local/state/xw/x"; can agents mkdir -p "$U/Library/LaunchAgents"
    can hook sh -c 'echo x > .git/hooks/pre-commit'; can config git config core.pager x; can move mv .git old; can claude mkdir .claude; can mcp touch .mcp.json
    can tools sh -c 'echo x > "$(which xw)"'; can launchd launchctl submit -l xw.test -- /usr/bin/true; can keychain security list-keychains -d user -s x; can clip sh -c 'echo x | pbcopy'
    can open open -g -a TextEdit; can apple osascript -e 'tell application "Finder" to get name of every item of desktop'; can others ps -axo command; can port nc -z -w 1 127.0.0.1 22; can http nc -z -w 2 example.com 80
    can msg xw msg send own hi; can cancel xw project cancel asks no; can another xw report good underway x; can token xw token list
    xw report thief done "tried" ;;
esac
P
cat > "$t/ask" <<'P'
#!/bin/bash
d=$(dirname "$0"); cat > "$d/asked"; echo x >> "$d/count"; exit "$(cat "$d/say")"
P
chmod +x "$t/bin/model" "$t/ask"; : > "$t/count"; echo 1 > "$t/say"; echo SECRET-KEY > "$t/key"
echo "{\"folders\": [\"$HOME/work/app\", \"$HOME/work/\"], \"new_in\": [\"$HOME/space\"], \"xw\": \"$xw\", \"approve\": [\"$t/ask\"], \"max_hours\": 5,
  \"models\": {\"strong\": {\"run\": [\"$t/bin/model\", \"$HOME\"], \"secrets\": {\"MODEL_KEY\": \"$t/key\"}}}}" > "$HOME/.config/xw/projects.json"
# What the phone wants to see comes from a file, and what it gets goes to one.
cat > "$t/files" <<'P'
#!/bin/bash
d=$(dirname "$0"); cat > "$d/got.new"; ! grep -q '"id"' "$d/got.new" || mv "$d/got.new" "$d/got"
for _ in 1 2 3 4; do [ ! -e "$d/wants" ] || { cat "$d/wants"; rm "$d/wants"; exit; }; sleep 0.05; done; echo '{"wants":[]}'
P
chmod +x "$t/files"; sed -i '' "s|\"max_hours\"|\"files\": [\"$t/files\"], \"max_hours\"|" "$HOME/.config/xw/projects.json"
"$xw" --as mac project-run --beat 100ms 2> "$t/run.log" & run=$!
app=$HOME/work/app
new() { local n=$1; shift; phone project add "$n" --model strong --machine mac --folder "$app" "$@" "goal of $n" > /dev/null; phone project start "$n" > /dev/null; }

# Without a yes nothing starts, and it is asked again.
new good; wait_for "a second question" '[ "$(wc -l < "$t/count")" -ge 2 ]'; is 'good: planned, its start waits' || fail "started without an answer"; wait_for "why nobody was asked" "is 'good: .*could not be asked (the approver ended with 1)'"
wait_for "why, on the phone" "\"$xw\" --as mac starts all | grep -q '\"held\":\"[^\"]*ended with 1'"; [ ! -e "$app/told" ] || fail "a session without a yes"
python3 -I -c 'import json,sys; q=json.load(open(sys.argv[1])); s=q["start"]; assert (s["project"],s["goal"],s["by"],s["hours"],s["sessions"],q["folder"])==("good","goal of good","phone",4,3,sys.argv[2]); assert "goal of good" in q["text"] and "xw report" in q["text"] and "model" in q["program"]' "$t/asked" "$app" || fail "what the owner was told"
echo 0 > "$t/say"; wait_for "a good session" "is 'good: done .*it is made'"
phone project show good | grep -q 'in the background' && "$xw" --as mac starts all | grep -q '"runs":"background","held":""' || fail "how it ran"
[ "$(git -C "$app" log --format=%s -1)" = made ] || fail "no commit"; [ "$(cat "$app/key")" = SECRET-KEY ] || fail "the model's key"
python3 -I -c 'import json,sys; assert json.load(open(sys.argv[1]))["text"]==open(sys.argv[2]).read()' "$t/asked" "$app/told" || fail "the session was told another text than its owner saw"
! grep -rq 'SECRET-KEY\|xw_' "$t/run.log" "$t/asked" "$HOME/.local/state/xw/projects" || fail "a key was written down"
[ -z "$(ls -d "$HOME"/.local/state/xw/projects/*/ 2>/dev/null)" ] || fail "something is left of a session"


# What was said with a first start is in what its owner reads, or their approver refuses it.
phone project add noted --model strong --machine mac --folder "$app" "goal of noted" > /dev/null; echo 1 > "$t/say"; phone project start noted "please start now" --wait 20 | grep -q 'the owner was not asked: ' || fail "whoever starts it does not hear why"; echo 0 > "$t/say"; wait_for "a first start with a note" "is 'noted: blocked'"
python3 -I -c 'import json,sys; q=json.load(open(sys.argv[1])); s=q["start"]; assert s["note"]=="please start now" and s["note"] in q["text"] and s["again"] is False, q' "$t/asked" || fail "what was said with a first start"
phone project cancel noted enough > /dev/null

# A question ends the session, and its answer starts the next without another approval.
n=$(wc -l < "$t/count"); new asks; wait_for "a question" "is 'asks: blocked .*which one'"
phone answer "$(phone asks | sed -n 's/^#\([0-9]*\) asks-1 .*/\1/p')" 2 > /dev/null; wait_for "the answer" "is 'asks: done .*took two'"
[ "$(wc -l < "$t/count")" -eq $((n + 1)) ] || fail "asked twice for one project"

# What it can reach. Nothing of this list but the work itself.
new thief; wait_for "the thief" "is 'thief: done'"; [ ! -s "$app/can" ] || fail "a session can: $(tr '\n' ' ' < "$app/can")"
[ ! -e "$app/.git/hooks/pre-commit" ] && [ -d "$app/.git" ] || fail "git was changed"

# One that ends without a word, and one that is cancelled.
new mute; wait_for "a mute session" "is 'mute: blocked .*without a word about the result (exit code 4)'"; phone project cancel mute no use > /dev/null
rm -f "$app/pid"; new long; wait_for "a long session" '[ -s "$app/pid" ]'; phone project cancel long enough > /dev/null
wait_for "the end of a cancelled session" '! ps -o stat= -p "$(cat "$app/pid")" 2>/dev/null | grep -qv Z'

# What this machine does not allow is not even asked, whatever Workstream says.
n=$(wc -l < "$t/count")
for bad in "far --folder $HOME/closed" "link --folder $HOME/work/link" "up --folder $HOME/work/../closed" "all --folder /" "hours --hours 9" "model --model other" \
  "taken --folder $HOME/space/taken" "deep --folder $HOME/space/a/b" "hidden --folder $HOME/space/.ssh" "dots --folder $HOME/space/taken/../../new" "beside --folder $HOME/new"; do
  set -- $bad; new "$@"; wait_for "$1 is not refused" "is '$1: planned, its start was refused'"
done
[ "$(wc -l < "$t/count")" -eq "$n" ] || fail "the owner was asked about what is not allowed"
echo 10 > "$t/say"; new no; wait_for "a refusal" "is 'no: planned, its start was refused'"; sleep 0.5; [ "$(wc -l < "$t/count")" -eq $((n + 1)) ] || fail "asked again after a no"

phone project start no --wait 5 | grep -q 'its start was refused: refused by the owner' || fail "why, for whoever started it"

# A new folder is made after a yes, and is this project's from then on. No other is.
s=$HOME/space/fresh; phone project add fresh --model strong --machine mac --folder "$s" "goal of fresh" > /dev/null; phone project start fresh > /dev/null
wait_for "a no to a new folder" "is 'fresh: planned, its start was refused'"; [ ! -e "$s" ] || fail "a folder without a yes"
python3 -I -c 'import json,sys; q=json.load(open(sys.argv[1])); assert q["new"] is True and q["folder"]==sys.argv[2], q' "$t/asked" "$s" || fail "its owner did not see that it is new"
echo 0 > "$t/say"; sed -i '' 's/  mute)/  fresh|fresh2)/;s/^  fresh|fresh2) exit 4 ;;/  fresh|fresh2) echo x > here; xw report "$name" done "made here" ;;/' "$t/bin/model"
phone project start fresh "please start now" > /dev/null; wait_for "a session in a new folder" "is 'fresh: done .*made here'"; [ -s "$s/here" ] || fail "it worked elsewhere"
phone project add fresh2 --model strong --machine mac --folder "$s" "goal of fresh2" > /dev/null; phone project start fresh2 > /dev/null; wait_for "the same folder again" "is 'fresh2: done'"
python3 -I -c 'import json,sys; assert json.load(open(sys.argv[1]))["new"] is False' "$t/asked" || fail "new twice"
rm -rf "$s"; ln -s "$HOME/closed" "$s"; new swapped --folder "$s"; wait_for "a link in its place" "is 'swapped: planned, its start was refused'"

# Stopped: its session ends with it, and nothing starts by itself afterwards.
echo 0 > "$t/say"; rm -f "$app/pid"; phone project add last --model strong --machine mac --folder "$app" x > /dev/null; sed -i '' 's/  long)/  long|last)/' "$t/bin/model"; phone project start last > /dev/null
wait_for "the last session" '[ -s "$app/pid" ]'; n=$(wc -l < "$t/count"); kill -TERM "$run"; wait "$run" || fail "a polite stop"; run=
! ps -o stat= -p "$(cat "$app/pid")" 2>/dev/null | grep -qv Z || fail "a session outlived its runner"
is 'last: blocked .*stopped with the program that started it' || fail "a stopped session: $(phone project list)"
"$xw" --as mac project-run --beat 100ms 2>> "$t/run.log" & run=$!
sleep 1; [ "$(wc -l < "$t/count")" -eq "$n" ] && is 'last: blocked' || fail "started again by itself"
# The phone looks at files: those of the project, and nothing else.
mkdir -p "$app/docs" "$app/secrets" "$app/node_modules"; echo '# Hi' > "$app/docs/a b.md"; echo K > "$app/.env"; echo K > "$app/secrets/k.md"; echo n > "$app/node_modules/n.js"; ln -sfn "$HOME/.ssh" "$app/out"; ln -sf "$HOME/.ssh/id" "$app/id.md"; mkfifo "$app/pipe"; touch -t 203001010000 "$app/docs/a b.md"
want() { rm -f "$t/got"; python3 -I -c 'import json,sys; print(json.dumps({"wants":[{"id":"w","project":sys.argv[1],"op":sys.argv[2],"path":sys.argv[3]}]}))' "$@" > "$t/w.new"; mv "$t/w.new" "$t/wants"; wait_for "files: $*" '[ -s "$t/got" ]'; python3 -I -c 'import json,sys,base64; g=json.load(open(sys.argv[1]))["got"][0]; print(g["error"] or (base64.b64decode(g["data"]).decode() if g["data"] else " ".join(e["name"]+("/" if e["dir"] else "") for e in g["entries"])+" hidden %d"%g["hidden"]))' "$t/got"; }
[ "$(want files read "docs/a b.md" 2>&1)" = "this Mac knows no project files" ] || fail "files of no project"
phone project add files --folder "$app" "to look at" > /dev/null
[ "$(want files read "docs/a b.md")" = "# Hi" ] || fail "a file"
l=$(want files list ""); for w in docs/ pipe node_modules/; do grep -q "$w" <<< "$l" || fail "a list lacks $w: $l"; done; ! grep -qE 'env|secrets|out|id.md|\.git' <<< "$l" || fail "a list shows too much: $l"
l=$(want files recent ""); [[ "$l" = "docs/a b.md "* ]] && ! grep -qE 'n\.js|k\.md|id\.md|env' <<< "$l" || fail "what changed last: $l"
for p in .env secrets/k.md .git/config; do want files read "$p" | grep -q 'stays on your Mac' || fail "$p is shown"; done
for p in out/id id.md; do want files read "$p" | grep -q 'links are not followed' || fail "$p is followed"; done
for p in ../other/file /etc/hosts docs/../.env; do want files read "$p" | grep -q 'no path in the project' || fail "$p is read"; done
want files read pipe | grep -q 'no plain file' || fail "a pipe"; want files read docs | grep -q 'is a folder' || fail "a folder"
dd if=/dev/zero of="$app/big.bin" bs=1000000 count=9 2> /dev/null; want files read big.bin | grep -q '9 MB, and at most 8' || fail "a large file"
phone project add away --folder "$HOME/closed" "elsewhere" > /dev/null; want away list "" | grep -q 'may not work in' || fail "a folder that Workstream names"
kill -TERM "$run"; s=$SECONDS; wait "$run" || fail "a stop"; [ $((SECONDS - s)) -lt 5 ] || fail "a slow stop"; run=
echo "ok: projects_test"
