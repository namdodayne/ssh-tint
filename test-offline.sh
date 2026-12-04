#!/bin/sh
# Offline tests for the ssh and tsh wrappers. Fake ssh/tsh come first in PATH: nothing leaves this machine.
# Run with bash or zsh: `bash test-offline.sh`, `zsh test-offline.sh`. Needs zsh and python3 (for a pty).
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d) || exit 2
trap 'rm -rf "$tmp"' EXIT
trap 'exit 130' INT TERM
fail=0
ok(){ echo "PASS $1"; }; bad(){ echo "FAIL $1"; fail=1; }

mkdir "$tmp/bin" "$tmp/src" "$tmp/tsh-home"
cp "$here/ssh-prompt.zsh" "$here/rc.bash" "$here/rc.sh" "$here/rc.zsh" "$here/rc.ps1" "$tmp/src/"
cat > "$tmp/src/hosts.zsh" <<'EOF'
SSH_PROMPT_BG=(   web1 '#102030' db1 '#203040' win1 '#304050' )
SSH_PROMPT_FG=(   web1 '1;32' )
SSH_PROMPT_KIND=( web1 bash db1 zsh win1 ps )
EOF

# Fake ssh/tsh: record argv (and the last arg) to $FAKE_LOG, exit with $FAKE_RC; FAKE_RC=int dies of SIGINT.
cat > "$tmp/bin/ssh" <<'EOF'
#!/bin/sh
if [ "$(basename "$0")" = ssh ] && [ "$1" = -G ]; then   # host lookup: print the destination
  shift
  while [ $# -gt 0 ]; do case $1 in -[oplJ]) shift 2 ;; -*) shift ;; *) break ;; esac; done
  echo "hostname ${1##*@}"; exit 0
fi
{ printf 'argc=%s\n' "$#"; for a in "$@"; do printf '[%s]\n' "$a"; done; } > "$FAKE_LOG"
last=; for a in "$@"; do last=$a; done; printf '%s' "$last" > "$FAKE_LOG.last"
[ "$FAKE_RC" = int ] && kill -INT $$
exit "${FAKE_RC:-0}"
EOF
cp "$tmp/bin/ssh" "$tmp/bin/tsh"
chmod +x "$tmp/bin/ssh" "$tmp/bin/tsh"

cat > "$tmp/pty.py" <<'EOF'
import os, pty, sys
pid, fd = pty.fork()
if pid == 0:
    os.execvp(sys.argv[1], sys.argv[1:])
out = b""
while True:
    try: d = os.read(fd, 65536)
    except OSError: break
    if not d: break
    out += d
_, st = os.waitpid(pid, 0)
sys.stdout.buffer.write(out)
sys.exit(os.waitstatus_to_exitcode(st))
EOF

PATH="$tmp/bin:$PATH"; FAKE_BIN=$tmp/bin; SRC=$tmp/src; TELEPORT_HOME=$tmp/tsh-home; FAKE_LOG=$tmp/log
export PATH FAKE_BIN SRC TELEPORT_HOME FAKE_LOG
[ "$(command -v tsh)" = "$tmp/bin/tsh" ] || { echo "ABORT: tsh is not the fake one"; exit 2; }
[ "$(command -v ssh)" = "$tmp/bin/ssh" ] || { echo "ABORT: ssh is not the fake one"; exit 2; }
# Same guard inside every child zsh, before the wrapper is sourced.
pre='[[ $(command -v tsh) == $FAKE_BIN/tsh && $(command -v ssh) == $FAKE_BIN/ssh ]] || { print -u2 "ABORT: fake tsh/ssh not first in PATH"; exit 99 }
source $SRC/ssh-prompt.zsh
"$@"'

# run RC CMD...: run CMD in a clean zsh with the wrapper, no tty. tty RC CMD...: same, interactive zsh in a pty.
run() { rc=$1; shift; rm -f "$FAKE_LOG" "$FAKE_LOG.last"
  FAKE_RC=$rc zsh -f -c "$pre" zsh "$@" </dev/null >"$tmp/out" 2>&1; st=$?; }
tty() { rc=$1; shift; rm -f "$FAKE_LOG" "$FAKE_LOG.last"
  FAKE_RC=$rc python3 -I "$tmp/pty.py" zsh -f -i -c "$pre" zsh "$@" >"$tmp/out" 2>&1; st=$?; }
argv() { printf 'argc=%s\n' "$#"; for a in "$@"; do printf '[%s]\n' "$a"; done; }
sent() { [ -f "$FAKE_LOG" ] && [ "$(cat "$FAKE_LOG")" = "$(argv "$@")" ]; }   # the fake got exactly these args
has() { grep -qF "$1" "$tmp/out"; }
hasnt() { ! has "$1"; }
bg() { printf '\033]11;%s\007' "$1"; }
RESET=$(printf '\033]111\007'); OSC=$(printf '\033]')
show() { echo "  st=$st"; [ -f "$FAKE_LOG" ] && sed 's/^/  /' "$FAKE_LOG"; od -c "$tmp/out" | head -5; }

echo "== tsh ssh: node detected from the arguments"
node() { want=$1; shift
  got=$(zsh -f -c "$pre" zsh __tsh_ssh_node "$@" 2>&1)
  [ "$got" = "$want" ] && ok "node [$*] -> ${want:-none}" || bad "node [$*] -> ${want:-none}, got '$got'"; }
node web1     web1
node web1     root@web1
node web1     -l root web1
node web1     --login root web1
node web1     --login=root web1
node web1     -p 2222 web1
node web1     -p2222 web1
node web1     -tA web1
node web1     -tp 2222 web1
node web1     -t -A -N -X -Y -d -f web1
node web1     --no-tty --insecure --no-resume web1
node web1     -c prod --cluster prod --proxy p.example.com:443 web1
node web1     --proxy=p.example.com:443 --cluster=prod web1
node web1     -J jump.example.com:3023 web1
node web1     -L 8080:localhost:80 -D 1080 -R 9000:localhost:9000 -N web1
node web1     -o 'ForwardAgent yes' --option=Compression=yes web1
node web1     --user alice -i /tmp/id -k no --ttl 60 web1
node web1     --request-reason 'need db access' --reason 'on call' web1
node web1     --x11-untrusted-timeout 5m -X web1
node web1     web1 ls -la /tmp
node web1     -- web1
node web1     -l root -- root@web1 -p 22
node ''       env=prod
node ''       root@env=prod,role=db uptime
node ''       -l root
node ''

echo "== other tsh commands pass straight through"
for rc in 0 1 255; do
  run $rc tsh status
  [ "$st" = "$rc" ] && sent status && ok "tsh status, exit $rc" || { bad "tsh status, exit $rc"; show; }
done
pass() { run 0 tsh "$@"; [ "$st" = 0 ] && sent "$@" && ok "tsh [$*]" || { bad "tsh [$*]"; show; }; }
pass login --proxy=p.example.com:443 --user=alice
pass ls env=prod
pass logout
pass version
pass --proxy=p.example.com ssh web1   # global flag first: not wrapped
pass scp ./a 'web1:/tmp/b c'
pass
pass ssh                               # no node: tsh prints its own error

echo "== tsh ssh without a tty: no colour, args untouched"
for rc in 0 1 255; do
  run $rc tsh ssh -l root web1 uptime
  [ "$st" = "$rc" ] && sent ssh -l root web1 uptime && ok "tsh ssh -l root web1 uptime, exit $rc" || { bad "no tty, exit $rc"; show; }
done
run 0 tsh ssh web1
sent ssh web1 && hasnt "$OSC" && ok "tsh ssh web1: no injection, no colour" || { bad "tsh ssh web1 no tty"; show; }
run 0 tsh ssh web1 'echo "a  b"; ls' '$HOME' '*' "it's" '`id`' 'x
y'
sent ssh web1 'echo "a  b"; ls' '$HOME' '*' "it's" '`id`' 'x
y' && ok "tsh ssh: special chars kept" || { bad "tsh ssh: special chars kept"; show; }

echo "== on a tty: same prompt payload as ssh"
for d in web1:bash:'#102030' root@db1:zsh:'#203040' win1:ps:'#304050'; do
  dest=${d%%:*}; kind=${d#*:}; kind=${kind%%:*}; col=${d##*:}
  tty 0 ssh "$dest"; cp "$FAKE_LOG.last" "$tmp/ssh-payload"
  [ "$st" = 0 ] && sent -t "$dest" "$(cat "$tmp/ssh-payload")" && has "$(bg "$col")" && has "$RESET" \
    && ok "ssh $dest: $kind prompt, colour set and reset" || { bad "ssh $dest"; show; }
  tty 0 tsh ssh "$dest"
  [ "$st" = 0 ] && sent ssh -t "$dest" "$(cat "$tmp/ssh-payload")" && has "$(bg "$col")" && has "$RESET" \
    && ok "tsh ssh $dest: same payload as ssh" || { bad "tsh ssh $dest"; show; }
done
b64=$(base64 < "$here/rc.bash" | tr -d '\n')
tty 0 tsh ssh web1
case $(cat "$FAKE_LOG.last") in *"RC_FG=\"1;32\""*"RC_B64=$b64;"*) ok "tsh ssh web1: payload carries rc.bash and FG" ;; *) bad "payload content"; show ;; esac

echo "== on a tty: colour only, args untouched"
check_tty() { label=$1; want_bg=$2; want_rc=$3; shift 3
  tty "$want_rc" "$@"; shift   # drop the command name: the fake records only its own args
  [ "$st" = "$want_rc" ] && sent "$@" && has "$(bg "$want_bg")" && has "$RESET" && ok "$label" || { bad "$label"; show; }; }
check_tty "tsh ssh web1 uptime: no injection"          '#102030' 0   tsh ssh web1 uptime
check_tty "tsh ssh -l root -p 2222 web1: no injection" '#102030' 0   tsh ssh -l root -p 2222 web1
check_tty "tsh ssh --cluster=prod root@db1 ls -la"     '#203040' 0   tsh ssh --cluster=prod root@db1 ls -la
check_tty "tsh ssh other: default colour"              '#2a1a3a' 0   tsh ssh other
check_tty "tsh ssh env=prod: default colour"           '#2a1a3a' 0   tsh ssh env=prod
check_tty "tsh ssh (no node): default colour"          '#2a1a3a' 1   tsh ssh
check_tty "tsh ssh web1 false: exit 1, reset"          '#102030' 1   tsh ssh web1 false
check_tty "tsh ssh web1 exit: exit 255, reset"         '#102030' 255 tsh ssh web1 exit
check_tty "tsh ssh web1 + special chars: kept"         '#102030' 0   tsh ssh web1 'echo "a  b"; ls' '$HOME' '*' "it's"
check_tty "ssh web1 uptime: exit 3, reset"             '#102030' 3   ssh web1 uptime
check_tty "ssh -p 22 web1: no injection"               '#102030' 0   ssh -p 22 web1
tty 255 tsh ssh web1
[ "$st" = 255 ] && has "$RESET" && ok "tsh ssh web1 (injected): exit 255, reset" || { bad "injected exit 255"; show; }
tty 0 tsh status
[ "$st" = 0 ] && sent status && hasnt "$OSC" && ok "tsh status on a tty: no colour" || { bad "tsh status on a tty"; show; }

echo "== ssh without a tty: args untouched"
for rc in 0 1 255; do
  run $rc ssh -p 22 web1 'echo "a  b"' '$HOME'
  [ "$st" = "$rc" ] && sent -p 22 web1 'echo "a  b"' '$HOME' && hasnt "$OSC" && ok "ssh no tty, exit $rc" || { bad "ssh no tty, exit $rc"; show; }
done

echo "== Ctrl-C: the client dies of SIGINT, colour is still reset"
intr() { tty int "$@"
  [ "$st" = 130 ] && has "$RESET" && ok "$*: reset after SIGINT, exit 130" || { bad "$*: reset after SIGINT"; show; }; }
intr ssh web1
intr ssh web1 uptime
intr tsh ssh web1
intr tsh ssh web1 ls

exit $fail
