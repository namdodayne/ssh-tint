<p align="center">
  <img src="assets/logo.svg" width="96" alt="ssh-tint logo">
</p>

<h1 align="center">ssh-tint</h1>

<p align="center">
  <b>Always know which server you are on.</b><br>
  A colour for every machine you ssh into.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/license-MIT-blue" alt="license">
  <img src="https://img.shields.io/badge/shell-zsh-green" alt="zsh">
</p>

Each machine gets its own terminal colour, and its
prompt shows `[user@host]`, the folder and the git branch. Nothing is installed on the server.

![demo](assets/demo.svg)

- **Colour per machine**: blue for web1, yellow for db1, and so on.
- **Clear prompt**: `[user@host]` in bold colour, folder, git branch, `✗1` after a failed command.
- **Root and admin stand out**: always bold red, with a red `#`.

## Install (1 minute)
```zsh
git clone https://github.com/namdodayne/ssh-tint ~/ssh-tint
cp ~/ssh-tint/hosts.example.zsh ~/ssh-tint/hosts.zsh        # list your servers here
echo 'source ~/ssh-tint/ssh-prompt.zsh' >> ~/.zshrc
```
Open a new terminal and run `ssh web1` (or `tsh ssh web1` with Teleport).

## Tell it about your servers
Edit `hosts.zsh`. The key is the **real hostname**, not the alias. Find it with:
```zsh
ssh -G web1 | awk '/^hostname /{print $2}'
```
```zsh
SSH_PROMPT_BG=(  web1.example.com '#12263a' )   # terminal background
SSH_PROMPT_FG=(  web1.example.com '1;36' )      # label colour: 1;31 red, 1;32 green, 1;33 yellow, 1;36 cyan
SSH_PROMPT_KIND=( web1.example.com bash )       # bash | zsh | ps (Windows PowerShell)
```
A server that is not listed only gets a purple background.

## Teleport (`tsh ssh`)
`tsh ssh` gets the same colour and prompt. The key in `hosts.zsh` is the **node name** as you
type it (`tsh ls` lists them), without `user@`:
```zsh
SSH_PROMPT_BG=(   web1 '#12263a' )
SSH_PROMPT_KIND=( web1 bash )
```
```zsh
tsh ssh web1                 # colour + prompt
tsh ssh root@web1            # colour + prompt
tsh ssh -l root web1 uptime  # colour only, like ssh with flags or a command
tsh ssh env=prod             # label selector: purple background only
```
Every other `tsh` command (`tsh login`, `tsh ls`, `tsh scp`, ...) runs untouched.

## Shells on the server
| Server shell | Prompt | `KIND` in `hosts.zsh` |
|---|---|---|
| bash | full: label, folder, git branch, `✗` on error, red root label after `sudo` | `bash` |
| sh / dash | basic: label, folder, git branch, `✗` on error (used when the server has no bash) | `bash` (falls back by itself) |
| zsh | full | `zsh` |
| PowerShell 5.1 / pwsh 7 | label, folder, git branch, `x` on error, red `ADMIN` label | `ps` |

## Good to know
- Tested in VS Code and Orca terminals.
- Your local shell must be zsh: `ssh` and `tsh` are zsh functions. In bash or fish they run as usual.
- Only plain `ssh <host>` and `tsh ssh <node>` get the prompt. With flags or a command they are only coloured;
  `scp`, `tsh scp`, `command ssh` and `command tsh` run as usual.
- `ssh` from one server to another is not coloured, and `sudo -i` on non-bash servers loses the red root label.

<details>
<summary>How it works</summary>

### How the machine is recognised
`ssh -G <args>` resolves the real hostname from `~/.ssh/config`, so `web`, `user@web`,
`ssh -p 22 web` and a second alias of the same machine all get the same colour.
Tables live in `hosts.zsh` (gitignored; copy `hosts.example.zsh`), keyed by that hostname:
`SSH_PROMPT_BG` (terminal background), `SSH_PROMPT_FG` (bold colour of the `[user@host]`
label, no background) and `SSH_PROMPT_KIND` (shell type: `bash`, `zsh`, `ps`). The FG code is
passed to the server as `RC_FG`. root/admin labels are always bold red, plus a red `#`.
Unknown machine: purple background, no prompt.

`tsh` has no `-G`, so for `tsh ssh` the node is read from the arguments: flags that take a value
(from `tsh ssh --help`, Teleport 18) are skipped, the first other word is the node, and `user@` is dropped.
A label selector (`env=prod`) is not a single machine, so it gets the default background.

Background is set with OSC 11 and reset (OSC 111) on exit, also after Ctrl-C. Only when stdout is a tty.

### How the prompt is injected
Only for `ssh <dest>` or `tsh ssh <dest>` with exactly one argument on a tty; any other form
(flags, remote command, pipes, scripts) runs plain `command ssh "$@"` / `command tsh ssh "$@"`.
`tsh ssh` sends the same payload as `ssh`, with `-t`.
- bash: rc sent base64 inside `sh -c`, read via `bash --rcfile <(...)`. Nothing written. No bash on server, or `SSH_PROMPT_FORCE_SH=1`: `rc.sh` via exported `PS1`.
- zsh: zsh cannot read an rc from a pipe, so a private `mktemp -d` ZDOTDIR sources the user's own `~/.zshenv`/`~/.zshrc` then `rc.zsh`; removed on exit.
- PowerShell: `-EncodedCommand` (UTF-16LE base64) to avoid cmd quoting. `cmd` stays the server's default shell.
  Set `SSH_PROMPT_PWSH` (in `hosts.zsh`) to a portable pwsh 7 path on the server to prefer it; unset = built-in powershell.

### Limits
- No root badge across `sudo -i` on zsh/PowerShell/sh hosts (bash hosts have a `sudo` wrapper; root `cd` stays in the current dir).
- `ssh` from one server to another is not wrapped.
- rc files that use bash/zsh features need that shell; `rc.sh` has no `❯` colouring or `sudo` badge.
- MOTD is lost on injected sessions (only last login is re-printed).
- `command ssh host` bypasses everything.
- Only `tsh ssh ...` is wrapped: a global flag before `ssh` (`tsh --proxy=x ssh web1`) runs as usual.
  `tsh ssh` to Windows (`ps`) nodes is untested.

Test: `SSH_PROMPT_TEST_HOST=<alias> zsh test.sh` (read-only, needs the ssh key loaded).
Offline, with fake `ssh` and `tsh`: `zsh test-offline.sh` or `bash test-offline.sh` (needs python3 for a pty).

License: MIT.

</details>
