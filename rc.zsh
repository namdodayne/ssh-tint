# Injected remote prompt for zsh hosts (macOS). Runs after the user's own ~/.zshrc.
unset ZDOTDIR   # the temp ZDOTDIR is only for startup; child shells use the normal config
setopt prompt_subst
autoload -Uz add-zsh-hook

# Raw escapes, not %F{n}: zsh emits broken codes for 256-colour numbers when terminfo lacks them
__rc_prompt() {
  local rc=$?   # must be first
  local e=$'\e' badge br code mark
  if (( EUID == 0 )); then
    badge="%{${e}[1;31m%}[ROOT@%m]%{${e}[0m%}"
  else
    badge="%{${e}[${RC_FG:-1;36}m%}[%n@%m]%{${e}[0m%}"
  fi
  br=$(git symbolic-ref --short HEAD 2>/dev/null)
  [[ -n $br ]] && br=" %{${e}[35m%}${br}%{${e}[0m%}"
  if (( rc )); then
    code=" %{${e}[31m%}✗${rc}%{${e}[0m%}"; mark="%{${e}[31m%}❯%{${e}[0m%} "
  else
    code=''; mark="%{${e}[32m%}❯%{${e}[0m%} "
  fi
  (( EUID == 0 )) && mark="%{${e}[1;31m%}#%{${e}[0m%} "
  PROMPT="${badge} %{${e}[34m%}%~%{${e}[0m%}${br}${code}"$'\n'"${mark}"
}
add-zsh-hook precmd __rc_prompt
last "$USER" 2>/dev/null | grep -v -e 'still logged in' -e '^$' -e 'wtmp begins' | head -1
