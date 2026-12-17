# Install task-loop into ~/.claude (Windows PowerShell).
param([switch]$Uninstall)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$dest = Join-Path $HOME '.claude'

if ($Uninstall) {
  $skill = Join-Path $dest 'skills\task-loop'
  $agent = Join-Path $dest 'agents\task-loop-reviewer.md'
  if (Test-Path $skill) { Remove-Item -Recurse -Force $skill }
  if (Test-Path $agent) { Remove-Item -Force $agent }
  Write-Host "Removed task-loop from $dest. Restart Claude Code."
  exit 0
}

New-Item -ItemType Directory -Force -Path (Join-Path $dest 'skills') | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $dest 'agents') | Out-Null

$skillDest = Join-Path $dest 'skills\task-loop'
if (Test-Path $skillDest) { Remove-Item -Recurse -Force $skillDest }
Copy-Item -Recurse (Join-Path $here 'skills\task-loop') $skillDest
Copy-Item -Force (Join-Path $here 'agents\task-loop-reviewer.md') (Join-Path $dest 'agents\task-loop-reviewer.md')

# The guard must be LF-only: with CRLF, sh exits 2 and the hook blocks every command.
# (A git checkout with core.autocrlf=true would otherwise convert it.)
$guard = Join-Path $skillDest 'scripts\guard-git.sh'
$text = [IO.File]::ReadAllText($guard) -replace "`r`n", "`n"
[IO.File]::WriteAllText($guard, $text, (New-Object System.Text.UTF8Encoding($false)))

Write-Host "Installed:"
Write-Host "  $skillDest"
Write-Host "  $(Join-Path $dest 'agents\task-loop-reviewer.md')"

# Find dual-review: copied skill, --as-code-review takeover, or plugin install.
$candidates = @(
  (Join-Path $dest 'skills\dual-review\SKILL.md'),
  (Join-Path $dest 'skills\code-review\SKILL.md')
)
$pluginDir = Join-Path $dest 'plugins'
if (Test-Path $pluginDir) {
  $candidates += Get-ChildItem -Path $pluginDir -Recurse -Filter 'SKILL.md' -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -like '*dual-review*' } | ForEach-Object { $_.FullName }
}
$found = $false
$usable = $false
foreach ($f in $candidates) {
  if ((Test-Path $f) -and (Select-String -Path $f -Pattern 'Mode: DISCOVER' -SimpleMatch -Quiet)) {
    $found = $true
    if (-not (Select-String -Path $f -Pattern '^disable-model-invocation: true' -Quiet)) { $usable = $true }
  }
}
if (-not $found) {
  Write-Warning "dual-review not found (skill, --as-code-review, or plugin). task-loop needs it."
} elseif (-not $usable) {
  Write-Warning "Your dual-review has 'disable-model-invocation: true', so task-loop can't run it. Update dual-review."
}
if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
  Write-Warning "gh (GitHub CLI) not found. PR and issue intake will not work until it is installed and authenticated."
}
if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
  Write-Warning "git not found. The commit guard hook runs through Git Bash (Git for Windows)."
}
Write-Host "Restart Claude Code, then run: /task-loop pr <number>"
