@echo off
rem ===========================================================
rem  NEUTRO Switcher Browser v2.0 — Launcher
rem  Abre la TUI en una ventana de consola interactiva dedicada
rem ===========================================================
set "EXE=%~dp0bin\neutro-switcher-browser.exe"
if not exist "%EXE%" (
    set "EXE=%~dp0bin\neutro-switcher.exe"
)
if not exist "%EXE%" if defined CARGO_TARGET_DIR (
    set "EXE=%CARGO_TARGET_DIR%\release\neutro-switcher-browser.exe"
)
if not exist "%EXE%" (
    set "EXE=%~dp0target\release\neutro-switcher-browser.exe"
)

if "%~1"=="" (
    start "NEUTRO Switcher Browser" "%EXE%"
) else (
    start "NEUTRO Switcher Browser" "%EXE%" %*
)
