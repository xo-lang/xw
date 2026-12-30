#!/bin/bash
# Projects whose sessions are tabs of Crosswalk, with a real server, a pretend
# Crosswalk and a pretend Claude Code: what is opened, what makes a project
# blocked, that messages and answers reach the session, what the owner is notified of,
# and what closing takes away.
#
#   scripts/crosswalk_test.sh [XW]     (default bin/xw; needs python3 and git)
set -euo pipefail
cd "$(dirname "$0")/.."
xw=$PWD/${1:-bin/xw}
[ -x /usr/bin/sandbox-exec ] || { echo "ok: crosswalk_test (skipped: project-run needs macOS)"; exit 0; }
t=$(cd "$(mktemp -d)" && pwd -P); P=(); socks=$(mktemp -d /tmp/xwcw.XXXXXX)
# The sessions are in process groups of their own, and outlive the pretend Crosswalk.
trap 'for g in $(cat "$t/cw/groups" 2>/dev/null); do kill -9 -- "-$g" 2>/dev/null || true; done; kill "${P[@]}" 2>/dev/null || true; sleep 0.3; kill -9 "${P[@]}" 2>/dev/null || true; rm -rf "${t:?}" "${socks:?}"' EXIT
port=$((20000 + RANDOM % 20000)); url=http://127.0.0.1:$port
export HOME="$t/it's home" XW_CONFIG=$t/config.json; unset XW_AS XW_TOKEN XW_SERVER XW_DB CLAUDE_CONFIG_DIR || true
mkdir -p "$HOME/.config/xw/tokens" "$HOME/work/app" "$t/bin"; app=$HOME/work/app
echo '{"owners":["own"]}' > "$XW_CONFIG"
fail() { echo "FAIL: $*"; tail -5 "$t/run.log" "$t/wake.log" 2>/dev/null || true; tail -5 "$t"/*.heard "$t"/cw/*.screen 2>/dev/null || true; phone project list --all || true; phone project show boss 2> /dev/null | cut -c1-200 || true; cat "$t/cw/log" 2>/dev/null | tail -15; exit 1; }
wait_for() { for _ in $(seq 400); do eval "$2" && return; sleep 0.05; done; fail "$1"; }
own() { XW_DB=$t/xw.db "$xw" --as own "$@"; }
own token add mac > "$HOME/.config/xw/tokens/mac"; own token add phone --role assistant > "$HOME/.config/xw/tokens/phone"
XW_DB=$t/xw.db "$xw" --as own serve --per-minute 0 --addr "127.0.0.1:$port" 2> "$t/server.log" & P+=($!)
export XW_SERVER=$url
phone() { "$xw" --as phone "$@"; }
is() { phone project list --all | grep -q "$1"; }
(cd "$app"; git init -q; git -c user.name=t -c user.email=t@x.test commit -q --allow-empty -m first)

# Crosswalk: groups and sessions as its API has them. A session's screen is what it
# printed last, and a prompt.
mkdir "$t/cw"; cat > "$t/cw/serve.py" <<'P'
import http.server, json, os, signal, subprocess, sys, threading, uuid
d = sys.argv[1]; G = {}; S = {}; L = threading.Lock()
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def go(self):
        body = self.rfile.read(int(self.headers.get('Content-Length') or 0)); p = self.path.split('/')[3:]; code, out = 200, None
        if self.headers.get('X-Crosswalk-Token') != 'key': return self.say(401, {'error': 'no'})
        b = json.loads(body) if body else {}; m = self.command
        with L:
            open(d + '/log', 'a').write(f'{m} {self.path} {body.decode()[:300]}\n')
            live = lambda s: {k: v for k, v in s.items() if k != 'p'} | {'status': 'dead' if s['p'].poll() is not None else open(d + '/status').read().strip()}
            if p == ['agent-control']: out = {'enabled': not os.path.exists(d + '/off')}
            elif p == ['groups']:
                if m == 'POST': b['id'] = str(uuid.uuid4()); G[b['id']] = b; out = b
                else: out = list(G.values())
            elif p[0] == 'groups': G.pop(p[1]); code = 204
            elif p == ['sessions']:
                if m == 'POST':
                    b['id'] = str(uuid.uuid4()); b['p'] = subprocess.Popen(['/bin/sh', '-c', b['command']], cwd=b['work_dir'], stdin=subprocess.PIPE, stdout=open(f"{d}/{b['title']}.screen", 'ab'), stderr=subprocess.STDOUT, start_new_session=True); S[b['id']] = b; open(d + '/groups', 'a').write(f"{b['p'].pid}\n"); out = live(b)
                else: out = [live(s) for s in S.values()]
            elif p[1] not in S: code, out = 404, {'error': 'not found'}
            elif m == 'DELETE':
                s = S.pop(p[1]); code = 204
                if s['p'].poll() is None: os.killpg(s['p'].pid, signal.SIGKILL); s['p'].wait()
            elif p[2] == 'input': open(f"{d}/{S[p[1]]['title']}.typed", 'a').write(b['text'] + ('\n' if b['enter'] else '')); code = 204; S[p[1]]['p'].stdin.write((b['text'] + '\n').encode()); S[p[1]]['p'].stdin.flush()
            elif p[2] == 'interrupt': open(d + '/interrupted', 'a').write(S[p[1]]['title'] + '\n'); code = 204
            else: out = {'text': open(f"{d}/{S[p[1]]['title']}.screen").read()[-2000:]}
        self.say(code, out)
    def say(self, code, out):
        o = b'' if out is None else json.dumps(out).encode(); self.send_response(code); self.send_header('Content-Length', str(len(o))); self.end_headers(); self.wfile.write(o)
    do_GET = do_POST = do_DELETE = go
s = http.server.ThreadingHTTPServer(('127.0.0.1', int(sys.argv[2])), H)
json.dump({'url': f'http://127.0.0.1:{sys.argv[2]}', 'token': 'key'}, open(d + '/endpoint.json', 'w'))
s.serve_forever()
P
echo idle > "$t/cw/status"

# Claude Code: signed in or not, and a session that does what its project is called.
cat > "$t/bin/claude" <<P
#!/bin/bash
t='$t'; socks='$socks'
P
cat >> "$t/bin/claude" <<'P'
if [ "$1 $2" = "auth status" ]; then cat "$t/login"; grep -q true "$t/login"; exit; fi
printf '%s\n' "$@" > "$t/args"; for a in "$@"; do told=$a; done
all=("$@"); name=$(sed -n '/^--remote-control$/{n;s/-1$//p;}' "$t/args"); me=$(sed -n 's/^  \(.*\/xw\)$/\1/p' "$(sed -n '/^--append-system-prompt-file$/{n;p;}' "$t/args")"); model=$(sed -n '/^--model$/{n;p;}' "$t/args"); quiet=
# With another model it is told so, or nothing: the last word is then the value of an option.
echo "$model" >> "$t/$name.models"; case ${all[$#-2]} in --*) quiet=1 ;; esac; [ "$told" != "Wait for your tasks." ] || quiet=1; pwd > "$t/$name.pwd"
while [ $# -gt 0 ]; do case $1 in --session-id) mkdir -p "$HOME/.claude/projects/x"; echo > "$HOME/.claude/projects/x/$2.jsonl" ;; --resume) echo "$2" > "$t/$name.resumed" ;; esac; shift; done
[ "$name" != trust ] || { echo 'Trust this folder?'; echo '❯ No, exit'; echo 'enter to confirm · esc to cancel'; read -r _; }
ears() { python3 "$t/ears.py" "$t" "$socks" "$name" "$me" "${all[@]}"; }; ONLY=start ears
[ -z "$quiet" ] || { ears; exit; }
"$me" report "$name" underway "reading"; echo '❯'
case $name in
  swap) case $told in "I changed"*) "$me" report swap done "went on with $model" ;; *) sleep 600 ;; esac ;;
  mail) "$me" report mail done "it is sorted" --more "# 2 letters" ;;
  good) echo made > made; "$me" report good done "it is made" ;;
  asks) n=$("$me" ask --options 'one | two' "which one?" | sed 's/[^0-9]*\([0-9]*\).*/\1/'); "$me" report asks blocked --ask "$n" "which one?" ;;
esac
echo '❯'
ears
P
# Idle: it runs its hooks and takes messages on a socket, as Claude Code does.
cat > "$t/ears.py" <<'P'
import json, os, re, socket, subprocess, sys
t, socks, name, me = sys.argv[1:5]; a = sys.argv[5:]; get = lambda f: a[a.index(f) + 1]
id = get('--resume') if '--resume' in a else get('--session-id'); conf = json.load(open(get('--settings'))); assert conf['crossSessionInbound'] == 'accept'
def hook(event):
    out = ''
    for h in conf['hooks'][event]:
        for c in h['hooks']: out += subprocess.run(c['command'], shell=True, input=json.dumps({'hook_event_name': event, 'session_id': id}), capture_output=True, text=True).stdout
    return out
if os.environ.get('ONLY') == 'start': hook('SessionStart'); sys.exit()
def act(news):
    open(f'{t}/{name}.heard', 'a').write(news + '\n'); said = re.sub(r'\s+', ' ', news.split('):\n', 1)[-1])[:120]
    for w in re.findall(r'xw project tell (\S+) "\.\.\."', news):
        # Its work is handed over: it briefs the other one, and is told of the end.
        subprocess.run([me, 'project', 'tell', w, 'your task: paint'], check=True, stdout=subprocess.DEVNULL); return
    for m in re.findall(r'xw msg reply (\d+)', news): subprocess.run([me, 'msg', 'reply', m, 'got it'], check=True, stdout=subprocess.DEVNULL)
    subprocess.run([me, 'report', name, 'underway', 'heard it']); subprocess.run([me, 'report', name, 'done', 'heard: ' + said])
def stop():
    # As long as a hook has news, the session goes on, and stops again after it.
    for _ in range(5):
        out = hook('Stop')
        if not out: return
        act(json.loads(out)['reason'])
if name == 'busy':
    # In a long step: nothing reaches it until it is stopped and something is typed.
    line = sys.stdin.readline(); assert 'busy-1' in open(t + '/cw/interrupted').read() and line.startswith('I stopped') and '/tabs/busy/xw inbox' in line and 'skip' not in line, line
    act(hook('UserPromptSubmit'))
path = f'{socks}/{os.getpid()}'; s = socket.socket(socket.AF_UNIX); s.bind(path); s.listen(5); d = os.path.expanduser('~/.claude/sessions'); os.makedirs(d, exist_ok=True)
json.dump({'sessionId': id, 'peerProtocol': 1, 'messagingSocketPath': path}, open(f'{d}/{os.getpid()}.json', 'w'))
stop()
while True:
    c, _ = s.accept(); b''.join(iter(lambda: c.recv(4096), b'')); news = hook('UserPromptSubmit')
    if news: act(news)
    stop()
P
# agy: it chooses the conversation's id itself, says it only to its hooks, gives its address
# only to the commands it runs, and takes messages there.
cat > "$t/bin/agy" <<P
#!/usr/bin/env python3
t = '$t'
P
cat >> "$t/bin/agy" <<'P'
import glob, http.server, json, os, re, subprocess, sys, threading, time, urllib.request, uuid
a = sys.argv[1:]; get = lambda f: a[a.index(f) + 1]; home = os.path.expanduser('~/.gemini/antigravity-cli'); KEY = 'secret-agy'
if a[:2] == ['login', '--status']: sys.exit(os.path.exists(t + '/agy.out'))
if a == ['models']: print('Fetching...\ngemini-4-neon-high\tGemini Neon (High)'); sys.exit()
if a[0] == 'agentapi':
    assert a[1] == 'new-conversation' and a[3] == '--model=gemini-4-neon-high', a
    b = json.dumps({'told': a[4], 'project': os.environ['ANTIGRAVITY_PROJECT_ID']}).encode()
    id = urllib.request.urlopen(urllib.request.Request(f"http://{os.environ['ANTIGRAVITY_LS_ADDRESS']}/new", b, {'x-codeium-csrf-token': os.environ['ANTIGRAVITY_CSRF_TOKEN']})).read().decode()
    print(json.dumps({'response': {'newConversation': {'prompt': a[4], 'conversationId': id}}})); sys.exit()
C = {}
class Conv:
    def __init__(c, id, told, hooks):
        c.id = id; c.name = hooks.split('/')[-2]; rules = open(hooks + '/.agents/rules/xw.md').read(); c.me = re.search(r'^  (.*/xw)$', rules, re.M)[1]; assert 'BypassSandbox' in rules and 'BypassSandbox' not in told and rules.startswith('---\ntrigger: always_on\n---\n'); c.hooks = json.load(open(hooks + '/.agents/hooks.json'))['xw']; C[id] = c
        c.log = f'{home}/brain/{id}/.system_generated/logs'; os.makedirs(c.log, exist_ok=True); os.makedirs(home + '/conversations', exist_ok=True); open(f'{home}/conversations/{id}.db', 'w')
    def hook(c, event, **more):
        for h in c.hooks[event]: out = subprocess.run(h['command'], shell=True, input=json.dumps({'hookEventName': event, 'conversationId': c.id, 'rootConversationId': c.id} | more), capture_output=True, text=True).stdout
        # A subagent's step: nobody may take it for the session's.
        subprocess.run(c.hooks[event][0]['command'], shell=True, input=json.dumps({'hookEventName': event, 'conversationId': 'sub-1', 'rootConversationId': c.id}), capture_output=True, text=True)
        return json.loads(out)
    def wrote(c, **k): open(c.log + '/transcript.jsonl', 'a').write(json.dumps({'created_at': '2026-01-02T03:04:05Z'} | k) + '\n')
    def run(c, *w): return subprocess.run([c.me, *w], check=True, capture_output=True, text=True, env=os.environ | {'ANTIGRAVITY_CONVERSATION_ID': c.id, 'ANTIGRAVITY_LS_ADDRESS': f'localhost:{s.server_port}', 'ANTIGRAVITY_CSRF_TOKEN': KEY}).stdout
    def turn(c, n=0):
        news = ''.join(i['systemMessage']['systemMessage'] for i in c.hook('PreInvocation', invocationNum=n).get('injectSteps', []))
        if news:
            open(f'{t}/{c.name}.heard', 'a').write(news + '\n')
            for m in re.findall(r'xw msg reply (\d+)', news): c.run('msg', 'reply', m, 'got it')
            c.run('report', c.name, 'underway', 'heard it'); c.run('report', c.name, 'done', 'heard: ' + re.sub(r'\s+', ' ', news.split('):\n', 1)[-1])[:120])
        out = c.hook('Stop', executionNum=n, terminationReason='NO_TOOL_CALL')
        if out.get('decision') == 'continue' and n < 5: open(f'{t}/{c.name}.heard', 'a').write(out['reason'] + '\n'); c.turn(n + 1)
    def work(c, new):
        if new: c.hook('SessionStart')
        if c.name == 'boss-2': c.run('inbox'); return
        c.hook('PreInvocation'); c.run('report', c.name, 'underway', 'reading')
        if c.name.startswith('slow'): return
        c.wrote(type='USER_INPUT', content='<USER_REQUEST>\nmake it\n</USER_REQUEST>')
        c.wrote(type='PLANNER_RESPONSE', model='gemini-4-neon-high', input_tokens=100, cache_read_tokens=900, output_tokens=50, content='I will make it', tool_calls=[{'name': 'run_command', 'args': {'CommandLine': '"API_TOKEN=abc123 make it"'}}])
        c.wrote(type='GENERIC', content='SECRET OUTPUT', exit_code=2)
        c.run('report', c.name, 'done', 'gemini made it'); c.hook('Stop', executionNum=0)
def folders(project): return [f['folderUri'][7:].replace('%20', ' ') for f in json.load(open(os.path.expanduser(f'~/.gemini/config/projects/{project}.json')))['projectResources']['resources']]
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_POST(self):
        b = json.loads(self.rfile.read(int(self.headers['Content-Length']))); m = self.path.split('/')[-1]; ok = self.headers.get('x-codeium-csrf-token') == KEY; out = b''; go = None
        if ok and m == 'new': out = str(uuid.uuid4()).encode(); go = lambda: Conv(out.decode(), b['told'], folders(b['project'])[1]).work(True)
        elif ok and m == 'UpdateConversationAnnotations': assert b['mergeAnnotations']; open(t + '/agy.archived', 'a').write(f"{b['cascadeId']} {b['annotations']['archived']}\n")
        elif ok and m == 'GetCascadeModelConfigData': out = json.dumps({'clientModelConfigs': [{'label': 'x', 'modelId': i, 'modelOrAlias': {'model': v}} for i, v in (('gemini-4-neon-high', 'M1'), ('carbon-1', 'M2'))]}).encode()
        elif ok and m == 'CancelCascadeInvocation': open(t + '/agy.cancelled', 'a').write(b['cascadeId'] + '\n')
        elif ok and m == 'SendUserCascadeMessage':
            text = b['items'][0]['text']; c = C.get(b['cascadeId']); open(t + '/agy.models', 'a').write(f"{b['cascadeId']} {b.get('cascadeConfig', {'plannerConfig': {'requestedModel': {'model': '-'}}})['plannerConfig']['requestedModel']['model']} {text[:20]}\n")
            if not text.startswith(('xw: ', 'I changed', 'I stopped')):
                # One that is on the disk is opened by it.
                n = next(f.split('/')[-2] for f in glob.glob(os.path.expanduser('~/.local/state/xw/tabs/*/session')) if open(f).read() == b['cascadeId'])
                open(f'{t}/{n}.resumed', 'w').write(b['cascadeId'])
                go = lambda: Conv(b['cascadeId'], text, folders('xw-' + n)[1]).work(False)
            elif c: go = c.turn
            else: ok = False
        elif m != 'Heartbeat': ok = False
        self.send_response(200 if ok else 403); self.send_header('Content-Length', str(len(out))); self.end_headers(); self.wfile.write(out); self.wfile.flush()
        if ok and go: threading.Thread(target=go, daemon=True).start()
s = http.server.ThreadingHTTPServer(('127.0.0.1', 0), H)
if a[0] == 'window':
    # Its owner's: an agent in it has said where it listens.
    d = os.path.expanduser('~/.local/state/xw/sessions'); os.makedirs(d, exist_ok=True); json.dump({'agent': 'someone', 'address': f'localhost:{s.server_port}', 'token': KEY}, open(d + '/w1.json', 'w')); s.serve_forever()
json.dump(a, open(t + '/agy.args', 'w')); conf = json.load(open(get('--settings'))); told = get('--prompt-interactive')
# With this flag the real one forgets what it was told.
assert '--remote-control' not in a and '--no-server' in a and '--sandbox' in a and conf['agentMode'] == 'auto' and os.getcwd() == conf['trustedWorkspaces'][0]
old = '--conversation' in a; id = get('--conversation') if old else str(uuid.uuid4()); assert old != ('--project' in a); assert old or get('--project') == 'xw-' + get('--add-dir').split('/')[-2] and folders(get('--project')) == [os.getcwd(), get('--add-dir')]
c = Conv(id, told, get('--add-dir')); assert conf['permissions']['allow'][0] == f'command({c.me})'
if old: open(f'{t}/{c.name}.resumed', 'w').write(id)
c.work(not old); print('> ', flush=True); s.serve_forever()
P
chmod +x "$t/bin/claude" "$t/bin/agy"; echo '{"loggedIn": true, "authMethod": "claude.ai"}' > "$t/login"
printf '#!/bin/sh\ncat >> "%s/told"; echo >> "%s/told"\n' "$t" "$t" > "$t/tell"; chmod +x "$t/tell"; : > "$t/told"
printf '#!/bin/sh\ncat > "%s/shown.new" && mv "%s/shown.new" "%s/shown"; cat "%s/answers" 2> /dev/null || true\n' "$t" "$t" "$t" "$t" > "$t/show"; chmod +x "$t/show"
printf '#!/bin/sh\ncat > "%s/asked"; echo x >> "%s/count"\n' "$t" "$t" > "$t/ask"; chmod +x "$t/ask"
cat > "$HOME/.config/xw/projects.json" <<J
{"folders": ["$app"], "new_in": ["$HOME/work"], "xw": "$xw", "approve": ["$t/ask"], "notify": ["$t/tell"], "show": ["$t/show"], "max": 1, "crosswalk": "$t/cw/endpoint.json",
 "models": {"claude": {"run": ["$t/bin/claude", "--model", "opus"], "terminal": "crosswalk"},
  "gemini": {"run": ["$t/bin/agy"], "harness": "agy", "terminal": "crosswalk"}, "sonnet": {"run": ["$t/bin/claude", "--model", "sonnet"], "terminal": "crosswalk"}, "carbon": {"run": ["$t/bin/agy", "--model", "carbon-1"], "harness": "agy", "terminal": "crosswalk"}, "odd": {"run": ["$t/bin/agy"], "harness": "agy"}}}
J
wait_for "the server" 'curl -fs "$url/healthz" > /dev/null 2>&1'
"$xw" --as mac project-run --beat 100ms 2> "$t/run.log" & run=$!; P+=($run)
"$xw" --as mac wake-run --beat 200ms 2> "$t/wake.log" & P+=($!)
new() { phone project add "$1" --model "${MODEL:-claude}" --machine mac --folder "$app" "${@:2}" "goal of $1" > /dev/null; phone project start "$1" > /dev/null; }
cw() { curl -fs -H 'X-Crosswalk-Token: key' "http://127.0.0.1:$((port + 1))/api/v1/$1"; }
has() { cw "$1" | grep -q "\"$2\""; }

# A project needs neither the machine's name nor a whole path.
wait_for "what the machine has" 'phone project add place --model claude --folder Work/app "no" > "$t/out" 2> /dev/null'; grep -qF "in $app on mac, with claude" "$t/out" || fail "the place of a project"; phone project cancel place no > /dev/null
# Nothing to open it in, and nobody signed in: the owner hears what to do.
new early; wait_for "no Crosswalk" "is 'early: blocked .*Crosswalk is not running'"
python3 "$t/cw/serve.py" "$t/cw" $((port + 1)) & P+=($!); wait_for "the pretend Crosswalk" '[ -s "$t/cw/endpoint.json" ] && cw groups > /dev/null'
phone project cancel early no > /dev/null
echo '{"loggedIn": true, "authMethod": "oauth_token"}' > "$t/login"; new good; wait_for "signed out" "is 'good: blocked .*signed out.*claude auth login'"
! has groups good || fail "a group without a login"
# The approval still holds.
: > "$t/cw/off"; echo '{"loggedIn": true, "authMethod": "claude.ai"}' > "$t/login"; phone project start good > /dev/null; wait_for "agent control off" "is 'good: blocked .*turn on its MCP server'"; rm "$t/cw/off"
n=$(wc -l < "$t/count"); phone project start good > /dev/null
wait_for "a good session" "is 'good: done .*it is made'"; [ "$(wc -l < "$t/count")" -eq "$n" ] || fail "asked twice"
python3 -I -c 'import json,sys; q=json.load(open(sys.argv[1])); assert q["boxed"] is False and "NOT in the box" in q["program"] and "--remote-control good-1" in q["program"] and "goal of good" in q["text"], q' "$t/asked" || fail "what the owner was told"
[ "$(cat "$t/good.pwd")" = "$app" ] || fail "its folder"; grep -qx -- --remote-control "$t/args" && grep -qx good-1 "$t/args" || fail "its name"
has groups good && has sessions good-1 || fail "no group or tab"
! grep -q 'xw_' "$t/cw/log" "$t/run.log" || fail "a token was given to Crosswalk"

phone project show good | grep -q ', in a tab' || fail "how it runs"

# The assistant looks at a session: what it did, its errors and its screen, and no keys.
f=$HOME/.claude/projects/x/$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["session"])' "$HOME/.local/state/xw/tabs/good/tab.json").jsonl
python3 -I -c 'import json,sys,datetime
n=datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"); b=lambda t,c: print(json.dumps({"type":t,"timestamp":n,"message":{"role":t,"content":c}}))
b("assistant",[{"type":"text","text":"I will make it"},{"type":"tool_use","name":"Bash","input":{"command":"API_TOKEN=abc123 make it"}}]); print(json.dumps({"type":"assistant","message":{"id":"m1","model":"claude-opus-5-6","content":[],"usage":{"input_tokens":3,"output_tokens":1200,"cache_read_input_tokens":2000000}}})); b("user",[{"type":"tool_result","content":"SECRET OUTPUT"},{"type":"tool_result","is_error":True,"content":"no rule to make it"}])' >> "$f"
phone project look good > "$t/look" || fail "a look"; for w in 'good: done' 'idle: it waits' 'said: I will make it' 'used Bash: API_TOKEN=\[hidden\] make it' 'got an error: no rule' 'On its screen now' '❯' 'Opus 5.6: 1 reply, 1k tokens written, 3 new read, 2.0M from cache'; do grep -q -- "$w" "$t/look" || fail "a look lacks: $w"; done
! grep -q 'abc123\|SECRET OUTPUT' "$t/look" || fail "a look shows too much"
{ "$xw" --as mac project look good 2>&1 || true; } | grep -q 'only a lead' || fail "anyone may look"; ! grep -aq 'I will make it' "$t"/xw.db* || fail "a look is kept"

# One that repeats: a yes for the first run holds for the next, which is another conversation.
tab() { python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["session"])' "$HOME/.local/state/xw/tabs/$1/tab.json"; }
new mail --at 09:00,21:00; wait_for "a first run" "is 'mail: done, repeats each day at 09:00 and 21:00 (.*it is sorted'"
grep -q 'IT REPEATS, each day at 09:00 and 21:00' "$t/asked" && grep -q 'NOTES.md' "$t/asked" || fail "its owner does not hear that it repeats"; was=$(tab mail); n=$(wc -l < "$t/count"); sleep 3.5
phone project start mail | grep -q 'a run in a moment' || fail "a run now"; wait_for "another conversation" '[ "$(tab mail)" != "$was" ] && [ -n "$(tab mail)" ]'; wait_for "a second run" "is 'mail: done, .*it is sorted'"
[ "$(wc -l < "$t/count")" -eq "$n" ] || fail "asked about a run like the first"; phone project show mail | grep -c 'a run began' | grep -qx 2 || fail "its runs"
phone project set mail --goal "goal of mail and more" > /dev/null; sleep 3.5; phone project start mail > /dev/null; wait_for "a question about another goal" '[ "$(wc -l < "$t/count")" -gt "$n" ]'
wait_for "the changed one" "is 'mail: done, '"; phone project set mail --at - > /dev/null; phone project close mail > /dev/null

# It takes no place while its tab is open, and the tab is offered to be closed.
wait_for "loose files" "phone brief | grep -q 'good on mac: 1 file is not committed'"
# A message waits for the end of a step, unless its owner stops that.
new busy; wait_for "one in a long step" "is 'busy: underway .*reading'"; phone msg send busy "when you can" | grep -q 'after the step it is in' || fail "nobody says that it waits"; sleep 1; is 'busy: underway' || fail "it was stopped"; ! grep -q busy-1 "$t/cw/interrupted" 2> /dev/null || fail "a plain message stopped it"
{ "$xw" --as mac msg send busy no --now 2>&1 || true; } | grep -q 'only the owner' || fail "anyone may stop it"
phone msg send --now busy "skip it" | grep -q 'is stopped' || fail "a message that stops"; wait_for "stopped for a message" "is 'busy: done .*heard: .*when you can'"; grep -q 'who stopped what you were doing.*skip it' "$t/busy.heard" && [ "$(grep -c busy-1 "$t/cw/interrupted")" = 1 ] || fail "how it was stopped"
# One that waits for its owner's tasks: the prompt is that, and its silence is no trouble.
g=$HOME/.local/state/xw/tabs/good; [ "$(head -1 "$g/told")" = 'goal of good' ] && ! grep -q 'Say how the project stands' "$g/told" && grep -q 'Say how the project stands' "$g/rules" || fail "the first message is not just the goal"
phone project add idler --model claude --machine mac --folder "$app" --waits > /dev/null; phone project start idler > /dev/null; wait_for "one that waits" "is 'idler: underway .*waits for your tasks'"; wait_for "its tab" "has sessions idler-1"
wait_for "what it is told" "grep -qx 'Wait for your tasks.' '$t/args'"; sleep 2; is 'idler: underway .*waits for your tasks' || fail "one that waits was taken for stuck"
phone msg send idler "a task" > /dev/null; wait_for "its first task" "is 'idler: done .*heard'"
! phone project add idler2 --waits "a goal" 2> /dev/null && ! phone project add idler3 2> /dev/null || fail "waits with a goal, or none at all"
# Handed over: the new one is briefed, works, and its lead reports for the project.
new boss; wait_for "one that is handed over" "is 'boss: underway .*reading'"; phone project handover boss --model gemini it is slow > "$t/out"; wait_for "it was briefed and did it" "is 'boss-2 (for boss): done .*your task: paint'"; grep -q 'led it so far' "$t/asked" && grep -q 'boss-1 are tasks' "$t/asked" && grep -q 'It is no task yet' "$t/asked" || fail "what the owner was told of the new one"
wait_for "its lead reports" "is 'boss: done .*boss-2 is done, which this waited for'"; [ -e "$HOME/.gemini/config/projects/xw-boss-2.json" ] || fail "no entry of ours in agy"
phone project close boss > /dev/null; wait_for "both are closed" "phone project show boss | grep -q 'tabs on mac: closed' && phone project show boss-2 | grep -q 'tabs on mac: closed'"; [ -z "$(ls "$HOME/.gemini/config/projects")" ] || fail "an entry is left in agy"
# Another model: in the same conversation, and of another program after a new approval.
new swap; wait_for "one that gets another model" "is 'swap: underway .*reading'"; i=$(sed -n '/^--session-id$/{n;p;}' "$t/args"); n=$(wc -l < "$t/count")
{ phone project set swap --model none 2>&1 || true; } | grep -q "still has claude: this machine knows no model 'none'" || fail "a model that nobody has"
phone project set swap --model sonnet | grep -q 'sonnet now, in the same conversation, and goes on' || fail "another Claude"; wait_for "it went on" "is 'swap: done .*went on with sonnet'"; [ "$(cat "$t/swap.resumed")" = "$i" ] && [ "$(wc -l < "$t/count")" -eq "$n" ] || fail "not the same conversation, or asked for it"
phone project set swap --model claude | grep -q 'claude now, in the same conversation$' || fail "another model when it is done"; wait_for "opened quietly" '[ "$(tail -1 "$t/swap.models")" = opus ]'; sleep 0.5; is 'swap: done .*went on with sonnet' || fail "it was told something"
wait_for "it still hears" 'phone msg send swap "more" > /dev/null && sleep 1 && is "swap: done .*heard"'
phone project set swap --model gemini > "$t/out"; grep -q 'when it is started again' "$t/out" || fail "another program when it is done"; ! has sessions swap-1 || fail "its old tab is open"
phone project start swap "go on" > /dev/null; wait_for "Gemini goes on" "is 'swap: done .*gemini made it'"
phone project set swap --model claude > /dev/null; rm -f "$t/swap.resumed"; wait_for "a start with Claude again" 'phone project start swap "and back" > /dev/null 2>&1'; wait_for "its old conversation" '[ "$(cat "$t/swap.resumed" 2> /dev/null)" = "$i" ]'
n=$(wc -l < "$t/count"); phone project set swap --model gemini | grep -q 'as soon as the owner approves\|which the owner has approved' || fail "another program at work"; wait_for "the owner was asked" '[ "$(wc -l < "$t/count")" -gt "$n" ]'; grep -q 'Another model worked on this until now' "$t/asked" || fail "what the owner was told of another model"; wait_for "Gemini goes on at once" "is 'swap: done .*gemini made it'"; phone project cancel swap no > /dev/null 2>&1 || true
phone project start good "make it blue" > /dev/null; wait_for "the same session goes on" "is 'good: done .*heard: .*project good is underway: make it blue'"
phone msg send good "and round" | grep -q 'sent to good-1' || fail "a message to a project"; wait_for "a message to a done project" "is 'good: done .*heard: - message .* from your owner (by phone): and round (answer it now'"
! grep /input "$t/cw/log" | grep -qv "I stopped what\|/remote-control on" || fail "something was typed into a tab"; grep -q '"crosswalk_key":false' "$t/cw/log" || fail "a tab has the key to the others"
# Whoever wrote sees that it was read, and the answer; it writes to nobody else.
wait_for "an answer" "phone msg inbox | grep -q 'good-1 -> phone.*got it'"; phone project show good | grep -q 'the owner: and round (answered)' && phone project show good | grep -q 'good-1: got it' || fail "the conversation"
wait_for "the conversation, for the phone" "python3 -I -c 'import json,sys; g=next(p for p in json.load(open(sys.argv[1]))[\"projects\"] if p[\"name\"]==\"good\"); assert [(w[\"by\"],w[\"text\"],w[\"state\"]) for w in g[\"talk\"]][-1]==(\"\",\"and round\",\"answered\") and g[\"talk\"][0][\"text\"]==\"got it\"' '$t/shown' 2> /dev/null"
grep -q '"used":\[{"model":"Opus 5.6","helper":false,"replies":1,"written":1200,"read":2000003,"cached":2000000}\]' "$t/shown" || fail "its model and tokens, for the phone"
me=$HOME/.local/state/xw/tabs/good/xw; ! "$me" msg reply 99 hi 2> /dev/null && ! "$me" msg send phone hi 2> /dev/null || fail "it writes to anyone"; ! "$xw" --as mac project show good | grep -q 'the owner: and round' || fail "anyone reads the conversation"
wait_for "notified of an answer" "grep -q '\"project\":\"good\",\"state\":\"answered\"' '$t/told'"; wait_for "notices" "grep -q '\"project\":\"good\",\"state\":\"done\"' '$t/told'"
# The owner's phone gets how all stand, and what was said.
stands() { python3 -I -c 'import json,sys; p={x["name"]: x for x in json.load(open(sys.argv[1]))["projects"]}; g=p["good"]; assert p["early"]["state"]=="cancelled" and g["state"]=="done" and g["goal"]=="goal of good" and g["reports"][0]["headline"].startswith("heard:") and any(r["headline"]=="make it blue" for r in g["reports"]) and g["reports"][0]["at_ms"]>=g["reports"][-1]["at_ms"]' "$t/shown" 2> /dev/null; }
wait_for "how projects stand, for the phone" stands
new asks; wait_for "a question beside an open tab" "is 'asks: blocked .*which one'"
phone answer "$(phone asks | sed -n 's/^#\([0-9]*\) asks-1 .*/\1/p')" 2 > /dev/null; wait_for "the answer in the session" "is 'asks: done .*heard:'"; grep -q 'is answered: two' "$t/asks.heard" || fail "another answer"

# A done project is underway while its session is at work, and done as it was if that says nothing.
was=$(phone project list --all | sed -n 's/^good: done [^:]*: //p'); : > "$t/told"; n=$(wc -l < "$t/good.heard"); echo working > "$t/cw/status"; wait_for "work after it was done" "is 'good: underway .*working on it again'"
echo idle > "$t/cw/status"; wait_for "done as it was" "is 'good: done'"; [ "$(phone project list --all | sed -n 's/^good: done [^:]*: //p')" = "$was" ] || fail "another result"
sleep 1; ! grep -q '"project":"good"' "$t/told" || fail "told twice that it is done"; [ "$(wc -l < "$t/good.heard")" -eq "$n" ] || fail "the session is bothered with it"

# Gemini, by agy: the same, with the conversation's id from its hook.
touch "$t/agy.out"; MODEL=gemini new gem; wait_for "agy signed out" "is 'gem: blocked .*Gemini is signed out.*agy login'"; rm "$t/agy.out"; phone project start gem > /dev/null
wait_for "a session of agy" "is 'gem: done .*gemini made it'"; d=$HOME/.local/state/xw/tabs/gem; id=$(cat "$d/session"); [ "$(cat "$t/cw/gem-1.typed")" = "/remote-control on" ] && [ ! -e "$d/follow" ] || fail "Remote Control of agy, once"; [ -e "$HOME/.gemini/antigravity-cli/conversations/$id.db" ] || fail "which conversation it is"
python3 -I -c 'import json,sys; q=json.load(open(sys.argv[1])); assert q["boxed"] is False and "Gemini, NOT in Workstream" in q["program"] and "it asks you before a risky one" in q["program"] and "BypassSandbox" in q["text"], q' "$t/asked" || fail "what the owner was told of agy"
phone project look gem > "$t/look" || fail "a look at agy"; for w in 'was told: make it' 'said: I will make it' 'used run_command: API_TOKEN=\[hidden\] make it' 'exit code 2' 'Gemini 4 Neon high: 1 reply, 50 tokens written, 100 new read, 900 from cache'; do grep -q -- "$w" "$t/look" || fail "a look at agy lacks: $w"; done; ! grep -q 'abc123\|SECRET OUTPUT' "$t/look" || fail "a look at agy shows too much"
phone msg send gem "and round" > /dev/null; wait_for "a message to agy" "is 'gem: done .*heard: .*and round'"; wait_for "its answer" "phone project show gem | grep -q 'gem-1: got it'"
phone project close gem > /dev/null; wait_for "closed agy" "phone project show gem | grep -q 'tabs on mac: closed'"; [ "$(ls "$d")" = tab.json ] || fail "what is left of gem"
wait_for "a start after the close" 'phone project start gem "once more" > /dev/null 2>&1'; wait_for "agy's conversation goes on" '[ "$(cat "$t/gem.resumed" 2>/dev/null)" = "$id" ]'; wait_for "agy is done again" "is 'gem: done .*gemini made it'"
# In an agy window that its owner has open: no tab of its own, and else the same.
mkdir -p "$HOME/.gemini/antigravity-cli"; echo '{"model": "Gemini Neon (High)"}' > "$HOME/.gemini/antigravity-cli/settings.json"
"$t/bin/agy" window & win=$!; P+=($win); wait_for "the open agy" '[ -s "$HOME/.local/state/xw/sessions/w1.json" ]'
n=$(cw sessions | grep -o '"title"' | wc -l); MODEL=gemini new inn; wait_for "a session in the open agy" "is 'inn: done .*gemini made it'"; grep -q 'in the open agy project=inn' "$t/run.log" && ! has sessions inn-1 && ! has groups inn || fail "it has a tab"
python3 -I -c 'import json,sys; q=json.load(open(sys.argv[1])); assert "agy window that you have open" in q["program"] and "WITHOUT asking you" in q["program"], q' "$t/asked" || fail "what the owner was told of the open agy"
i=$(cat "$HOME/.local/state/xw/tabs/inn/session"); phone project look inn > "$t/look"; grep -q 'idle: it waits' "$t/look" && grep -q 'said: I will make it' "$t/look" && grep -q 'in the agy window' "$t/look" || fail "a look into the open agy"
# Another conversation in that project is a person's own.
c=$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["xw"]["Stop"][0]["command"])' "$HOME/.local/state/xw/tabs/inn/hooks/.agents/hooks.json"); [ "$(echo '{"hookEventName":"PreInvocation","conversationId":"mine"}' | sh -c "$c")" = "{}" ] && [ "$(cat "$HOME/.local/state/xw/tabs/inn/session")" = "$i" ] || fail "it took a person's conversation"
phone msg send inn "and round" > /dev/null; wait_for "a message into the open agy" "is 'inn: done .*heard: .*and round'"
phone project close inn > /dev/null; wait_for "left the open agy" "phone project show inn | grep -q 'closed (its conversation is archived in your agy)'"; grep -qx "$i True" "$t/agy.archived" && [ ! -e "$HOME/.gemini/config/projects/xw-inn.json" ] || fail "it is still in the list"; kill -0 "$win" || fail "the window went with it"
wait_for "a start after it" 'phone project start inn "once more" > /dev/null 2>&1'; wait_for "the same conversation there" '[ "$(cat "$t/inn.resumed" 2>/dev/null)" = "$i" ]'; wait_for "back in the list" '[ "$(tail -1 "$t/agy.archived")" = "$i False" ]'; wait_for "done again" "is 'inn: done .*gemini made it'"
MODEL=gemini new slow; wait_for "a slow one" "is 'slow: underway .*reading'"; phone project cancel slow enough > /dev/null; wait_for "stopped in the open agy" 'grep -qx "$(cat "$HOME/.local/state/xw/tabs/slow/session")" "$t/agy.cancelled" 2>/dev/null'
# The window is closed: the project says so, and goes on in a tab.
MODEL=gemini new slowly; wait_for "one in a long step" "is 'slowly: underway .*reading'"; phone msg send slowly "skip it" --now > /dev/null; wait_for "stopped for a message in the open agy" "is 'slowly: done .*heard: .*who stopped what you were doing.*skip it'"; grep -qx "$(cat "$HOME/.local/state/xw/tabs/slowly/session")" "$t/agy.cancelled" || fail "it was not stopped"
MODEL=gemini new slowmo; wait_for "one that gets another model" "is 'slowmo: underway .*reading'"; i=$(cat "$HOME/.local/state/xw/tabs/slowmo/session")
phone project set slowmo --model carbon | grep -q 'carbon now, in the same conversation, and goes on' || fail "another Gemini"; grep -q "^$i M2 I changed the model" "$t/agy.models" && grep -qx "$i" "$t/agy.cancelled" || fail "how it got another model"
phone msg send slowmo "and round" --now > /dev/null; wait_for "a message to it" "is 'slowmo: done .*heard'"; grep "^$i" "$t/agy.models" | tail -1 | grep -q ' M2 ' || fail "the other model was forgotten"
MODEL=gemini new slower; wait_for "another" "is 'slower: underway .*reading'"; i=$(cat "$HOME/.local/state/xw/tabs/slower/session"); kill "$win"; wait_for "a closed window" "is 'slower: blocked .*agy window it worked in was closed'"
phone project start slower > /dev/null; wait_for "the same conversation in a tab" 'has sessions slower-1 && [ "$(cat "$t/slower.resumed" 2>/dev/null)" = "$i" ]'; phone project cancel slower enough > /dev/null
MODEL=odd new odd; wait_for "agy without a tab" "is 'odd: planned, its start was refused' && grep -q 'agy with the terminal crosswalk' '$t/run.log'"

# The owner writes from their phone: a done project hears it once, though it is brought at each beat.
says() { python3 -I -c 'import json,sys; print(json.dumps({"answers": [dict(zip(["id", "project", "text"], sys.argv[2:5]), report=int(sys.argv[5]) if len(sys.argv) > 5 else next(p["report"] for p in json.load(open(sys.argv[1]))["projects"] if p["name"] == sys.argv[3]))]}))' "$t/shown" "$@" > "$t/a.new" && mv "$t/a.new" "$t/answers"; }
sees() { python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); p={x["name"]: x for x in d["projects"]}; assert eval(sys.argv[2])' "$t/shown" "$1" 2> /dev/null; }
wait_for "who hears a message" "sees 'p[\"good\"][\"hears\"] and not p[\"early\"][\"hears\"]'"
says 00112233445566ff good $'from my phone\nline two' 0; wait_for "a message of the owner" "phone project show good | grep -q 'the owner: from my phone'"; wait_for "its answer, on the phone" "sees '[w[\"text\"] for w in p[\"good\"][\"talk\"]][:2] == [\"got it\", \"from my phone\\nline two\"] and p[\"good\"][\"talk\"][1][\"by\"] == \"\" and p[\"good\"][\"talk\"][1][\"state\"] == \"answered\"'"
grep -q 'from your owner: from my phone' "$t/good.heard" || fail "who wrote"
"$xw" --as mac starts tell --key 00112233445566ff good "from my phone" > /dev/null; [ "$(phone project show good | grep -c 'the owner: from my phone')" -eq 1 ] || fail "a message brought twice"
says 00112233445566fe early hi 0; wait_for "nobody hears it" "sees 'any(x[\"id\"] == \"00112233445566fe\" and x[\"why\"] for x in d[\"took\"])'"; rm "$t/answers"
! phone starts tell --key 00112233445566fd good hi 2> /dev/null && ! "$HOME/.local/state/xw/tabs/good/xw" starts tell --key 00112233445566fd good hi 2> /dev/null || fail "others write as the owner"

# The owner answers on their phone: what they read, once, and nothing older.
id=$("$HOME/.local/state/xw/tabs/asks/xw" ask --options '2 | 1' --recommend 2 "how many now?" | sed 's/[^0-9]*\([0-9]*\).*/\1/'); "$HOME/.local/state/xw/tabs/asks/xw" report asks underway "more" > /dev/null; "$HOME/.local/state/xw/tabs/asks/xw" report asks blocked --ask "$id" "how many now?" > /dev/null
wait_for "the question on the phone" "sees 'p[\"asks\"][\"report\"] > 0 and p[\"asks\"][\"ask\"] == {\"text\": \"how many now?\", \"options\": [\"2\", \"1\"], \"recommend\": \"1\"} and p[\"good\"][\"report\"] == 0'"
says a1 asks 1 1; wait_for "an answer to something older is refused" "sees 'any(x[\"id\"] == \"a1\" and \"moved on\" in x[\"why\"] for x in d[\"took\"])'"; is 'asks: blocked' || fail "an old answer counted"
says a2 asks 1; wait_for "the owner's answer" "is 'asks: done .*heard:'"; grep -q 'is answered: 1' "$t/asks.heard" || fail "another choice than the one named"
phone asks "$id" | grep -q 'answered by owner: 1' || fail "whose answer it is"; wait_for "it is told that it was passed on" "sees '{\"id\": \"a2\", \"why\": \"\"} in d[\"took\"]'"
"$HOME/.local/state/xw/tabs/asks/xw" report asks underway "more" > /dev/null; "$HOME/.local/state/xw/tabs/asks/xw" report asks blocked "plug it in" > /dev/null; wait_for "no question" "sees 'p[\"asks\"][\"report\"] > 0 and p[\"asks\"][\"ask\"] is None'"
says a3 asks "it is plugged in"; wait_for "word of a repair" "is 'asks: done .*heard:'"; grep -q 'it is plugged in' "$t/asks.heard" || fail "what the owner did"; rm "$t/answers"

# Closing: not while it works, not what someone else opened, and no file.
echo working > "$t/cw/status"; phone project close good > /dev/null; wait_for "a busy session stays" "grep 'project=good are=open' \"$t/run.log\" | grep -q 'not closed: its session is still working'"; has sessions good-1 || fail "closed while it worked"
wait_for "which is underway then" "is 'good: underway'"; ! phone project close good 2> /dev/null || fail "closed at work"
echo idle > "$t/cw/status"; wait_for "and done again" "is 'good: done'"; phone project close good > /dev/null; wait_for "closed" "phone project show good | grep -q 'tabs on mac: closed'"
! has sessions good-1 && ! has groups good && [ -e "$app/made" ] && [ "$(ls "$HOME/.local/state/xw/tabs/good")" = tab.json ] || fail "what is left of good"
g=$(cw groups | python3 -c 'import json,sys; print(next(g["id"] for g in json.load(sys.stdin) if g["name"]=="asks"))')
curl -fs -H 'X-Crosswalk-Token: key' -d "{\"title\":\"mine\",\"command\":\"exec sleep 60\",\"work_dir\":\"/\",\"group_id\":\"$g\"}" "http://127.0.0.1:$((port + 1))/api/v1/sessions" > /dev/null
phone project close asks > /dev/null; wait_for "closed beside mine" "phone project show asks | grep -q 'closed (the group stays: 1 more in it)'"; has sessions mine && has groups asks && ! has sessions asks-1 || fail "closed what is not its own"

# Cancelled: it is interrupted, and its tab stays until someone agrees.
new long; wait_for "a long session" "is 'long: underway .*reading'"; phone project cancel long enough > /dev/null
wait_for "interrupted" 'grep -qx long-1 "$t/cw/interrupted"'; wait_for "still offered" "phone brief | grep -q 'long on mac'"; has sessions long-1 || fail "closed without asking"
! "$HOME/.local/state/xw/tabs/long/xw" queue > /dev/null 2>&1 || fail "a cancelled session still has its token"

# One that is done, for later.
new later; wait_for "a tab" "is 'later: underway .*reading'"; phone msg send later "finish" > /dev/null; wait_for "done before the stop" "is 'later: done'"

# Its tab is closed by hand; a new one resumes the conversation.
new hand; wait_for "a tab" "is 'hand: underway .*reading'"; i=$(cw sessions | python3 -c 'import json,sys; print(next(s["id"] for s in json.load(sys.stdin) if s["title"]=="hand-1"))')
curl -fs -X DELETE -H 'X-Crosswalk-Token: key' "http://127.0.0.1:$((port + 1))/api/v1/sessions/$i"; wait_for "a closed tab" "is 'hand: blocked .*its tab was closed'"
phone project start hand > /dev/null; wait_for "the conversation goes on" '[ -s "$t/hand.resumed" ]'; [ "$(cw groups | grep -o '"name": "hand"' | wc -l)" -eq 1 ] || fail "a second group"

# Stopped: the tab stays, and the project says why.
kill -TERM "$run"; wait "$run" || fail "a polite stop"; is 'hand: blocked .*was stopped; the tab is still open' || fail "a stopped program"; has sessions hand-1 || fail "the tab went with it"

# Done, and the approval is gone with the program: with a new one the same conversation
# goes on, whether its tab is still open or was closed.
"$xw" --as mac project-run --beat 100ms 2>> "$t/run.log" & run=$!; P+=($run)
phone project cancel hand enough > /dev/null
for p in later good; do
  n=$(wc -l < "$t/count"); rm -f "$t/$p.resumed" "$t/$p.heard"; echo working > "$t/cw/status"; phone project start $p "one more verse" > /dev/null; sleep 1; echo idle > "$t/cw/status"; wait_for "$p goes on" '[ -s "$t/$p.resumed" ]'
  [ "$(wc -l < "$t/count")" -eq $((n + 1)) ] || fail "$p went on without a new approval"
  python3 -I -c 'import json,sys; q=json.load(open(sys.argv[1])); assert q["start"]["note"] in q["text"] and q["start"]["note"]=="one more verse", q' "$t/asked" || fail "its owner did not see what is wanted"
  grep -q 'one more verse' "$t/args" && [ "$(cw sessions | grep -o "\"title\": \"$p-1\"" | wc -l)" -eq 1 ] || fail "what $p was told, or a second tab"
  phone project cancel $p enough > /dev/null 2>&1 || is "$p: done"
done
# It stops without a word: its owner hears of it (and so does the session, which may go on at once), but not while an agent of its is at work.
kill -TERM "$run"; wait "$run" || fail "a polite stop"; "$xw" --as mac project-run --beat 100ms --quiet 3s 2>> "$t/run.log" & run=$!; P+=($run)
echo working > "$t/cw/status"; new still; wait_for "a tab" "is 'still: underway .*reading'"; sleep 4; is 'still: underway' || fail "one at work was called quiet"
echo idle > "$t/cw/status"; wait_for "a quiet session" "phone project show still | grep -q 'its session stopped 3s ago without saying'"
echo "ok: crosswalk_test"
