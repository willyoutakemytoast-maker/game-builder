@echo off
title AI Manager
cd /d "%~dp0"
where py >nul 2>nul
if not errorlevel 1 (
  py -3 manager.py
  goto end
)
python --version >nul 2>nul
if not errorlevel 1 (
  python manager.py
  goto end
)
echo Python is needed to run AI Manager.
echo Get it free from https://www.python.org/downloads/ then open this file again.
:end
pause
