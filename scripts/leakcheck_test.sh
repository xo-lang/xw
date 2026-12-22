#!/bin/sh
# Plants each kind of leak in a scratch repository: leakcheck.sh must fail on
# each, never print the private string, and pass on a clean one.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
printf '# comment\n\nzebra-private-host\n' > "$t/list"
export XW_PRIVATE_LIST="$t/list"
new() { rm -rf "$t/r"; git init -q "$t/r"; cd "$t/r"; git config user.name t; git config user.email t@example.com; echo "listen on 127.0.0.1" > a; git add a; git commit -qm start; }
want() { # NAME RC
	rc=0; "$here/leakcheck.sh" "$t/r" > "$t/out" 2>&1 || rc=$?
	[ "$rc" = "$2" ] || { echo "FAIL $1: rc $rc, want $2"; cat "$t/out"; exit 1; }
	! grep -qi zebra-private "$t/out" || { echo "FAIL $1: printed the private string"; exit 1; }
	echo "ok $1"
}
u=Users
new; want clean 0
grep -q "passed (1 commits)" "$t/out" || { echo "FAIL clean: no commit count"; cat "$t/out"; exit 1; }
new; echo "ssh Zebra-Private-Host" > b; want untracked-private-string 1
new; echo zebra-private-host > b; git add b; git commit -qm b; git rm -q b; git commit -qm gone; want deleted-but-in-history 1
new; git commit -q --allow-empty -m "moved off zebra-private-host"; want commit-message 1
new; echo "/$u/alice/notes" > b; want home-path 1
new; echo "host 8.8.4"".4" > b; want public-ip 1
new; echo "host 210.1.2"".3, and 10.1.2.3" > b; want public-ip-ending-like-a-private-one 1
new; echo "10.1.2.3 192.168.1.9 203.0.113.7" > b; want private-and-documentation-ips 0
new; printf -- '-----BEGIN RSA %s KEY-----\n%s\n-----END RSA %s KEY-----\n' PRIVATE "$(openssl rand -base64 400)" PRIVATE > b; want secret 1
new; XW_PRIVATE_LIST="$t/none"; export XW_PRIVATE_LIST; want no-list 2
