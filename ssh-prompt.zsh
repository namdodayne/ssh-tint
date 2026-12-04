# ssh(): đổi nền terminal theo MÁY THẬT + prompt có nhãn host/user/đường dẫn/git trên server.
# Máy thật = `ssh -G <đích>` (đọc ~/.ssh/config), nên `agent`, `user@agent`, `ssh -p 22 agent` cùng ra một màu.

# Per-machine tables, keyed by the real hostname `ssh -G` returns. Define them in hosts.zsh (gitignored; see hosts.example.zsh).
typeset -gA SSH_PROMPT_BG SSH_PROMPT_FG SSH_PROMPT_KIND
[[ -r ${0:A:h}/hosts.zsh ]] && source ${0:A:h}/hosts.zsh
SSH_PROMPT_BG_DEFAULT=${SSH_PROMPT_BG_DEFAULT:-'#2a1a3a'}   # tím: máy chưa khai báo
SSH_PROMPT_RC=${SSH_PROMPT_RC:-${0:A:h}/rc.bash}
SSH_PROMPT_ZSH_RC=${SSH_PROMPT_ZSH_RC:-${0:A:h}/rc.zsh}
SSH_PROMPT_SH_RC=${SSH_PROMPT_SH_RC:-${0:A:h}/rc.sh}
SSH_PROMPT_PS_RC=${SSH_PROMPT_PS_RC:-${0:A:h}/rc.ps1}
# Windows: dùng pwsh 7 portable nếu có, không thì powershell 5.1 có sẵn. cmd vẫn là shell mặc định của server.
SSH_PROMPT_PWSH=${SSH_PROMPT_PWSH:-}   # full path of a portable pwsh 7 on the server; empty = powershell only

ssh() {
  local host
  [[ -t 1 ]] && host=$(command ssh -G "$@" 2>/dev/null | awk '$1=="hostname"{print $2; exit}')
  __ssh_prompt_run "$host" ssh "$@"
}

# __ssh_prompt_run <host> <ssh|tsh> <args>: colour for <host>, then run `ssh <args>` or `tsh ssh <args>`.
# The prompt is injected only when <args> is a single destination, on a tty.
__ssh_prompt_run() {
  local host=$1 bg rc kind fg
  local -a cmd=(ssh)
  [[ $2 == tsh ]] && cmd=(tsh ssh)
  shift 2
  if [[ -t 1 ]]; then
    bg=${SSH_PROMPT_BG[$host]:-$SSH_PROMPT_BG_DEFAULT}
    fg=${SSH_PROMPT_FG[$host]:-1;36}
    kind=${SSH_PROMPT_KIND[$host]}
    printf '\e]11;%s\a' "$bg" >/dev/tty
  fi
  {
    if [[ $# -eq 1 && -t 0 && -t 1 && -n $kind ]]; then
      case $kind in
        bash)
          if [[ -f $SSH_PROMPT_RC ]]; then
            local b64=$(base64 < "$SSH_PROMPT_RC" | tr -d '\n')
            # Wrapped in sh -c so any login shell (dash, fish, csh) can parse it; <(...) is then expanded by bash itself.
            # No bash on the server, or SSH_PROMPT_FORCE_SH set: plain sh/dash prompt from rc.sh.
            local b64sh=$(base64 < "$SSH_PROMPT_SH_RC" | tr -d '\n')
            local script="FORCE_SH=${SSH_PROMPT_FORCE_SH:+1}; RC_FG=\"$fg\"; export RC_FG; RC_B64=$b64; export RC_B64; if [ -z \"\$FORCE_SH\" ] && command -v bash >/dev/null 2>&1; then exec bash -c \"exec bash --rcfile <(echo \\\"\\\$RC_B64\\\" | base64 -d) -i\"; fi; eval \"\$(echo $b64sh | base64 -d)\"; exec sh -i"
            command "${cmd[@]}" -t "$1" "sh -c '$script'"
          else command "${cmd[@]}" "$@"; fi ;;
        zsh)
          if [[ -f $SSH_PROMPT_ZSH_RC ]]; then
            local b64=$(base64 < "$SSH_PROMPT_ZSH_RC" | tr -d '\n')
            # zsh cannot read an rc from a pipe: use a private temp ZDOTDIR that sources the user's own rc, removed on exit
            command "${cmd[@]}" -t "$1" 'export RC_FG="'$fg'"; export RC_B64='$b64'; d=$(mktemp -d) || exit 1; trap "rm -rf \"$d\"" EXIT HUP TERM; echo "$RC_B64" | base64 -d > "$d/rc.zsh"; printf "%s\n" "HISTFILE=\$HOME/.zsh_history" "[ -r \$HOME/.zshenv ] && source \$HOME/.zshenv" "[ -r \$HOME/.zshrc ] && source \$HOME/.zshrc" "source $d/rc.zsh" > "$d/.zshrc"; ZDOTDIR="$d" zsh -i'
          else command "${cmd[@]}" "$@"; fi ;;
        ps)
          if [[ -f $SSH_PROMPT_PS_RC ]]; then
            # -EncodedCommand (UTF-16LE base64) avoids cmd.exe quoting; cmd line limit is ~8k chars, so the payload appears twice at most
            local enc=$({ print -r -- "\$env:RC_FG='$fg'"; command cat "$SSH_PROMPT_PS_RC"; } | iconv -f UTF-8 -t UTF-16LE | base64 | tr -d '\n')
            if [[ -n $SSH_PROMPT_PWSH ]]; then
              command "${cmd[@]}" -t "$1" "if exist $SSH_PROMPT_PWSH ($SSH_PROMPT_PWSH -NoLogo -NoExit -EncodedCommand $enc) else (powershell -NoLogo -NoExit -EncodedCommand $enc)"
            else
              command "${cmd[@]}" -t "$1" "powershell -NoLogo -NoExit -EncodedCommand $enc"
            fi
          else command "${cmd[@]}" "$@"; fi ;;
        *) command "${cmd[@]}" "$@" ;;
      esac
    else
      command "${cmd[@]}" "$@"
    fi
    rc=$?
  } always {
    # Reset the colour even when Ctrl-C kills the client and aborts this function
    [[ -t 1 ]] && printf '\e]111\a' >/dev/tty
  }
  return $rc
}

# Teleport: `tsh ssh` gets the same colour and prompt, keyed by the node name as typed (no user@).
# Every other tsh command runs untouched.
tsh() {
  [[ $1 == ssh ]] || { command tsh "$@"; return }
  shift
  local host
  [[ -t 1 ]] && host=$(__tsh_ssh_node "$@")
  __ssh_prompt_run "$host" tsh "$@"
}

# Flags of `tsh ssh` that take a value (`tsh ssh --help`, Teleport 18). Any other flag is a switch.
typeset -g __tsh_ssh_short=likJpLDRco
typeset -ga __tsh_ssh_long=(login proxy relay user ttl identity cert-format auth add-keys-to-agent bind-addr
  callback mfa-mode mlock piv-slot jumphost port forward dynamic-forward remote-forward cluster option
  x11-untrusted-timeout invite reason request-reason request-mode log-dir)

# Prints the node of `tsh ssh [flags] [user@]node [command]`. Nothing for a label selector (env=prod).
__tsh_ssh_node() {
  emulate -L zsh
  local a i dest
  while (( $# )); do
    a=$1; shift
    case $a in
      --) dest=$1; break ;;
      --*=*) ;;
      --*) (( ${__tsh_ssh_long[(Ie)${a#--}]} )) && shift $(( $# > 0 )) ;;
      -?*)   # -t, -tA, -p 22, -p22, -tp 22
        for (( i = 2; i <= $#a; i++ )); do
          [[ $__tsh_ssh_short == *${a[i]}* ]] || continue
          (( i == $#a )) && shift $(( $# > 0 ))
          break
        done ;;
      *) dest=$a; break ;;
    esac
  done
  dest=${dest##*@}
  [[ -z $dest || $dest == *=* ]] || print -r -- "$dest"
}
