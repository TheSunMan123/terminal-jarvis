# Terminal Jarvis: what the "Jarvis - Claude" Terminal profile runs. Starts the HUD helper (status readout +
# push-to-talk), greets you, then runs Claude Code in this tab with the Jarvis persona and voice hook.
# Nothing global changes: the persona and the Stop hook load only through this launcher's flags.
$Dir = Join-Path $env:LOCALAPPDATA "TerminalJarvis"
Start-Process powershell.exe -WindowStyle Hidden -ArgumentList @("-NoProfile", "-WindowStyle", "Hidden", "-ExecutionPolicy", "Bypass", "-File", "`"$(Join-Path $Dir 'voice\jarvis-hud.ps1')`"", "-Agent", "claude")

try {
  $state = Get-Content (Join-Path $Dir "state.json") -Raw | ConvertFrom-Json
  $stamp = Join-Path $Dir "last-greeting.txt"
  $due = -not (Test-Path $stamp) -or (((Get-Date) - (Get-Item $stamp).LastWriteTime).TotalSeconds -ge 60)
  if ($due) {
    Set-Content -Path $stamp -Value (Get-Date).ToString("s")
    $hr = (Get-Date).Hour
    $part = if ($hr -ge 5 -and $hr -lt 12) { "morning" } elseif ($hr -ge 12 -and $hr -lt 17) { "afternoon" } else { "evening" }
    $addr = if ($state.address) { $state.address } else { "sir" }
    $line = "Good $part, $addr. Welcome back. All systems are online."
    $name = (([string]$state.assistant).ToUpper().Replace(" ", "").ToCharArray() -join ".") + "."
    Write-Host ""
    Write-Host ("   " + [char]0x25C6 + " " + $name) -ForegroundColor Cyan -NoNewline
    Write-Host ("   " + [char]0x00B7 + "   NEURAL LINK ACTIVE   " + [char]0x00B7 + "   CLAUDE CHANNEL") -ForegroundColor DarkYellow
    Write-Host ("   " + $line) -ForegroundColor White
    Write-Host ""
    if ($state.voice -and $state.voice -ne "none" -and -not $state.voice_muted) {
      $say = Join-Path $Dir ("say-{0}.txt" -f [guid]::NewGuid().ToString("N").Substring(0, 8))
      [IO.File]::WriteAllText($say, $line, (New-Object System.Text.UTF8Encoding($false)))
      Start-Process powershell.exe -WindowStyle Hidden -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$(Join-Path $Dir 'voice\speak-worker.ps1')`"", "`"$say`"")
    }
    Start-Sleep -Milliseconds 1600
  }
} catch { }

$env:TERMINAL_JARVIS = "1"
$claude = $null
try { $claude = (Get-Content (Join-Path $Dir "state.json") -Raw | ConvertFrom-Json).claude_exe } catch { }
if (-not $claude -or -not (Test-Path $claude)) { $claude = Join-Path $env:USERPROFILE ".local\bin\claude.exe" }
if (-not (Test-Path $claude)) { $claude = "claude" }
& $claude --settings (Join-Path $Dir "claude-settings.json") --append-system-prompt-file (Join-Path $Dir "persona-claude.md") @args
