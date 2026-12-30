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
# A dead process that nobody has collected yet (a container without init) is no longer alive.
alive() { local s; s=$(ps -o stat= -p "$1" 2>/dev/null) || return 1; case $s in Z* | "") return 1 ;; esac; }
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
n=$(hook PostToolUse); grep -q additionalContext <<< "$n" && grep -q '"systemMessage":"From Workstream:' <<< "$n" || fail "a message during work"
"$xw" --as lead msg send ann later > /dev/null
[ -z "$(hook PostToolUse)" ] || fail "two tools within 15 seconds both asked"
hook UserPromptSubmit | grep -q later || fail "the held message was lost"
"$xw" --as lead msg send ann batched > /dev/null; printf '{"hook_event_name":"PostToolBatch","session_id":"s5"}' | "$xw" hook-run claude | grep -q '"hookEventName":"PostToolBatch".*batched' || fail "a message after a batch of tools"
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

# Two machines, one schedule. Jobs come from xw; each machine says what it allows.
mkdir "$t/jobs" "$t/a" "$t/b"
job() { printf '#!/bin/sh\n%s\n' "$2" > "$t/jobs/$1"; chmod +x "$t/jobs/$1"; }
lead() { "$xw" --as lead "$@"; }
job tick "echo \$RUNNER >> $t/ticks; echo SECRET-OUTPUT"
job bad 'echo SECRET-OUTPUT; exit 7'
job told 'head -c 30000000 /dev/zero | tr "\0" x; echo; echo the reason; exit 3'
job fine 'echo SECRET-OUTPUT'
job hang "sleep 300 & echo \$! > $t/hang.pid; wait"
job stubborn "trap '' TERM; echo \$\$ > $t/stubborn.pid; while :; do sleep 0.2; done"
job leaves "sleep 300 & echo \$! > $t/left.pid"
job loud 'head -c 30000000 /dev/zero'
job slow "echo x >> $t/slows; echo \$\$ > $t/slow.pid; exec sleep 300"
job daily "touch $t/daily"
set_() { local n=$1; shift; lead schedule set "$n" "$@" > /dev/null; }
set_ tick --every 1s -- "$t/jobs/tick"
for n in bad loud leaves; do set_ $n --every 1h -- "$t/jobs/$n"; done
for n in hang stubborn; do set_ $n --every 1h --timeout 1s -- "$t/jobs/$n"; done
set_ told --every 1h --send-log -- "$t/jobs/told"; set_ fine --every 1h --send-log -- "$t/jobs/fine"
set_ none --every 1h -- "$t/jobs/no-such-program"
set_ slow --every 1h --on a --again -- "$t/jobs/slow"
set_ daily --at 00:00 --zone UTC -- "$t/jobs/daily"
set_ evil --every 1h -- /bin/sh -c "touch $t/evil"
lead alerts | grep -q 'no machine is up to run' || fail "no alert without a machine"
echo "{\"allow\": [\"$t/jobs/\"], \"max\": 9}" | tee "$t/a/setup" > "$t/b/setup"
pid_a= pid_b=
trap 'for p in $pid_a $pid_b; do kill -9 "$p" 2>/dev/null || true; done; rm -rf "$t"' EXIT
state() { lead schedule list | grep "^$1: "; }
RUNNER=a "$xw" --as a schedule-run --setup "$t/a/setup" --logs "$t/a" --beat 200ms >> "$t/runner.log" 2>&1 & pid_a=$!
wait_for "a machine no lead admitted" 'grep -q "a lead must say xw schedule admit a" "$t/runner.log"'
[ ! -e "$t/ticks" ] || fail "a machine no lead admitted ran a job"
lead schedule admit a > /dev/null; lead schedule admit b > /dev/null
wait_for "ticks" '[ "$(cat "$t/ticks" 2>/dev/null | wc -l)" -ge 3 ]'
wait_for "exit code 7" 'state bad | grep -q "FAILED (exit code 7) on a"'
wait_for "a program that is not there" 'state none | grep -q "FAILED (it did not start"'
wait_for "a hanging job" 'state hang | grep -q "FAILED (stopped after 1s)"'
wait_for "a job that ignores TERM" 'state stubborn | grep -q "FAILED (stopped after 1s)"'
wait_for "a job that leaves a child" 'state leaves | grep -q ": ok"'
wait_for "a loud job" 'state loud | grep -q ": ok"'
for f in hang stubborn left; do ! alive "$(cat "$t/$f.pid")" || fail "$f still runs"; done
[ "$(wc -c < "$t/a/loud.log")" -le 20000000 ] || fail "a log grew past its limit"
wait_for "a job that sends its log" 'state told | grep -q "FAILED (exit code 3)"'
lead schedule log told > "$t/told"; [ "$(tail -1 "$t/told")" = "the reason" ] && [ "$(wc -c < "$t/told")" -le 4097 ] || fail "the end of a failed job's output: $(wc -c < "$t/told") bytes"
wait_for "a job that passes" 'state fine | grep -q ": ok"'
[ ! -e "$t/daily" ] || fail "a new job did not wait for its time"
[ ! -e "$t/evil" ] || fail "a program ran that the machine does not allow"
lead alerts | grep -q 'job-waiting.*evil (a: /bin/sh is not allowed there)' || fail "no alert for a job nobody allows"
lead alerts | grep -q 'job-failed.*bad failed on a: exit code 7' || fail "no alert for a failed job"
code=0; "$xw" --as a schedule-run --setup "$t/a/setup" --logs "$t/a" > "$t/second" 2>&1 || code=$?
[ "$code" = 1 ] && grep -q 'another runner' "$t/second" || fail "a second runner started"

# With a broken setup nothing new starts, but what runs is not lost.
cp "$t/a/setup" "$t/good"; echo '{' > "$t/a/setup"; sleep 0.6; n=$(wc -l < "$t/ticks"); sleep 1.3
[ "$(wc -l < "$t/ticks")" = "$n" ] || fail "a broken setup still started jobs"
state slow | grep -q "running on a" || fail "a broken setup lost a job"
cp "$t/good" "$t/a/setup"; wait_for "ticks after the setup was mended" '[ "$(wc -l < "$t/ticks")" -gt '"$n"' ]'
lead schedule now daily > /dev/null; wait_for "a job asked for" '[ -e "$t/daily" ]'

# Asked to stop: the running job ends too, that is reported, and b takes over.
kill -TERM "$pid_a"; code=0; wait "$pid_a" || code=$?; pid_a=
[ "$code" = 0 ] || fail "SIGTERM ended the runner with $code"
state slow | grep -q "FAILED (stopped with its runner)" || fail "the end of a stopped job is not reported: $(state slow)"
RUNNER=b "$xw" --as b schedule-run --setup "$t/b/setup" --logs "$t/b" --beat 200ms --alone 2s >> "$t/runner.log" 2>&1 & pid_b=$!
wait_for "the other machine takes over" 'grep -q b "$t/ticks"'

# b gets no more answers: it stops its job by itself.
set_ slow --every 1h --again -- "$t/jobs/slow"; lead schedule now slow > /dev/null
wait_for "slow on b" 'state slow | grep -q "running on b"'
wait_for "its process" '[ "$(wc -l < "$t/slows")" -eq 2 ]'; sleep 0.3
slow=$(cat "$t/slow.pid"); alive "$slow" || fail "slow does not run"
lead schedule dismiss b > /dev/null
wait_for "a machine without an answer stops its job" '! alive "$slow"'
wait_for "the reason" 'state slow | grep -q "no word from xw for 2s"'
lead schedule admit b > /dev/null

# Killed: the runner that comes back finds out, and starts the job over once.
lead schedule now slow > /dev/null
wait_for "slow again" '[ "$(wc -l < "$t/slows")" -eq 3 ]'; sleep 0.3; slow=$(cat "$t/slow.pid")
kill -9 "$pid_b"; wait "$pid_b" 2>/dev/null || true; kill -9 "$slow" 2>/dev/null || true
RUNNER=b "$xw" --as b schedule-run --setup "$t/b/setup" --logs "$t/b" --beat 200ms >> "$t/runner.log" 2>&1 & pid_b=$!
wait_for "a lost job starts over" '[ "$(wc -l < "$t/slows")" -eq 4 ]'
sleep 0.6; [ "$(wc -l < "$t/slows" | tr -d ' ')" = 4 ] || fail "slow started $(wc -l < "$t/slows") times"

# Both at once: every run of tick was started by one machine only.
cp "$t/good" "$t/a/setup"
RUNNER=a "$xw" --as a schedule-run --setup "$t/a/setup" --logs "$t/a" --beat 200ms >> "$t/runner.log" 2>&1 & pid_a=$!
sleep 4
for p in $pid_a $pid_b; do kill -TERM "$p"; wait "$p" || fail "a runner's end"; done; pid_a= pid_b=
runs=$(sqlite3 "$XW_DB" "SELECT run FROM schedule WHERE name = 'tick'"); n=$(wc -l < "$t/ticks" | tr -d ' ')
[ "$n" -le "$runs" ] && [ "$n" -ge $((runs - 3)) ] || fail "$n ticks from $runs runs"
! grep -aq SECRET-OUTPUT "$XW_DB"* || fail "a job's output reached the database"
echo "ok: runner_test ($n ticks from $runs runs)"
