# Injected PowerShell prompt for Windows hosts (sent as -EncodedCommand, nothing written to the server).
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$script:E = [char]27
$script:IsAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrator')
$script:HasGit = $null -ne (Get-Command git -ErrorAction SilentlyContinue)

function prompt {
  $ok = $?                      # must be first
  $e = $script:E
  $h = $env:COMPUTERNAME
  if ($script:IsAdmin) { $badge = "$e[1;31m[ADMIN@$h]$e[0m" }
  else { $fg = if ($env:RC_FG) { $env:RC_FG } else { '1;36' }; $badge = "$e[${fg}m[$env:USERNAME@$h]$e[0m" }
  $git = ''
  if ($script:HasGit) {
    $b = git symbolic-ref --short HEAD 2>$null
    if ($b) { $git = " $e[35m$b$e[0m" }
  }
  $err = ''; $mark = "$e[32m>$e[0m"
  if (-not $ok) { $err = " $e[31mx$e[0m"; $mark = "$e[31m>$e[0m" }
  if ($script:IsAdmin) { $mark = "$e[1;31m#$e[0m" }
  "$badge $e[34m$($PWD.Path)$e[0m$git$err`n$mark "
}
