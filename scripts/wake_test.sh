#!/bin/bash
# Sessions that take a name while they run, and idle ones that are told of
# news: Claude Code by its socket, Hxo by its mailbox, agy by
# the process that holds the conversation.
# All three are stand-ins; no real session is touched.
#
#   scripts/wake_test.sh [XW]     (default bin/xw; needs sqlite3 and python3)
set -euo pipefail
cd "$(dirname "$0")/.."
xw=$PWD/${1:-bin/xw}; t=$(mktemp -d /tmp/xwwake.XXXXXX); pids=()
trap 'for p in "${pids[@]}"; do kill -9 "$p" 2>/dev/null || true; done; rm -rf "$t"' EXIT
export HOME=$t/home XW_DB=$t/xw.db XW_CONFIG=$t/config.json
unset XW_AS XW_SERVER XW_TOKEN CLAUDE_CODE_SESSION_ID ANTIGRAVITY_CONVERSATION_ID HXO_SESSION_ID ANTIGRAVITY_LS_ADDRESS ANTIGRAVITY_CSRF_TOKEN || true
mkdir -p "$HOME/.claude/sessions" "$HOME/.hxo/active"; echo '{"leads":["lead"]}' > "$XW_CONFIG"
fail() { echo "FAIL: $*"; tail -5 "$t/wake.log" 2>/dev/null || true; exit 1; }
wait_for() { for _ in $(seq 100); do eval "$2" && return; sleep 0.1; done; fail "$1"; }
lead() { "$xw" --as lead "$@"; }
for a in ann hal gem; do lead agent set $a > /dev/null; done

# A session takes a name, and its commands and hooks speak as it.
code=0; "$xw" register ann > /dev/null 2>&1 || code=$?; [ "$code" = 1 ] || fail "registered without a session"
code=0; CLAUDE_CODE_SESSION_ID=c1 "$xw" register nobody > /dev/null 2>&1 || code=$?; [ "$code" = 1 ] || fail "registered as an unknown agent"
CLAUDE_CODE_SESSION_ID=c1 "$xw" register ann | grep -q 'claude session is ann now' || fail "register"
CLAUDE_CODE_SESSION_ID=c1 "$xw" msg send hal hi > /dev/null
"$xw" --as hal msg inbox | grep -q 'ann' || fail "a registered session does not speak as its agent"
CLAUDE_CODE_SESSION_ID=c1 "$xw" --as gem msg send hal hi > /dev/null || fail "--as in a registered session"
note=$HOME/.local/state/xw/sessions/g1.json
ANTIGRAVITY_CONVERSATION_ID=g1 "$xw" register gem > /dev/null
# An address elsewhere is not noted: the token would go there.
ANTIGRAVITY_CONVERSATION_ID=g1 ANTIGRAVITY_LS_ADDRESS=example.com:80 ANTIGRAVITY_CSRF_TOKEN=tok "$xw" msg inbox > /dev/null
grep -q 'example\|tok"' "$note" && fail "noted an address that is not of this machine"

hook() { case $1 in
	claude) echo '{"hook_event_name":"'$2'","session_id":"c1"}' | "$xw" hook-run claude ;;
	agy) echo '{"hookEventName":"'$2'","conversationId":"g1"}' | "$xw" hook-run agy ;;
	hxo) HXO_EVENT=$2 HXO_SESSION_ID=h1 HXO_SESSION_NAME=hal "$xw" hook-run hxo ;;
	esac; }
[ "$(echo '{"hookEventName":"Stop","conversationId":"x9"}' | "$xw" hook-run agy)" = "{}" ] || fail "an unknown agy session"
hook claude SessionStart > /dev/null; hook agy SessionStart > /dev/null; hook hxo before_turn > /dev/null
hook claude Stop > /dev/null; [ "$(hook agy Stop)" = "{}" ] || fail "agy's empty answer"; hook hxo on_finish > /dev/null

cat > "$t/stand-ins.py" <<'P'
import http.server, json, os, socket, sys, threading
t = sys.argv[1]
s = socket.socket(socket.AF_UNIX); s.bind(t + "/c.sock"); s.listen(5)
def claude():
    while True:
        c, _ = s.accept()
        open(t + "/claude", "ab").write(b"".join(iter(lambda: c.recv(4096), b"")))
threading.Thread(target=claude, daemon=True).start()
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_POST(self):
        b = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        ok = self.headers.get("x-codeium-csrf-token") == "tok" and self.path.endswith("LanguageServerService/SendUserCascadeMessage")
        if ok: open(t + "/agy", "a").write(b["cascadeId"] + " " + b["items"][0]["text"] + "\n")
        self.send_response(200 if ok else 401); self.send_header("Content-Length", "2"); self.end_headers(); self.wfile.write(b"{}")
h = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H)
open(t + "/port", "w").write(str(h.server_port))
h.serve_forever()
P
python3 "$t/stand-ins.py" "$t" & pids+=($!)
wait_for "the stand-ins" '[ -s "$t/port" ]'
echo '{"sessionId":"c1","peerProtocol":1,"messagingSocketPath":"'"$t"'/c.sock"}' > "$HOME/.claude/sessions/1.json"
sed 's/c.sock/killed.sock/' "$HOME/.claude/sessions/1.json" > "$HOME/.claude/sessions/0.json"
echo '{"tag":"1","kind":"terminal","ms":1}' > "$HOME/.hxo/active/h1.host"

for a in ann hal gem; do lead msg send $a SECRET-NEWS > /dev/null; done
"$xw" --as mac wake-run --beat 200ms 2>> "$t/wake.log" & w=$!; pids+=($w)
sleep 1; [ ! -e "$t/claude" ] || fail "a session was woken the moment it stopped"
sqlite3 "$XW_DB" "UPDATE sessions SET seen_ms = seen_ms - 6000"
wait_for "Claude Code" 'grep -q "new for you, ann" "$t/claude" 2>/dev/null'
[ ! -e "$HOME/.hxo/mailboxes/h1.jsonl" ] || fail "a Hxo session that nothing holds was told"
echo '{"tag":"1","kind":"daemon","ms":'"$(python3 -c 'import time; print(int(time.time()*1000))')"'}' > "$HOME/.hxo/active/h1.host"
wait_for "Hxo" 'grep -q "new for you, hal" "$HOME/.hxo/mailboxes/h1.jsonl" 2>/dev/null'
wait_for "agy's address is not known" 'grep -q "until its agent runs an xw command" "$t/wake.log"'
sleep 0.6; [ "$(grep -c "was not told" "$t/wake.log")" -eq 1 ] || fail "the same failure was logged again"
# Any command its agent runs brings the address.
ANTIGRAVITY_CONVERSATION_ID=g1 ANTIGRAVITY_LS_ADDRESS=127.0.0.1:$(cat "$t/port") ANTIGRAVITY_CSRF_TOKEN=tok "$xw" queue > /dev/null
[ "$(python3 -c 'import os,sys; print(oct(os.stat(sys.argv[1]).st_mode & 0o777))' "$note")" = 0o600 ] || fail "others can read agy's token"
wait_for "agy" 'grep -q "^g1 xw: .* new for you, gem" "$t/agy" 2>/dev/null'
sleep 1
[ "$(grep -c msg_id "$t/claude")" -eq 1 ] && [ "$(wc -l < "$HOME/.hxo/mailboxes/h1.jsonl")" -eq 1 ] && [ "$(wc -l < "$t/agy")" -eq 1 ] || fail "a session was told twice"
! grep -q SECRET-NEWS "$t/claude" "$t/agy" "$HOME/.hxo/mailboxes/h1.jsonl" || fail "the news itself was sent, not only that there is some"
hook agy PreInvocation | grep -q SECRET-NEWS || fail "the hook brings the news"
kill -TERM "$w"; wait "$w" || fail "SIGTERM ended wake-run with $?"
CLAUDE_CODE_SESSION_ID=c1 "$xw" unregister > /dev/null
[ -z "$(hook claude UserPromptSubmit)" ] || fail "an unregistered session was served"
# The tools, as the registered session (g1 is gem) and as nobody.
mcp() { echo '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"send","arguments":{"to":"hal","text":"by tool"}}}' | "$xw" mcp; }
ANTIGRAVITY_CONVERSATION_ID=g1 mcp | grep -q '"isError":false' || fail "a message by tool"
"$xw" --as hal msg inbox | grep -q 'gem.*by tool' || fail "the tool's message has another sender"
mcp | grep -q 'xw register NAME' || fail "a tool worked for nobody"
"$xw" hook-config agy | sed -n '/^{/,$p' | python3 -c 'import json,sys; assert len(json.load(sys.stdin)["xw"])==3' || fail "agy's setup is not JSON"
echo "ok: wake_test"
