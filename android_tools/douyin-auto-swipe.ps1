param(
    [string]$Serial = "10CDBN0BDF000P3",
    [int]$MinIntervalSeconds = 20,
    [int]$MaxIntervalSeconds = 120,
    [int]$SwipeDurationMs = 180,
    [int]$Count = 0
)

$ErrorActionPreference = "Stop"

$scriptPath = Join-Path $PSScriptRoot "auto-swipe-videos.ps1"
if (-not (Test-Path $scriptPath)) {
    Write-Host "auto-swipe-videos.ps1 not found: $scriptPath" -ForegroundColor Red
    exit 1
}

& $scriptPath `
    -Serial $Serial `
    -MinIntervalSeconds $MinIntervalSeconds `
    -MaxIntervalSeconds $MaxIntervalSeconds `
    -SwipeDurationMs $SwipeDurationMs `
    -Count $Count `
    -ExpectedPackage "com.ss.android.ugc.aweme" `
    -LaunchActivity "com.ss.android.ugc.aweme/.splash.SplashActivity" `
    -LaunchWaitSeconds 7 `
    -StopIfPackageChanges
