$ErrorActionPreference = "Stop"
$server = Split-Path -Parent $MyInvocation.MyCommand.Path
Push-Location $server
try {
    python -m pytest tests
} finally {
    Pop-Location
}
