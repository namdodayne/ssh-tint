#!/usr/bin/env zsh
# Read-only tests against host agent.
cd ${0:A:h}
H=${SSH_PROMPT_TEST_HOST:-agent}; O=(-o BatchMode=yes); fail=0
ok(){ echo "PASS $1"; }; bad(){ echo "FAIL $1"; fail=1; }

out=$(command ssh $O $H true 2>&1)
if [[ $out == *"Permission denied"* ]]; then echo "run sshon"; exit 2; fi

bash -n rc.bash && ok "a bash -n" || bad "a bash -n"

source ./ssh-prompt.zsh
ssh() { command ssh -o BatchMode=yes "$@" }   # wrap: BatchMode, still goes via function logic below
unfunction ssh; source ./ssh-prompt.zsh
cmd='hostname; echo hi'
a=$(ssh -o BatchMode=yes $H "$cmd" </dev/null | od -c)
b=$(command ssh -o BatchMode=yes $H "$cmd" </dev/null | od -c)
[[ $a == $b ]] && ok "b identical output" || bad "b identical output"

ssh -o BatchMode=yes $H "$cmd" </dev/null > /tmp/sshp.$$ 2>&1
grep -q $'\e' /tmp/sshp.$$ && bad "c no ESC in file" || ok "c no ESC in file"
rm -f /tmp/sshp.$$

# d: interactive session in a pty, injected the same way ssh() does
res=$(python3 -I - <<PY
import pty,os,sys,time,select,base64
rc=base64.b64encode(open("rc.bash","rb").read()).decode()
cmd="bash --rcfile <(echo %s | base64 -d) -i" % rc
pid,fd=pty.fork()
if pid==0:
    os.execvp("ssh",["ssh","-o","BatchMode=yes","-t","$H",cmd])
buf=b""
def rd(t):
    global buf
    end=time.time()+t
    while time.time()<end:
        r,_,_=select.select([fd],[],[],0.3)
        if r:
            try: d=os.read(fd,4096)
            except OSError: return
            if not d: return
            buf+=d
rd(4); os.write(fd,b"echo PS1=\$PS1\n"); rd(2); os.write(fd,b"exit\n"); rd(3)
_,st=os.waitpid(pid,0)
print(buf.decode(errors="replace")); print("EXIT",os.waitstatus_to_exitcode(st))
PY
)
[[ $res == *'PS1='*'[\u@\h]'* ]] && ok "d PS1 badge" || { bad "d PS1 badge"; echo "$res"; }
[[ $res == *"EXIT 0"* ]] && ok "d clean exit" || { bad "d clean exit"; echo "$res" | tail -5; }
left=$(command ssh $O $H 'ls /run/user/$(id -u) /tmp 2>&1' </dev/null | grep -iE 'rcfile|ssh-prompt|rc\.bash|\.rc$' )
[[ -z $left ]] && ok "d no leftover rc file" || { bad "d leftover: $left"; }

ssh -o BatchMode=yes $H 'exit 3' </dev/null; [[ $? -eq 3 ]] && ok "e exit code 3" || bad "e exit code"
exit $fail
