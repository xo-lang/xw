#!/bin/bash
# What the program does with a server that lies, and with a name that has no
# token on this machine.
#
#   scripts/security_test.sh [XW]     (default bin/xw; needs python3)
set -euo pipefail
cd "$(dirname "$0")/.."
xw=$PWD/${1:-bin/xw}; t=$(mktemp -d); pid= bad=
trap 'for p in $pid $bad; do kill -9 "$p" 2>/dev/null || true; done; rm -rf "$t"' EXIT
umask 022
export HOME=$t/home XW_CONFIG=$t/config.json; unset XW_AS XW_SERVER XW_TOKEN || true
mkdir -p "$HOME/.config/xw/tokens"
fail() { echo "FAIL: $*"; tail -5 "$t"/*.log 2>/dev/null || true; exit 1; }

# A server that was taken over: a job whose log would land outside the runner's
# folder, one without a program, one that is not allowed here, and a good one.
cat > "$t/bad.py" <<'P'
import http.server, json, sys
said, asked = open(sys.argv[1], "w"), 0
def job(name, run, words): return {"run": run, "job": {"name": name, "run": words, "every": "1h", "at": [], "zone": "", "dir": "", "timeout": "1h", "on": "", "needs": [], "again": False, "send_log": False}}
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        global asked
        a = json.loads(self.rfile.read(int(self.headers["Content-Length"])))["args"]
        text = "noted\n"
        if a[1] == "beat":
            asked += 1
            text = json.dumps({"replaced": False, "start": [job("../evil", 1, ["true"]), job("none", 2, []), job("no", 3, ["false"]), job("fine", 4, ["true"])] if asked == 1 else []})
        else: said.write(" ".join(a) + "\n"); said.flush()
        b = json.dumps({"code": 0, "text": text}).encode()
        self.send_response(200); self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b)
    def log_message(self, *a): pass
s = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H); print(s.server_port, flush=True); s.serve_forever()
P
python3 "$t/bad.py" "$t/said" > "$t/port" & bad=$!
for _ in $(seq 100); do [ -s "$t/port" ] && break; sleep 0.05; done
echo '{"allow": ["true"]}' > "$t/setup"
XW_SERVER=http://127.0.0.1:$(cat "$t/port") XW_TOKEN=x "$xw" --as mac schedule-run --setup "$t/setup" --logs "$t/in/logs" --beat 100ms 2> "$t/runner.log" & pid=$!
for _ in $(seq 100); do [ "$(wc -l < "$t/said" | tr -d ' ')" = 4 ] && break; sleep 0.05; done
[ ! -e "$t/in/evil.log" ] || fail "a job's name led out of the runner's folder"
for w in "../evil --run=1 --code=-1" "none --run=2 --code=-1" "no --run=3 --code=-1" "fine --run=4 --code=0"; do grep -q "^schedule ended $w" "$t/said" || fail "no word of: $w"; done
[ "$(ls -ld "$t/in/logs" | cut -c5-10)" = ------ ] || fail "others may read what the jobs print"
kill -TERM "$pid"; wait "$pid" || true; pid=

# A name without a token here does not speak as someone else.
echo '{"owners":["own"]}' > "$XW_CONFIG"; export XW_DB=$t/xw.db
"$xw" --as own token add ann > "$HOME/.config/xw/token"
port=$((20000 + RANDOM % 20000))
"$xw" --as own serve --addr "127.0.0.1:$port" 2> "$t/server.log" & pid=$!
for _ in $(seq 200); do curl -fs "http://127.0.0.1:$port/healthz" > /dev/null 2>&1 && break; sleep 0.02; done
export XW_SERVER=http://127.0.0.1:$port
"$xw" queue > /dev/null && "$xw" --as ann queue > /dev/null || fail "this machine's agent"
if "$xw" --as bob queue > "$t/bob" 2>&1; then fail "bob spoke as ann"; fi
grep -q "ann's, not bob's" "$t/bob" || fail "why bob may not speak: $(cat "$t/bob")"
[ "$(ls -l "$XW_DB" | cut -c5-10)" = ------ ] || fail "others may read the database"
kill -TERM "$pid"; wait "$pid" || true; pid=
echo "ok: security_test"
