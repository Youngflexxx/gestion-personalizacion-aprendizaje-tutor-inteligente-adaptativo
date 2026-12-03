$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$serverDir = Join-Path $root "servidor"
$apk = Join-Path $root "Solzen-0.4.0.apk"
$bat = Join-Path $serverDir "run_server.bat"

Write-Host "Solzen Delta - modo Android..." -ForegroundColor Cyan

$running = $false
try {
    Invoke-RestMethod "http://127.0.0.1:8000/api/health" -TimeoutSec 2 | Out-Null
    $running = $true
    Write-Host "Ya hay un servidor Solzen activo en el puerto 8000."
} catch {
    $running = $false
}

if (-not $running) {
    Start-Process -FilePath $bat -WorkingDirectory $serverDir
    Write-Host "Esperando la API en http://127.0.0.1:8000 ..."
    $ok = $false
    for ($i = 0; $i -lt 120; $i++) {
        try {
            Invoke-RestMethod "http://127.0.0.1:8000/api/health" -TimeoutSec 2 | Out-Null
            $ok = $true
            break
        } catch {
            Start-Sleep -Seconds 2
        }
    }
    if (-not $ok) { throw "La API no respondió. Revisa la ventana del servidor." }
}

Write-Host "Conectando el teléfono por ADB..."
adb reverse tcp:8000 tcp:8000 | Out-Null
if (Test-Path $apk) {
    adb install -r $apk
    adb shell monkey -p ve.edu.sabd.solzen -c android.intent.category.LAUNCHER 1 | Out-Null
} else {
    Write-Warning "No se encontró $apk."
}

Write-Host ""
Write-Host "Listo en Android. Abre Solzen y únete con SABD-2026-D2." -ForegroundColor Green
