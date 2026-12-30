#!/bin/bash
# Sessions that the owner opened themself, with a real server and a pretend Claude Code and agy:
# what is seen of them, that nothing reaches one before its owner approved that, how messages and
# answers go, and that it can be taken back.
#
#   scripts/windows_test.sh [XW]     (default bin/xw; needs python3; macOS)
set -euo pipefail
cd "$(dirname "$0")/.."
xw=$PWD/${1:-bin/xw}
[ -x /usr/bin/sandbox-exec ] || { echo "ok: windows_test (skipped: project-run needs macOS)"; exit 0; }
t=$(cd "$(mktemp -d)" && pwd -P); P=(); socks=$(mktemp -d /tmp/xwwin.XXXXXX)
trap 'kill "${P[@]}" 2>/dev/null || true; sleep 0.3; kill -9 "${P[@]}" 2>/dev/null || true; rm -rf "${t:?}" "${socks:?}"' EXIT
port=$((20000 + RANDOM % 20000)); export HOME="$t/it's home" XW_CONFIG=$t/config.json; unset XW_AS XW_TOKEN XW_SERVER XW_DB CLAUDE_CONFIG_DIR || true
mkdir -p "$HOME/.config/xw/tokens" "$HOME/space/shop" "$HOME/.claude/sessions" "$HOME/.claude/projects/x" "$HOME/.local/state/xw/sessions" "$t/bin"; echo '{"owners":["own"]}' > "$XW_CONFIG"
fail() { echo "FAIL: $*"; phone window list || true; tail -5 "$t/run.log" "$t/shown" 2>/dev/null | cut -c1-1500 || true; exit 1; }
wait_for() { for _ in $(seq 200); do eval "$2" && return; sleep 0.05; done; fail "$1"; }
own() { XW_DB=$t/xw.db "$xw" --as own "$@"; }; phone() { "$xw" --as phone "$@"; }; ann() { "$xw" --as ann "$@"; }
own token add mac > "$HOME/.config/xw/tokens/mac"; own token add phone --role assistant > "$HOME/.config/xw/tokens/phone"; own token add ann > "$HOME/.config/xw/tokens/ann"
XW_DB=$t/xw.db "$xw" --as own serve --per-minute 0 --addr "127.0.0.1:$port" 2> "$t/server.log" & P+=($!); export XW_SERVER=http://127.0.0.1:$port

# A window of Claude Code: its note, its socket and its record. It answers what it is told, except
# that it stays in a step while $t/busy is there.
cat > "$t/win.py" <<'P'
import json, os, re, socket, sys, time
id, name, kind, t, socks = sys.argv[1:]; home = os.path.expanduser('~/.claude'); me = f'{home}/sessions/{os.getpid()}.json'; log = f'{home}/projects/x/{id}.jsonl'
path = f'{socks}/{os.getpid()}'; s = socket.socket(socket.AF_UNIX); s.bind(path); s.listen(5)
def note(status): json.dump({'pid': os.getpid(), 'sessionId': id, 'cwd': os.path.expanduser('~/space/shop'), 'name': name, 'nameSource': 'made-up' if name == 'x-1' else 'auto', 'kind': kind, 'status': status, 'peerProtocol': 1, 'messagingSocketPath': path}, open(me + '.new', 'w')); os.rename(me + '.new', me)
def wrote(**k): open(log, 'a').write(json.dumps({'timestamp': '2026-01-02T03:04:05Z'} | k, separators=(',', ':')) + '\n')
def said(why, *blocks): wrote(type='assistant', message={'stop_reason': why, 'content': list(blocks)})
wrote(type='user', message={'content': 'an earlier private word'}); note('idle')
while True:
    c, _ = s.accept(); m = json.loads(b''.join(iter(lambda: c.recv(4096), b''))); text = m['message']['content']; note('busy')
    open(f'{t}/{name}.heard', 'a').write(text + '\n')
    wrote(type='queue-operation', content=text); wrote(type='user', isMeta=True, origin={'kind': 'peer'}, message={'content': text})
    said('tool_use', {'type': 'text', 'text': 'I look'}, {'type': 'tool_use', 'name': 'Bash', 'input': {'command': 'ls'}}); wrote(type='user', message={'content': [{'type': 'tool_result', 'content': 'x'}]})
    while os.path.exists(t + '/busy'): time.sleep(0.05)
    if 'stop it' in text: wrote(type='user', message={'content': [{'type': 'text', 'text': '[Request interrupted by user]'}]})
    else: said('end_turn', {'type': 'text', 'text': 'It is 51. API_TOKEN=abc123'})
    note('idle')
P
window() { python3 "$t/win.py" "$1" "$2" "$3" "$t" "$socks" & W=$!; P+=($W); }
window s-1 "Shop bugs" interactive; shop=$W; window s-2 "Private notes" interactive; window s-3 "A helper" headless; window s-6 x-1 interactive
# A project's own tab is none of them, and neither is one whose process is gone.
window s-4 "Of a project" interactive; mkdir -p "$HOME/.local/state/xw/tabs/fix"; echo '{"id":"tab-1","session":"s-4","harness":"claude"}' > "$HOME/.local/state/xw/tabs/fix/tab.json"
echo '{"pid":999999,"sessionId":"s-5","cwd":"/x","name":"Killed","kind":"interactive","status":"idle","peerProtocol":1,"messagingSocketPath":"/x"}' > "$HOME/.claude/sessions/999999.json"

# agy with three conversations: one of today, an old one and an archived one.
cat > "$t/agy.py" <<'P'
import datetime, http.server, json, os, re, sys
home = os.path.expanduser('~'); now = datetime.datetime.now(datetime.timezone.utc); ago = lambda h: (now - datetime.timedelta(hours=h)).isoformat().replace('+00:00', 'Z')
at = [{'workspaceFolderAbsoluteUri': 'file://' + home.replace(' ', '%20') + '/space/shop'}]
T = {'g-1': {'summary': 'x', 'annotations': {'title': 'Poems'}, 'lastUserInputTime': ago(1)}, 'g-2': {'summary': 'Old', 'lastUserInputTime': ago(90)}, 'g-3': {'summary': 'Gone', 'annotations': {'archived': True}, 'lastUserInputTime': ago(1)}}
for v in T.values(): v |= {'status': 'CASCADE_RUN_STATUS_IDLE', 'workspaces': at}
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_POST(self):
        b = json.loads(self.rfile.read(int(self.headers['Content-Length']))); m = self.path.split('/')[-1]; out = {}
        assert self.headers['x-codeium-csrf-token'] == 'key'
        if m == 'GetAllCascadeTrajectories': out = {'trajectorySummaries': T}
        if m == 'SendUserCascadeMessage':
            d = f"{home}/.gemini/antigravity-cli/brain/{b['cascadeId']}/.system_generated/logs"; os.makedirs(d, exist_ok=True); f = open(d + '/transcript.jsonl', 'a')
            for l in [{'type': 'USER_INPUT', 'content': b['items'][0]['text']}, {'type': 'PLANNER_RESPONSE', 'content': 'A line.'}]: f.write(json.dumps(l, separators=(',', ':')) + '\n')
        o = json.dumps(out).encode(); self.send_response(200); self.send_header('Content-Length', str(len(o))); self.end_headers(); self.wfile.write(o)
s = http.server.ThreadingHTTPServer(('127.0.0.1', 0), H)
json.dump({'agent': 'someone', 'address': f'localhost:{s.server_port}', 'token': 'key'}, open(home + '/.local/state/xw/sessions/g-9.json', 'w')); s.serve_forever()
P
python3 "$t/agy.py" 2> "$t/agy.err" & P+=($!)

# The owner: says what $t/say has, and their phone shows and sends.
printf '#!/bin/sh\ncat > "%s/asked"; echo x >> "%s/asks"; while [ ! -e "%s/say" ]; do sleep 0.05; done; exit "$(cat "%s/say")"\n' "$t" "$t" "$t" "$t" > "$t/bin/ask"
printf '#!/bin/sh\ncat > "%s/shown.new"; mv "%s/shown.new" "%s/shown"; cat "%s/answers" 2>/dev/null || echo "{}"\n' "$t" "$t" "$t" "$t" > "$t/bin/show"; printf '#!/bin/sh\ncat >> "%s/told"; echo >> "%s/told"\n' "$t" "$t" > "$t/bin/tell"; : > "$t/told"; chmod +x "$t"/bin/*
cat > "$HOME/.config/xw/projects.json" <<J
{"folders":["$HOME/space/"],"new_in":["$HOME/space"],"xw":"$xw","approve":["$t/bin/ask"],"connect":["$t/bin/ask"],"show":["$t/bin/show"],"notify":["$t/bin/tell"],"models":{"claude":{"run":["/bin/true"]}}}
J
for _ in $(seq 100); do curl -fs "$XW_SERVER/healthz" > /dev/null && break; sleep 0.05; done
start() { "$xw" --as mac project-run --beat 100ms 2>> "$t/run.log" & run=$!; P+=($run); }
start
wait_for "the open sessions" "[ \"\$(phone window list | wc -l)\" -eq 4 ]"
phone window list > "$t/list"; for w in 'my-shop-bugs: "Shop bugs", Claude in shop, idle' 'my-private-notes: ' 'my-shop: "shop", Claude in shop' 'my-poems: "Poems", Gemini in shop, idle'; do grep -q "$w" "$t/list" || fail "the list lacks: $w"; done
! grep -q 'private word' "$t/shown" && ! phone window show my-shop-bugs | grep -q 'private word' || fail "what was said in it is seen before it is connected"
! ann window list 2> /dev/null || fail "anyone sees them"
! phone msg send my-shop-bugs hi 2> "$t/err" && grep -q 'is not connected' "$t/err" || fail "a message to one that is not connected"

# Its owner is asked, and nothing goes there before the answer, nor after a no.
phone window connect my-shop-bugs | grep -q 'asked on their phone' || fail "asking"
wait_for "the question" "[ -s '$t/asked' ]"; python3 -I -c 'import json,sys; q=json.load(open(sys.argv[1])); assert q=={"name":"my-shop-bugs","title":"Shop bugs","folder":"shop","program":"Claude","by":"phone"}, q' "$t/asked" || fail "what its owner is asked"
! phone msg send my-shop-bugs hi 2> /dev/null || fail "a message before the approval"
echo 10 > "$t/say"; wait_for "a no" "phone window list | grep -q 'my-shop-bugs.*did not want it connected'"; ! phone msg send my-shop-bugs hi 2> /dev/null || fail "a message after a no"
echo 0 > "$t/say"; phone window connect my-shop-bugs > /dev/null; wait_for "a yes" "phone window list | grep -q 'my-shop-bugs.*; connected'"

# Told, read once it goes on, and answered.
! ann msg send my-shop-bugs hi 2> /dev/null || fail "anyone writes to it"
touch "$t/busy"; phone msg send my-shop-bugs "What is 17 times 3?" | grep -q "session of the owner's own" || fail "sending"
state() { python3 -I -c 'import json,sys
p={p["name"]:p for p in json.load(open(sys.argv[1]))["projects"]}.get(sys.argv[2]) or {}
print(p.get("held"),p.get("hears"),[(w["by"],w["text"],w["state"]) for w in p.get("talk",[])])' "$t/shown" "$1"; }
wait_for "it was read" "state my-shop-bugs | grep -q \"times 3?', 'read'\""; wait_for "at work" "phone window list | grep -q 'my-shop-bugs.*at work'"; phone window show my-shop-bugs > "$t/show"; for w in 'at work' 'read, not answered yet' 'an earlier private word' 'used Bash: ls'; do grep -q "$w" "$t/show" || fail "a look lacks: $w"; done
rm "$t/busy"; wait_for "its answer" "state my-shop-bugs | grep -q \"'my-shop-bugs', 'It is 51. API_TOKEN=\\[hidden\\]'.*times 3?', 'answered'\""
phone inbox | grep -q 'from my-shop-bugs: It is 51' || fail "the assistant does not hear the answer"; [ "$(grep -c 'What is 17' "$t/Shop bugs.heard")" -eq 1 ] || fail "it was told twice"
wait_for "its owner is notified" "grep -q '\"project\":\"my-shop-bugs\",\"state\":\"answered\"' '$t/told'"; sleep 0.5; [ "$(grep -c answered "$t/told")" -eq 1 ] && ! grep -q 51 "$t/told" || fail "notified twice, or of what it said"

# From the phone, once, and only to a connected one.
echo '{"answers":[{"id":"00112233445566aa","project":"my-shop-bugs","report":0,"text":"from my phone"},{"id":"00112233445566bb","project":"my-private-notes","report":0,"text":"no way"}]}' > "$t/answers"
wait_for "the phone's message" "grep -q 'from my phone' '$t/Shop bugs.heard'"; wait_for "why the other did not get it" "grep -q '\"id\":\"00112233445566bb\",\"why\":\"my-private-notes is not connected' '$t/shown'"; rm "$t/answers"
wait_for "answered on the phone" "state my-shop-bugs | grep -q \"from my phone', 'answered'\""; [ ! -e "$t/Private notes.heard" ] || fail "one that was not connected heard something"

# Its owner stopped it: no answer comes, and what it says next is not taken for one.
phone msg send my-shop-bugs "stop it" > /dev/null; wait_for "a stopped one" "state my-shop-bugs | grep -q \"stop it', 'read'\""; wait_for "nothing is awaited" "! grep -q '\"told\"' \"\$HOME/.local/state/xw/windows.json\""

# agy.
phone window connect my-poems > /dev/null; wait_for "agy is connected" "phone window list | grep -q 'my-poems.*; connected'"; phone msg send my-poems "a line please" > /dev/null
wait_for "agy's answer" "state my-poems | grep -q \"'A line.'.*a line please', 'answered'\""

# The approval outlives the program, and the window: the same conversation goes on in a new one.
kill -TERM "$run"; wait "$run" || fail "a polite stop"; start; n=$(wc -l < "$t/asks"); kill "$shop"; wait_for "it is closed" "phone window list | grep -q 'my-shop-bugs.*its window is closed'"
! phone msg send my-shop-bugs hi 2> "$t/err" && grep -q 'is closed' "$t/err" || fail "a message to a closed one"
window s-1 "Shop bugs, again" interactive; wait_for "it is open again" "phone window list | grep -q 'my-shop-bugs: \"Shop bugs, again\".*; connected'"; phone msg send my-shop-bugs "still there" > /dev/null; wait_for "it hears again" "grep -q 'still there' '$t/Shop bugs, again.heard'"
[ "$(wc -l < "$t/asks")" -eq "$n" ] || fail "its owner was asked again"

# What a server says is not enough: the machine sends only to those its owner connected.
phone window disconnect my-shop-bugs > /dev/null; wait_for "it is let go" "! grep -q s-1 \"\$HOME/.local/state/xw/windows.json\" && phone window list | grep -q 'my-shop-bugs.*; not connected'"
kill -TERM "$run"; wait "$run" || fail "a polite stop"
python3 -I - "$t/xw.db" <<'P'
import sqlite3, sys
d = sqlite3.connect(sys.argv[1], timeout=5); d.execute("UPDATE projects_windows SET link = 'connected' WHERE name = 'my-shop-bugs'"); d.execute("INSERT INTO messages (at_ms, thread, sender, recipient, body) VALUES (1, 0, 'phone', 'my-shop-bugs', 'forged')"); d.commit()
P
start; wait_for "the machine knows better" "phone window list | grep -q 'my-shop-bugs.*; not connected'"; sleep 0.5; ! grep -q forged "$t/Shop bugs, again.heard" || fail "a server alone reached it"
echo "ok: windows_test"
