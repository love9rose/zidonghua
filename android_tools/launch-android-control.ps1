param(
    [string]$Serial
)

$ErrorActionPreference = "Stop"

$adb = Join-Path $PSScriptRoot "platform-tools\\adb.exe"
$scrcpy = Join-Path $PSScriptRoot "scrcpy\\scrcpy.exe"

if (-not (Test-Path $adb)) {
    Write-Host "adb.exe not found: $adb" -ForegroundColor Red
    exit 1
}

if (-not (Test-Path $scrcpy)) {
    Write-Host "scrcpy.exe not found: $scrcpy" -ForegroundColor Red
    exit 1
}

$env:Path = (Join-Path $PSScriptRoot "platform-tools") + ";" + (Join-Path $PSScriptRoot "scrcpy") + ";" + $env:Path

Write-Host "Starting adb server..." -ForegroundColor Cyan
& $adb start-server | Out-Null

$raw = & $adb devices
$devices = @()
foreach ($line in ($raw | Select-Object -Skip 1)) {
    if ($line -match "^(\S+)\s+device$") {
        $devices += $Matches[1]
    }
}

if (-not $devices) {
    Write-Host ""
    Write-Host "No authorized Android device detected." -ForegroundColor Yellow
    Write-Host "Check these items on the phone side:" -ForegroundColor Yellow
    Write-Host "1. Enable Developer options and USB debugging"
    Write-Host "2. Connect by USB"
    Write-Host "3. Accept the 'Allow USB debugging' prompt on the phone"
    Write-Host ""
    Write-Host "Then rerun this script." -ForegroundColor Yellow
    exit 1
}

if (-not $Serial -and $devices.Count -gt 1) {
    Write-Host ""
    Write-Host "Multiple devices detected. Pick one with -Serial." -ForegroundColor Yellow
    foreach ($device in $devices) {
        Write-Host " - $device"
    }
    Write-Host ""
    Write-Host "Example:" -ForegroundColor Yellow
    Write-Host "powershell -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Serial $($devices[0])"
    exit 1
}

$scrcpyArgs = @("--video-bit-rate=8M", "--max-size=1920")
if ($Serial) {
    $scrcpyArgs = @("-s", $Serial) + $scrcpyArgs
}

Write-Host ""
Write-Host "Launching scrcpy..." -ForegroundColor Green
& $scrcpy @scrcpyArgs
