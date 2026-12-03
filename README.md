# ssh-tint

![license](https://img.shields.io/badge/license-MIT-blue) ![shell](https://img.shields.io/badge/shell-zsh-green)

**Know which server you are on at a glance.** A zsh `ssh()` wrapper that tints the terminal
background per machine and gives the remote shell a coloured `[user@host]` prompt with path,
git branch and exit code. Nothing is installed on the server.

```
[deploy@web1] ~/app main
❯ false
[deploy@web1] ~/app main ✗1
❯
[ROOT@web1] /etc          <- root / admin is always bold red, with a red #
#
```

## Quick start
1. `cp hosts.example.zsh hosts.zsh` and list your machines (colour + shell type).
2. Add `source /path/to/ssh-prompt.zsh` to `~/.zshrc`.
3. Open a new terminal and run `ssh <host>`.

Terminal background uses OSC 11, tested in Orca and VS Code terminals.

| Server shell | How the prompt is injected |
|---|---|
| bash | rc sent base64 via `bash --rcfile <(...)`, no file written |
| sh / dash | exported `PS1` (fallback when bash is missing) |
| zsh | private temp `ZDOTDIR`, removed on exit |
| PowerShell | `-EncodedCommand` |

## How the machine is recognised
`ssh -G <args>` resolves the real hostname from `~/.ssh/config`, so `web`, `user@web`,
`ssh -p 22 web` and a second alias of the same machine all get the same colour.
Tables live in `hosts.zsh` (gitignored; copy `hosts.example.zsh`), keyed by that hostname:
`SSH_PROMPT_BG` (terminal background), `SSH_PROMPT_FG` (bold colour of the `[user@host]`
label, no background) and `SSH_PROMPT_KIND` (shell type: `bash`, `zsh`, `ps`). The FG code is
passed to the server as `RC_FG`. root/admin labels are always bold red, plus a red `#`.
Unknown machine: purple background, no prompt.

Background is set with OSC 11 and reset (OSC 111) on exit. Only when stdout is a tty.

## How the prompt is injected
Only for `ssh <dest>` with exactly one argument on a tty; any other form
(flags, remote command, pipes, scripts) runs plain `command ssh "$@"`.
- bash: rc sent base64 inside `sh -c`, read via `bash --rcfile <(...)`. Nothing written. No bash on server, or `SSH_PROMPT_FORCE_SH=1`: `rc.sh` via exported `PS1`.
- zsh: zsh cannot read an rc from a pipe, so a private `mktemp -d` ZDOTDIR sources the user's own `~/.zshenv`/`~/.zshrc` then `rc.zsh`; removed on exit.
- PowerShell: `-EncodedCommand` (UTF-16LE base64) to avoid cmd quoting. `cmd` stays the server's default shell.
  Set `SSH_PROMPT_PWSH` (in `hosts.zsh`) to a portable pwsh 7 path on the server to prefer it; unset = built-in powershell.

## Limits
- No root badge across `sudo -i` on zsh/PowerShell/sh hosts (bash hosts have a `sudo` wrapper; root `cd` stays in the current dir).
- `ssh` from one server to another is not wrapped.
- rc files that use bash/zsh features need that shell; `rc.sh` has no `❯` colouring or `sudo` badge.
- MOTD is lost on injected sessions (only last login is re-printed).
- `command ssh host` bypasses everything.

Test: `SSH_PROMPT_TEST_HOST=<alias> zsh test.sh` (read-only, needs the ssh key loaded).

License: MIT.
