@echo off
rem Terminal Jarvis (Claude Code): "jarvis" opens a Jarvis - Claude tab in this window and folder; inside one, starts it here.
if defined TERMINAL_JARVIS goto here
if not defined WT_SESSION goto here
start "" wt.exe -w 0 new-tab -p "{9c41e7b2-3d6a-4f1e-8b25-6a7d0c1f2e3a}" -d "%CD%\."
exit /b 0
:here
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%LOCALAPPDATA%\TerminalJarvis\voice\launch-claude.ps1" %*
