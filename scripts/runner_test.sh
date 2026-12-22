#!/bin/bash
# The real program beside an agent: hooks as Claude Code and Hxo call them, and
# the job runner with jobs that pass, fail, hang, leave a child behind, and
# start again after the runner was killed.
#
#   scripts/runner_test.sh [XW]     (default bin/xw; needs sqlite3)
set -euo pipefail
cd "$(dirname "$0")/.."
xw=$PWD/${1:-bin/xw}; t=$(mktemp -d); pid=
trap '[ -z "$pid" ] || kill -9 "$pid" 2>/dev/null || true; rm -rf "$t"' EXIT
export HOME=$t/home XW_DB=$t/xw.db XW_CONFIG=$t/config.json
unset XW_AS XW_SERVER XW_TOKEN || true
mkdir -p "$HOME"; echo '{"leads":["lead"]}' > "$XW_CONFIG"
fail() { echo "FAIL: $*"; tail -5 "$t/runner.log" 2>/dev/null || true; exit 1; }
wait_for() { for _ in $(seq 150); do eval "$2" && return; sleep 0.1; done; fail "$1"; }

"$xw" --as lead agent set ann > /dev/null
"$xw" --as lead task add ann --ok fix it > /dev/null
hook() { printf '{"hook_event_name":"%s","session_id":"s1","prompt":"SECRET-WORDS"%s}' "$1" "${2:-}" | "$xw" hook-run claude; }
[ -z "$(hook SessionStart)" ] || fail "a session without a name was told something"
[ "$("$xw" --as lead sessions)" = "no sessions" ] || fail "a session without a name was noted"
export XW_AS=ann
hook SessionStart | grep -q 'task #1 is yours: fix it' || fail "a start says nothing about the new task"
[ -z "$(hook UserPromptSubmit)" ] || fail "something was said twice"
hook Stop | grep -q '"decision":"block"' || fail "a stop with work waiting"
[ -z "$(hook Stop ',"stop_hook_active":true')" ] || fail "a second stop was prevented"
"$xw" --as lead msg send ann now > /dev/null
hook PostToolUse | grep -q additionalContext || fail "a message during work"
"$xw" --as lead msg send ann later > /dev/null
[ -z "$(hook PostToolUse)" ] || fail "two tools within 15 seconds both asked"
hook UserPromptSubmit | grep -q later || fail "the held message was lost"
! grep -aq SECRET-WORDS "$XW_DB"* || fail "a prompt reached the database"
code=0; "$xw" hook-run vim > /dev/null 2>&1 || code=$?; [ "$code" = 1 ] || fail "a broken hook ends with $code, and 2 would forbid the step"
code=0; "$xw" hook-run > /dev/null 2>&1 || code=$?; [ "$code" = 1 ] || fail "a hook without a harness ends with $code"
unset XW_AS
"$xw" --as lead msg send ann for hxo > /dev/null
HXO_EVENT=before_turn HXO_SESSION_ID=h1 HXO_SESSION_NAME=ann "$xw" hook-run hxo | grep -q 'for hxo' || fail "Hxo's hook"
[ -z "$(HXO_EVENT=before_turn HXO_SESSION_ID=h2 HXO_SESSION_NAME=stranger "$xw" hook-run hxo)" ] || fail "an unknown Hxo session was served"
! "$xw" --as lead sessions | grep -q h2 || fail "an unknown Hxo session was noted"
"$xw" hook-config claude | sed -n '/^{/,$p' | python3 -c 'import json,sys; assert len(json.load(sys.stdin)["hooks"])==5' || fail "claude's setup is not JSON"
"$xw" hook-config hxo | sed -n '/^{/,$p' | python3 -c 'import json,sys; assert len(json.load(sys.stdin)["hooks"])==2' || fail "hxo's setup is not JSON"

cat > "$t/jobs.json" <<J
{"jobs": [
  {"name": "tick", "run": ["sh", "-c", "echo tick >> $t/ticks; echo SECRET-OUTPUT"], "every": "1s"},
  {"name": "bad", "run": ["sh", "-c", "exit 7"], "every": "1h"},
  {"name": "none", "run": ["$t/no-such-program"], "every": "1h"},
  {"name": "hang", "run": ["sh", "-c", "sleep 300 & echo \$! > $t/hang.pid; wait"], "every": "1h", "timeout": "1s"},
  {"name": "stubborn", "run": ["sh", "-c", "trap '' TERM; echo \$\$ > $t/stubborn.pid; while :; do sleep 0.2; done"], "every": "1h", "timeout": "1s"},
  {"name": "leaves", "run": ["sh", "-c", "sleep 300 & echo \$! > $t/left.pid"], "every": "1h"},
  {"name": "loud", "run": ["sh", "-c", "head -c 30000000 /dev/zero"], "every": "1h"},
  {"name": "slow", "run": ["sh", "-c", "echo x >> $t/slows; sleep 300"], "every": "1h"},
  {"name": "daily", "run": ["sh", "-c", "touch $t/daily"], "at": ["00:00"]}
]}
J
run() { "$xw" --as mac schedule-run --file "$t/jobs.json" --beat 200ms >> "$t/runner.log" 2>&1 & pid=$!; }
state() { "$xw" --as lead schedule list | grep "^$1 "; }
run
wait_for "ticks" '[ "$(cat "$t/ticks" 2>/dev/null | wc -l)" -ge 3 ]'
wait_for "exit code 7" 'state bad | grep -q "FAILED (exit code 7)"'
wait_for "a program that is not there" 'state none | grep -q "FAILED (it did not start"'
wait_for "a hanging job" 'state hang | grep -q "FAILED (stopped after 1s)"'
wait_for "a job that ignores TERM" 'state stubborn | grep -q "FAILED (stopped after 1s)"'
wait_for "a job that leaves a child" 'state leaves | grep -q ": ok"'
wait_for "a loud job" 'state loud | grep -q ": ok"'
for f in hang stubborn left; do ! kill -0 "$(cat "$t/$f.pid")" 2>/dev/null || fail "$f still runs"; done
[ "$(stat -f %z "$HOME/.local/state/xw/jobs/loud.log" 2>/dev/null || stat -c %s "$HOME/.local/state/xw/jobs/loud.log")" -le 20000000 ] || fail "a log grew past its limit"
[ ! -e "$t/daily" ] || fail "a new job did not wait for its time"
"$xw" --as lead alerts | grep -q 'job-failed.*bad failed on mac: exit code 7' || fail "no alert for a failed job"
code=0; "$xw" --as mac schedule-run --file "$t/jobs.json" > "$t/second" 2>&1 || code=$?
[ "$code" = 1 ] && grep -q 'another runner' "$t/second" || fail "a second runner started"

# A broken file starts nothing new and says so; the runner goes on after.
cp "$t/jobs.json" "$t/good"; echo '{' > "$t/jobs.json"; sleep 0.6; n=$(wc -l < "$t/ticks"); sleep 1.3
[ "$(wc -l < "$t/ticks")" = "$n" ] || fail "a broken file still started jobs"
grep -q 'the schedule file' "$t/runner.log" || fail "a broken file is not in the log"
cp "$t/good" "$t/jobs.json"; wait_for "ticks after the file was mended" '[ "$(wc -l < "$t/ticks")" -gt '"$n"' ]'
"$xw" --as lead schedule now daily > /dev/null; wait_for "a job asked for" '[ -e "$t/daily" ]'

# Asked to stop: the running job ends too, and that is reported.
kill -TERM "$pid"; code=0; wait "$pid" || code=$?; pid=
[ "$code" = 0 ] || fail "SIGTERM ended the runner with $code"
state slow | grep -q "FAILED (stopped with its runner)" || fail "the end of a stopped job is not reported: $(state slow)"

# Killed: the next runner finds out, and nothing starts twice for one time.
sed 's/"sh", "-c", "exit 7"/"sleep", "2"/' "$t/good" > "$t/jobs.json"
"$xw" --as lead schedule now bad > /dev/null; run
wait_for "the job runs" 'state bad | grep -q "running for"'
kill -9 "$pid"; wait "$pid" 2>/dev/null || true; run
wait_for "a lost job" 'state bad | grep -q "FAILED (its runner ended before it did)"'
[ "$(wc -l < "$t/slows" | tr -d ' ')" = 1 ] || fail "slow started $(wc -l < "$t/slows") times"
kill -TERM "$pid"; wait "$pid"; pid=
! grep -aqE 'SECRET-OUTPUT|sleep 300' "$XW_DB"* || fail "a job's command or output reached the database"
echo "ok: runner_test ($(wc -l < "$t/ticks" | tr -d ' ') ticks)"
