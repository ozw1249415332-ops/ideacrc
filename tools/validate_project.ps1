$ErrorActionPreference = 'Stop'
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$godotConsole = Join-Path $scriptDir 'godot_4.7.2\Godot_v4.7.2-stable_win64_console.exe'
$projectDir = Resolve-Path (Join-Path $scriptDir '..\project')

if (-not (Test-Path $godotConsole)) {
    Write-Error "Godot console executable not found at: $godotConsole"
    exit 1
}

Write-Host "[1/2] Running Godot headless import..."
& $godotConsole --headless --path $projectDir --import
if ($LASTEXITCODE -ne 0) {
    Write-Error "Godot import failed with exit code $LASTEXITCODE"
    exit $LASTEXITCODE
}

Write-Host "[2/2] Running Godot headless smoke test (5 frames)..."
& $godotConsole --headless --path $projectDir --quit-after 5
if ($LASTEXITCODE -ne 0) {
    Write-Error "Godot smoke test failed with exit code $LASTEXITCODE"
    exit $LASTEXITCODE
}

Write-Host "[OK] Project validation passed."
