@echo off
cd /d "%~dp0"
python desktop\stop.py
if errorlevel 1 pause
