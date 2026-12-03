$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$serverDir = Join-Path $root "servidor"
$bat = Join-Path $serverDir "run_server.bat"

Write-Host "Solzen Delta - iniciando para PC..." -ForegroundColor Cyan

$running = $false
try {
    Invoke-RestMethod "http://127.0.0.1:8000/api/health" -TimeoutSec 2 | Out-Null
    $running = $true
    Write-Host "Ya hay un servidor Solzen activo en el puerto 8000."
} catch {
    $running = $false
}

if (-not $running) {
    if (-not (Test-Path $bat)) {
        throw "No se encontró servidor\run_server.bat."
    }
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
    if (-not $ok) {
        throw "La API no respondió. Revisa la ventana del servidor."
    }
}

Start-Process "http://127.0.0.1:8000/"
Write-Host ""
Write-Host "Solzen Delta PC abierto en el navegador." -ForegroundColor Green
Write-Host "  1. Elige un perfil demo o crea el tuyo."
Write-Host "  2. Estudiante -> unirse con SABD-2026-D2."
Write-Host "  3. Docente -> crear materia o abrir la demo."
Write-Host ""
Write-Host "El servidor sigue activo en la ventana aparte. Ciérrala para detenerlo."
