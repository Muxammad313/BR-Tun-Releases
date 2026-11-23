@echo off
cd /d "%~dp0"
python desktop\launch.py
if errorlevel 1 pause
