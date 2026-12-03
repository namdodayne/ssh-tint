# Copy to hosts.zsh and edit. Keys = real hostname from `ssh -G <alias>`.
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
