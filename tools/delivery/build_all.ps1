# Genera el paquete combinado de Solzen Delta (PC + Android).
$ErrorActionPreference = "Stop"
$root = Resolve-Path (Join-Path $PSScriptRoot "..\..")
$version = "0.4.0"
$out = Join-Path $root "dist\SolzenDelta-v$version"
$serverSource = Join-Path $root "dist\SolzenDelta-PC\servidor"
$webSource = Join-Path $root "app\build\web"
$apkSource = Join-Path $root "app\build\app\outputs\flutter-apk\app-release.apk"
$apkName = "Solzen-$version.apk"
$zip = Join-Path $root "dist\SolzenDelta-v$version.zip"

if (-not (Test-Path $webSource)) {
    throw "Falta app\build\web. Ejecuta flutter build web --release."
}
if (-not (Test-Path $apkSource)) {
    throw "Falta el APK. Ejecuta flutter build apk --release."
}
if (-not (Test-Path (Join-Path $serverSource "python\python.exe"))) {
    throw "Falta el servidor portable en dist\SolzenDelta-PC\servidor."
}

Remove-Item -Recurse -Force $out -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force -Path (Join-Path $out "servidor") | Out-Null

# Runtime portable: Python, PostgreSQL, configuración y datos base.
foreach ($item in @(
    "python",
    "vendor",
    "app",
    "database",
    "run_server.py",
    "run_server.bat",
    "config.example.json",
    "requirements.txt",
    "README.md"
)) {
    Copy-Item (Join-Path $serverSource $item) (Join-Path $out "servidor\$item") -Recurse -Force
}

# Código de servidor, esquema y web más recientes.
Copy-Item (Join-Path $root "tools\server\app") (Join-Path $out "servidor\app") -Recurse -Force
Copy-Item (Join-Path $root "tools\server\run_server.py") (Join-Path $out "servidor\run_server.py") -Force
Copy-Item (Join-Path $root "tools\server\README.md") (Join-Path $out "servidor\README.md") -Force
Copy-Item (Join-Path $root "tools\server\config.example.json") (Join-Path $out "servidor\config.example.json") -Force
Copy-Item (Join-Path $root "database") (Join-Path $out "servidor\database") -Recurse -Force
Copy-Item $webSource (Join-Path $out "servidor\web") -Recurse -Force

Copy-Item $apkSource (Join-Path $out $apkName) -Force
Copy-Item (Join-Path $root "tools\delivery\run_solzen.bat") (Join-Path $out "run_solzen.bat") -Force
Copy-Item (Join-Path $root "tools\delivery\run_pc.bat") (Join-Path $out "run_pc.bat") -Force
Copy-Item (Join-Path $root "tools\delivery\run_pc.ps1") (Join-Path $out "run_pc.ps1") -Force
Copy-Item (Join-Path $root "tools\delivery\run_android.bat") (Join-Path $out "run_android.bat") -Force
Copy-Item (Join-Path $root "tools\delivery\run_android.ps1") (Join-Path $out "run_android.ps1") -Force
Copy-Item (Join-Path $root "tools\delivery\LEEME_ALL.txt") (Join-Path $out "LEEME.txt") -Force

Remove-Item $zip -Force -ErrorAction SilentlyContinue
Compress-Archive -Path (Join-Path $out "*") -DestinationPath $zip -CompressionLevel Optimal

Write-Host "Listo: $zip"
Get-Item $zip | Select-Object FullName, Length
