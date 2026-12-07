@echo off
setlocal
echo ====================================================================
echo        NEUTRO Switcher Browser - Generador de Backup con 7-Zip
echo ====================================================================
echo.

set "SEVENZIP=C:\Program Files\7-Zip\7z.exe"
if not exist "%SEVENZIP%" (
    set "SEVENZIP=C:\Program Files (x86)\7-Zip\7z.exe"
)
if not exist "%SEVENZIP%" (
    where 7z.exe >nul 2>&1
    if %ERRORLEVEL% equ 0 (
        set "SEVENZIP=7z.exe"
    ) else (
        echo [!] Error: No se encontro 7-Zip en el sistema.
        echo     Instale 7-Zip en "C:\Program Files\7-Zip" o agreguelo al PATH.
        pause
        exit /b 1
    )
)

set "TIMESTAMP=%DATE:~6,4%%DATE:~3,2%%DATE:~0,2%_%TIME:~0,2%%TIME:~3,2%%TIME:~6,2%"
set "TIMESTAMP=%TIMESTAMP: =0%"
set "BACKUP_FILE=%~dp0..\..\NEUTRO_Switcher_backup_%TIMESTAMP%.7z"

echo [*] Utilizando: "%SEVENZIP%"
echo [*] Destino del archivo de respaldo:
echo     "%BACKUP_FILE%"
echo.

pushd "%~dp0.."
"%SEVENZIP%" a -t7z "%BACKUP_FILE%" . -xr!target -xr!.git -xr!.omp -mx7
set EXIT_CODE=%ERRORLEVEL%
popd

if %EXIT_CODE% equ 0 (
    echo.
    echo [✓] Backup completado exitosamente con 7-Zip.
    echo     Ruta: "%BACKUP_FILE%"
) else (
    echo.
    echo [!] Ocurrio un error al generar el backup (Codigo: %EXIT_CODE%).
)

echo.
pause
exit /b %EXIT_CODE%
