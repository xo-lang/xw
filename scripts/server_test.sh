#!/bin/bash
# A real server: 8 clients add tasks for each other while the server is killed
# and started again 5 times. Afterwards every task a client was told about is
# saved, and every task has exactly one message. Then a polite stop (SIGTERM).
#
#   scripts/server_test.sh [XW]     (default bin/xw; needs sqlite3 and curl)
set -euo pipefail
cd "$(dirname "$0")/.."
xw=$PWD/${1:-bin/xw}; t=$(mktemp -d); pid=
trap '[ -z "$pid" ] || kill -9 "$pid" 2>/dev/null || true; rm -rf "$t"' EXIT
port=$((20000 + RANDOM % 20000)); url=http://127.0.0.1:$port
export XW_DB=$t/xw.db XW_CONFIG=$t/config.json
echo '{"owners":["own"]}' > "$XW_CONFIG"
"$xw" --as own token add boss --role lead > "$t/token"

up() {
	"$xw" --as own serve --per-minute "${rate:-0}" --addr "127.0.0.1:$port" >> "$t/server.log" 2>&1 & pid=$!
	for _ in $(seq 200); do curl -fs "$url/healthz" > /dev/null 2>&1 && return; sleep 0.02; done
	echo "FAIL: the server did not start"; tail -3 "$t/server.log"; exit 1
}
up
remote() { XW_SERVER=$url XW_TOKEN=$(cat "$t/token") "$xw" "$@"; }
[ "$(remote queue)" = "no tasks" ] || { echo "FAIL: a first remote queue"; exit 1; }

clients=()
for c in $(seq 8); do
	( i=0; while [ ! -e "$t/enough" ]; do i=$((i + 1)); remote task add "a$c" "job $c.$i" 2>/dev/null || { echo failed; sleep 0.02; }; sleep 0.02; done ) > "$t/said$c" & clients+=($!)
done
for _ in $(seq 5); do sleep 0.5; kill -9 "$pid"; wait "$pid" 2>/dev/null || true; up; done
sleep 0.3; touch "$t/enough"
for p in "${clients[@]}"; do wait "$p"; done

for _ in $(seq 100); do
	IFS='|' read -r a b c <<< "$(sqlite3 "$XW_DB" "SELECT (SELECT count(*) FROM tasks), (SELECT count(*) FROM messages), (SELECT count(DISTINCT body) FROM messages)")"
	[ "$a" = "$b" ] && break; sleep 0.05
done
sed -nE 's/^#([0-9]+) assigned.*/\1/p' "$t"/said* | sort > "$t/said"
sqlite3 "$XW_DB" "SELECT id FROM tasks" | sort > "$t/saved"
lost=$(comm -23 "$t/said" "$t/saved" | wc -l | tr -d ' ')
failed=$(cat "$t"/said* | grep -c failed || true)
echo "$a tasks, $b messages, $c distinct, $lost confirmed but lost, over 5 kills that failed $failed calls"
[ "$failed" -gt 0 ] || { echo "FAIL: no kill met a running call"; exit 1; }
[ "$a" -gt 100 ] && [ "$a" = "$b" ] && [ "$b" = "$c" ] && [ "$lost" = 0 ] || { echo "FAIL"; exit 1; }

# Two agents on one machine, each with its own token: a hook speaks as its own.
mkdir -p "$t/home/.config/xw/tokens"
"$xw" --as own token add ann > "$t/home/.config/xw/tokens/ann"
remote msg send ann hello ann > /dev/null
hook() { HOME=$t/home XW_SERVER=$url XW_TOKEN=$(cat "$t/token") HXO_EVENT=before_turn HXO_SESSION_ID=$1 HXO_SESSION_NAME=$1 "$xw" hook-run hxo; }
# --as picks the token, as XW_AS does.
for as in "--as ann" --as=ann; do
	HOME=$t/home XW_SERVER=$url XW_TOKEN=$(cat "$t/token") "$xw" $as msg inbox | grep -q "hello ann" || { echo "FAIL: $as through the server"; exit 1; }
done
hook ann | grep -q 'xw, for ann.*' || { echo "FAIL: a hook through the server"; exit 1; }
[ -z "$(hook stranger)" ] || { echo "FAIL: a session without a token was served"; exit 1; }
# A job set through the server runs on a machine that asks it, as an agent.
echo '{"allow": ["true"]}' > "$t/setup.json"
remote schedule set far --every 1h -- true > /dev/null; remote schedule admit ann > /dev/null
HOME=$t/home XW_SERVER=$url "$xw" --as ann schedule-run --setup "$t/setup.json" --beat 100ms 2> "$t/runner.log" & r=$!
for _ in $(seq 60); do remote schedule list | grep -q 'far: ok on ann' && break; sleep 0.1; done
kill -TERM "$r"; wait "$r" || { echo "FAIL: the runner"; cat "$t/runner.log"; exit 1; }
remote schedule list | grep -q 'far: ok on ann' || { echo "FAIL: a job through the server"; cat "$t/runner.log"; exit 1; }

kill -TERM "$pid"; code=0; wait "$pid" || code=$?; pid=
[ "$code" = 0 ] || { echo "FAIL: SIGTERM ended the server with $code"; tail -3 "$t/server.log"; exit 1; }
# One agent that asks without end is told to wait; the others are not. Behind a
# proxy, strangers at one address do not lock out those at another.
rate=20; up; many=0
ask() { curl -s -o /dev/null -w '%{http_code}\n' -H "Authorization: Bearer $1" -H "X-Forwarded-For: $2" -d '{"args":["queue"]}' "$url/v1/run"; }
for _ in $(seq 14); do ask "$(cat "$t/token")" 192.0.2.1; done | sort | uniq -c | tr -s ' \n' ' ' > "$t/rate"
[ "$(cat "$t/rate")" = " 10 200 4 429 " ] || { echo "FAIL: calls over the limit:$(cat "$t/rate")"; exit 1; }
[ "$(ask "$(cat "$t/home/.config/xw/tokens/ann")" 192.0.2.1)" = 200 ] || { echo "FAIL: another agent waits too"; exit 1; }
for _ in $(seq 40); do ask wrong 192.0.2.7; done | sort | uniq -c | tr -s ' \n' ' ' > "$t/rate"
grep -qE '^ 3[0-2] 401 ([89]|10) 429 $' "$t/rate" || { echo "FAIL: strangers:$(cat "$t/rate")"; exit 1; }
[ "$(ask wrong 192.0.2.8)$(ask "$(cat "$t/home/.config/xw/tokens/ann")" 192.0.2.7)" = 401200 ] || { echo "FAIL: strangers lock others out"; exit 1; }
kill -TERM "$pid"; wait "$pid" || true; pid=
! grep -q "$(cat "$t/token")" "$t/server.log" || { echo "FAIL: the token is in the log"; exit 1; }
echo "ok: server_test"
