# Copy to hosts.zsh and edit. Keys = real hostname, not the alias: ssh -G <alias> | awk '/^hostname /{print $2}'
# Teleport (tsh ssh): key = node name as typed, without user@ (see `tsh ls`).
# Label colours: 1;31 red, 1;32 green, 1;33 yellow, 1;36 cyan (root/admin is always red).
# Colour: BG = terminal background (OSC 11), FG = SGR code of the [user@host] label.
# KIND = shell to inject the prompt into: bash | zsh | ps (PowerShell). Omit = colour only.
SSH_PROMPT_BG=(
  server1.example.com '#12263a'
  192.0.2.10          '#3a1212'
)
SSH_PROMPT_FG=(
  server1.example.com '1;36'
  192.0.2.10          '1;31'
)
SSH_PROMPT_KIND=(
  server1.example.com bash
  192.0.2.10          ps
)
# Windows only: portable pwsh 7 on the server; leave unset to use built-in powershell.
# SSH_PROMPT_PWSH='C:\tools\pwsh\pwsh.exe'
# SSH_PROMPT_BG_DEFAULT='#2a1a3a'   # background for hosts not listed above
# SSH_PROMPT_FORCE_SH=1             # force the plain sh prompt (for testing)
