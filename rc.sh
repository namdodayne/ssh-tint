# POSIX sh/dash prompt, for servers without bash. Evaluated by the remote wrapper;
# the `sh -i` it then execs inherits the exported PS1 (dash/ash expand $(...) at every prompt).
E=$(printf '\033')
H=$(hostname -s 2>/dev/null || hostname)
if [ "$(id -u)" = 0 ]; then
  BADGE="${E}[1;31m[ROOT@$H]${E}[0m"
  MARK="${E}[1;31m#${E}[0m"
else
  BADGE="${E}[${RC_FG:-1;36}m[$(id -un)@$H]${E}[0m"
  MARK="${E}[32m>${E}[0m"
fi
# Exit code must come first: every later $(...) overwrites $?
PS1='$(s=$?; [ "$s" = 0 ] || printf "\033[31m✗%s\033[0m " "$s")${BADGE} ${E}[34m$(case $PWD in "$HOME"*) printf "~%s" "${PWD#"$HOME"}";; *) printf "%s" "$PWD";; esac)${E}[0m$(b=$(git symbolic-ref --short HEAD 2>/dev/null) && printf " \033[35m%s\033[0m" "$b")
${MARK} '
export E BADGE MARK PS1
