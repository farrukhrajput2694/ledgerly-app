@echo off
cd /d "%~dp0"
echo Starting Ledgerly...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0serve.ps1" -Port 8000
pause
