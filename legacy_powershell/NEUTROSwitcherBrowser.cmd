@echo off
cd /d "%~dp0"
if "%~1"=="" (
    start "" "%~dp0NEUTROSwitcherBrowser.exe"
) else (
    start "" "%~dp0NEUTROSwitcherBrowser.exe" "%~1"
)
