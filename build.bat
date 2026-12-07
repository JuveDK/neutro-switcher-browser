@echo off
setlocal
echo ====================================================================
echo        COMPILADOR NATIVO FASM - NEUTRO SWITCHER BROWSER v2.0
echo ====================================================================
echo.

set "FASM_PATH=C:\Program Files (x86)\SASM\FASM\fasm.exe"

if not exist "%FASM_PATH%" (
    echo [!] Error: No se encontro FASM en: %FASM_PATH%
    pause
    exit /b 1
)

echo [*] Ensamblando neutro_switcher.asm...
"%FASM_PATH%" "%~dp0src\neutro_switcher.asm" "%~dp0bin\neutro-switcher.exe"

if %ERRORLEVEL% equ 0 (
    echo.
    echo [✓] Compilacion completada con exito: bin\neutro-switcher.exe
) else (
    echo.
    echo [!] Error durante el ensamblado.
)

echo.
pause
