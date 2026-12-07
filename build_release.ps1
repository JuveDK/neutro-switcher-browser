# Build & Deploy Script for NEUTRO Switcher Browser
Write-Host "Compilando en modo Release..." -ForegroundColor Cyan
cargo build --release

if ($LASTEXITCODE -eq 0) {
    # Detect target binary path (supports default target/ as well as custom CARGO_TARGET_DIR)
    $candidatePaths = @(
        "target\release\neutro-switcher-browser.exe",
        "$env:CARGO_TARGET_DIR\release\neutro-switcher-browser.exe",
        "D:\RustBuildCache\target\release\neutro-switcher-browser.exe"
    )

    $sourceExe = $null
    foreach ($p in $candidatePaths) {
        if ($p -and (Test-Path $p)) {
            $sourceExe = $p
            break
        }
    }

    if (-not $sourceExe) {
        Write-Host "No se encontró el ejecutable generado en ninguna de las rutas target conocidas." -ForegroundColor Red
        exit 1
    }

    if (-not (Test-Path "bin")) {
        New-Item -ItemType Directory -Path "bin" -Force | Out-Null
    }

    Write-Host "Copiando binario desde $sourceExe a bin\..." -ForegroundColor Green
    Copy-Item $sourceExe "bin\neutro-switcher-browser.exe" -Force
    if (Test-Path "logo.ico") { Copy-Item "logo.ico" "bin\logo.ico" -Force }
    if (Test-Path "logo.png") { Copy-Item "logo.png" "bin\logo.png" -Force }

    Write-Host "Inyectando icono PE (RT_GROUP_ICON & RT_ICON)..." -ForegroundColor Cyan
    $pyCmd = Get-Command "python" -ErrorAction SilentlyContinue
    if (-not $pyCmd) {
        $pyCmd = Get-Command "py" -ErrorAction SilentlyContinue
    }

    if ($pyCmd -and (Test-Path "inject_icon.py")) {
        & $pyCmd.Source "inject_icon.py" "bin\neutro-switcher-browser.exe" "logo.ico"
    } else {
        Write-Host "Python no disponible para inject_icon.py; el recurso del icono ya fue incrustado por embed-resource." -ForegroundColor Yellow
    }

    Write-Host "¡Despliegue completado con éxito en bin\neutro-switcher-browser.exe!" -ForegroundColor Green
} else {
    Write-Host "Error en la compilación." -ForegroundColor Red
    exit $LASTEXITCODE
}
