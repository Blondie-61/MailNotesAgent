@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Scripts\BuildAgent.ps1" %*
exit /b %errorlevel%
