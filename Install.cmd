@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0setup.ps1"
if errorlevel 1 if not exist "%~dp0setup.ps1" echo Extract the whole zip first, then run Install.cmd again.
echo.
pause
