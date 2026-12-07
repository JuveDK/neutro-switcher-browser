@echo off
setlocal
echo ====================================================================
echo        NEUTRO Switcher Browser - Compilador Dual (Rust + FASM)
echo ====================================================================
echo.

set "PROJ_ROOT=%~dp0.."
cd /d "%PROJ_ROOT%"

echo [*] Paso 1: Compilando binario Rust Release (TUI interactiva)...
powershell.exe -ExecutionPolicy Bypass -File "%PROJ_ROOT%\build_release.ps1"
if %ERRORLEVEL% neq 0 (
    echo [!] Advertencia: Fallo la compilacion de la version Rust.
)

echo.
echo [*] Paso 2: Compilando binario FASM x86 (Version ASM pura)...
set "FASM_PATH=C:\Program Files (x86)\SASM\FASM\fasm.exe"
if exist "%FASM_PATH%" (
    "%FASM_PATH%" "%PROJ_ROOT%\src\neutro_switcher.asm" "%PROJ_ROOT%\bin\neutro-switcher.exe"
    if %ERRORLEVEL% equ 0 (
        echo [✓] Ensamblado FASM exitoso: bin\neutro-switcher.exe
    ) else (
        echo [!] Error ensamblando con FASM.
    )
) else (
    echo [!] FASM no encontrado en %FASM_PATH%, omitiendo ensamblado FASM.
)

echo.
echo ====================================================================
echo                   Estado del directorio bin/
echo ====================================================================
dir "%PROJ_ROOT%\bin\*.exe"
echo.
pause
