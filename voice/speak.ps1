# Terminal Jarvis voice - Codex "Stop" hook. Codex pipes the finished turn as JSON on stdin; this picks the
# reply's opening paragraph and hands it to speak-worker.ps1 in the background, so Codex never waits on audio.
$ErrorActionPreference = "SilentlyContinue"
$Dir = Join-Path $env:LOCALAPPDATA "TerminalJarvis"
try { $state = Get-Content (Join-Path $Dir "state.json") -Raw | ConvertFrom-Json } catch { exit 0 }
if (-not $state.voice -or $state.voice -eq "none" -or $state.voice_muted) { exit 0 }
$raw = [Console]::In.ReadToEnd()
try { $j = $raw | ConvertFrom-Json } catch { exit 0 }
if ($j.stop_hook_active) { exit 0 }
$msg = [string]$j.last_assistant_message
# Claude Code: no last_assistant_message, read the newest assistant text from the session transcript
if ([string]::IsNullOrWhiteSpace($msg) -and $j.transcript_path -and (Test-Path $j.transcript_path)) {
  for ($try = 0; $try -lt 4 -and [string]::IsNullOrWhiteSpace($msg); $try++) {
    if ($try -gt 0) { Start-Sleep -Milliseconds 250 }   # the final line may still be landing on disk
    $lines = Get-Content -Path $j.transcript_path -Tail 60 -Encoding UTF8
    for ($i = $lines.Count - 1; $i -ge 0; $i--) {
      $l = $lines[$i]
      if ($l -notmatch '"(assistant|user)"') { continue }
      try { $e = $l | ConvertFrom-Json } catch { continue }
      if ($e.type -eq "user" -and $e.message.content -is [string] -and -not $e.isMeta) { break }   # the prompt that started this turn
      if ($e.type -ne "assistant") { continue }
      $txt = @($e.message.content | Where-Object { $_.type -eq "text" } | ForEach-Object { $_.text }) -join "`n`n"
      if (-not [string]::IsNullOrWhiteSpace($txt)) { $msg = $txt; break }
    }
  }
}
if ([string]::IsNullOrWhiteSpace($msg)) { exit 0 }

# opening paragraph that is prose (skip code blocks, tables, headings), markdown stripped
$text = ""
foreach ($p in [regex]::Split($msg.Trim(), '\r?\n\s*\r?\n')) {
  $t = $p.Trim()
  if (-not $t -or $t.StartsWith('```') -or $t.StartsWith('|') -or $t.StartsWith('#')) { continue }
  $text = $t; break
}
if (-not $text) { exit 0 }
$text = [regex]::Replace($text, '\[([^\]]+)\]\([^)]+\)', '$1')          # links -> their text
$text = [regex]::Replace($text, '`([^`]+)`', '$1')                       # inline code
$text = $text -replace '[*_#>]', '' -replace '\s+', ' '
if ($text.Length -gt 420) {
  $cut = $text.Substring(0, 420); $end = [Math]::Max($cut.LastIndexOf('. '), [Math]::Max($cut.LastIndexOf('? '), $cut.LastIndexOf('! ')))
  $text = if ($end -gt 120) { $cut.Substring(0, $end + 1) } else { $cut }
}

# a new reply interrupts the previous one
$pidFile = Join-Path $Dir "speaking.pid"
if (Test-Path $pidFile) { $old = Get-Content $pidFile; if ($old) { Stop-Process -Id ([int]$old) -Force -ErrorAction SilentlyContinue } }
$sayFile = Join-Path $Dir ("say-{0}.txt" -f [guid]::NewGuid().ToString("N").Substring(0, 8))
[IO.File]::WriteAllText($sayFile, $text, (New-Object System.Text.UTF8Encoding($false)))
$p = Start-Process powershell.exe -WindowStyle Hidden -PassThru -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$(Join-Path $Dir 'voice\speak-worker.ps1')`"", "`"$sayFile`"")
Set-Content -Path $pidFile -Value $p.Id
exit 0
