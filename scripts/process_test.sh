#!/bin/bash
# The real program, as many short processes on one database:
#   1. 10 times, 12 start at once on a database that does not exist yet;
#   2. ROUNDS (default 600) add a task and are killed at a random moment; then
#      every saved task must have exactly one message. It also counts how often
#      a kill fell between saving and delivering: none would prove nothing.
#
#   scripts/process_test.sh [XW]     (default bin/xw; needs sqlite3)
set -euo pipefail
cd "$(dirname "$0")/.."
xw=$PWD/${1:-bin/xw}; ROUNDS=${ROUNDS:-600}
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
export XW_DB=$t/xw.db XW_CONFIG=$t/config.json
echo '{"leads":["lead"]}' > "$XW_CONFIG"
sum() { sqlite3 -cmd '.timeout 5000' "$XW_DB" "SELECT (SELECT count(*) FROM tasks), (SELECT count(*) FROM messages), (SELECT count(DISTINCT body) FROM messages)"; }

for r in $(seq 10); do
	rm -f "$XW_DB" "$XW_DB-wal" "$XW_DB-shm"; pids=()
	for i in $(seq 12); do "$xw" --as lead task add ann "start $i" > "$t/o$i" 2>&1 & pids+=($!); done
	bad=0; for p in "${pids[@]}"; do wait "$p" || bad=$((bad + 1)); done
	[ "$bad" = 0 ] || { echo "FAIL: $bad of 12 first starts failed:"; sort "$t"/o* | uniq -c | sort -rn | head -4; exit 1; }
	[ "$(sum)" = "12|12|12" ] || { echo "FAIL: after 12 first starts: $(sum)"; exit 1; }
done

between=0
for i in $(seq "$ROUNDS"); do
	"$xw" --as lead task add bob "kill $i" > /dev/null 2>&1 & p=$!
	sleep "0.00$((RANDOM % 9))$((RANDOM % 10))"
	kill -9 "$p" 2>/dev/null || true; wait "$p" 2>/dev/null || true
	IFS='|' read -r a b _ <<< "$(sum)"; [ "$a" = "$b" ] || between=$((between + 1))
done
"$xw" --as lead queue > /dev/null
IFS='|' read -r a b c <<< "$(sum)"
echo "$a tasks, $b messages, $c distinct; $between checks found a task whose message was still to come"
[ "$a" = "$b" ] && [ "$b" = "$c" ] || { echo "FAIL: a message is missing or doubled"; exit 1; }
[ "$between" -gt 0 ] || { echo "FAIL: no kill fell between saving and delivering; raise ROUNDS"; exit 1; }
echo "ok: process_test"
