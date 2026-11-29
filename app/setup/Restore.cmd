@echo off
setlocal
set "PSModulePath=%SystemRoot%\System32\WindowsPowerShell\v1.0\Modules"
set "SORVELUNE_PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "SORVELUNE_PS=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
"%SORVELUNE_PS%" -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0Setup.ps1" -Action Restore
set "SORVELUNE_CODE=%ERRORLEVEL%"
pause
exit /b %SORVELUNE_CODE%
