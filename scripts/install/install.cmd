@echo off
setlocal
if "%~1"=="" (
    echo Usage: install.cmd install both, install.cmd install codex, install.cmd restore windows, or install.cmd verify
    exit /b 64
)
set "PSModulePath=%SystemRoot%\System32\WindowsPowerShell\v1.0\Modules"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "%~dp0install.ps1" %*
exit /b %errorlevel%
