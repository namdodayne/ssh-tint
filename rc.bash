# Injected remote prompt. Nothing here is written to the server.
[ -r /etc/profile ] && . /etc/profile
for f in ~/.bash_profile ~/.bash_login ~/.profile; do
  [ -r "$f" ] && { . "$f"; break; }
done 2>/dev/null

__prompt() {
  local rc=$?   # must be first
  local badge br code mark
  if [ "$EUID" = 0 ]; then
    badge='\[\e[1;31m\][ROOT@\h]\[\e[0m\]'
  else
    badge="\[\e[${RC_FG:-1;36}m\][\u@\h]\[\e[0m\]"
  fi
  br=$(git symbolic-ref --short HEAD 2>/dev/null)
  [ -n "$br" ] && br=" \[\e[35m\]$br\[\e[0m\]"
  if [ "$rc" != 0 ]; then
    code=" \[\e[31m\]✗$rc\[\e[0m\]"; mark='\[\e[31m\]❯\[\e[0m\] '
  else
    code=''; mark='\[\e[32m\]❯\[\e[0m\] '
  fi
  [ "$EUID" = 0 ] && mark='\[\e[1;31m\]#\[\e[0m\] '
  PS1="$badge \[\e[34m\]\w\[\e[0m\]$br$code\n$mark"
}
PROMPT_COMMAND=__prompt
alias ll='ls -la --color=auto'
alias ls='ls --color=auto'
# sudo -i / sudo -s: root shell re-reads this rc from memory (RC_B64), nothing written to disk
sudo() {
  if [ $# -eq 1 ] && { [ "$1" = -i ] || [ "$1" = -s ]; } && [ -n "$RC_B64" ]; then
    command sudo bash -c 'exec bash --rcfile <(echo "$1" | base64 -d) -i' _ "$RC_B64"
  else
    command sudo "$@"
  fi
}
last -F "$USER" 2>/dev/null | grep -v 'still logged in' | head -1
