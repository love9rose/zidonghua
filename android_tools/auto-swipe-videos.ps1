param(
    [string]$Serial = "10CDBN0BDF000P3",
    [int]$MinIntervalSeconds = 6,
    [int]$MaxIntervalSeconds = 10,
    [int]$SwipeDurationMs = 180,
    [int]$Count = 0,
    [string]$ExpectedPackage,
    [string]$LaunchActivity,
    [int]$LaunchWaitSeconds = 6,
    [switch]$StopIfPackageChanges
)

$ErrorActionPreference = "Stop"

$adb = Join-Path $PSScriptRoot "platform-tools\adb.exe"
if (-not (Test-Path $adb)) {
    Write-Host "adb.exe not found: $adb" -ForegroundColor Red
    exit 1
}

if ($MinIntervalSeconds -lt 1) {
    throw "MinIntervalSeconds must be >= 1."
}

if ($MaxIntervalSeconds -lt $MinIntervalSeconds) {
    throw "MaxIntervalSeconds must be >= MinIntervalSeconds."
}

function Invoke-Adb {
    param(
        [Parameter(ValueFromRemainingArguments = $true)]
        [string[]]$Args
    )

    & $adb -s $Serial @Args
}

function Get-ForegroundPackage {
    $windowDump = Invoke-Adb shell dumpsys window
    $focusLines = $windowDump | Select-String -Pattern 'mCurrentFocus=|mFocusedApp='
    if ($focusLines) {
        $focusJoined = ($focusLines | ForEach-Object { $_.Line }) -join "`n"
        $focusMatches = [regex]::Matches($focusJoined, '([A-Za-z0-9\._]+)/')
        if ($focusMatches.Count -gt 0) {
            return $focusMatches[$focusMatches.Count - 1].Groups[1].Value
        }
    }

    $activityDump = Invoke-Adb shell dumpsys activity top
    $activityJoined = $activityDump -join "`n"
    $activityMatches = [regex]::Matches($activityJoined, 'ACTIVITY\s+([A-Za-z0-9\._]+)/')
    if ($activityMatches.Count -gt 0) {
        return $activityMatches[$activityMatches.Count - 1].Groups[1].Value
    }

    return $null
}

$devices = & $adb devices
if (-not ($devices | Select-String -SimpleMatch "$Serial`tdevice")) {
    Write-Host "Device $Serial is not in 'device' state." -ForegroundColor Yellow
    Write-Host "Run adb devices and confirm the phone is connected and authorized." -ForegroundColor Yellow
    exit 1
}

$sizeOutput = Invoke-Adb shell wm size
$match = [regex]::Match(($sizeOutput -join "`n"), 'Physical size:\s*(\d+)x(\d+)')
if (-not $match.Success) {
    throw "Could not read device screen size."
}

$width = [int]$match.Groups[1].Value
$height = [int]$match.Groups[2].Value

$x = [int]($width * 0.50)
$startY = [int]($height * 0.78)
$endY = [int]($height * 0.24)

if ($LaunchActivity) {
    Write-Host "Launching: $LaunchActivity" -ForegroundColor Cyan
    Invoke-Adb -Args @("shell", "am", "start", "-W", "-n", $LaunchActivity) | Out-Null
    Start-Sleep -Seconds $LaunchWaitSeconds
}

$initialPackage = Get-ForegroundPackage
if ($ExpectedPackage) {
    Write-Host "Foreground package: $initialPackage" -ForegroundColor Cyan
    if ($initialPackage -ne $ExpectedPackage) {
        Write-Host "Expected package '$ExpectedPackage' is not in foreground." -ForegroundColor Yellow
        Write-Host "Open the target app and leave it on the video feed, then rerun the script." -ForegroundColor Yellow
        exit 1
    }
}

$script:Iteration = 0
Write-Host "Connected device: $Serial" -ForegroundColor Cyan
Write-Host "Screen size: ${width}x${height}" -ForegroundColor Cyan
Write-Host "Swipe path: ($x,$startY) -> ($x,$endY), duration ${SwipeDurationMs}ms" -ForegroundColor Cyan
Write-Host "Interval: ${MinIntervalSeconds}-${MaxIntervalSeconds}s" -ForegroundColor Cyan
Write-Host "Press Ctrl+C to stop." -ForegroundColor Yellow
Write-Host ""

try {
    while ($true) {
        if ($ExpectedPackage -and $StopIfPackageChanges) {
            $currentPackage = Get-ForegroundPackage
            if ($currentPackage -ne $ExpectedPackage) {
                Write-Host ""
                Write-Host "Foreground package changed to '$currentPackage'. Stopping." -ForegroundColor Yellow
                break
            }
        }

        $script:Iteration++
        $offsetX = Get-Random -Minimum -24 -Maximum 25
        $offsetStartY = Get-Random -Minimum -36 -Maximum 25
        $offsetEndY = Get-Random -Minimum -25 -Maximum 37
        $randDuration = Get-Random -Minimum ([Math]::Max(120, $SwipeDurationMs - 40)) -Maximum ($SwipeDurationMs + 81)

        $swipeX = $x + $offsetX
        $swipeStartY = $startY + $offsetStartY
        $swipeEndY = $endY + $offsetEndY

        $now = Get-Date -Format "HH:mm:ss"
        Write-Host "[$now] Swipe #$script:Iteration" -ForegroundColor Green
        Invoke-Adb shell input swipe $swipeX $swipeStartY $swipeX $swipeEndY $randDuration | Out-Null

        if ($Count -gt 0 -and $script:Iteration -ge $Count) {
            break
        }

        $sleepSeconds = Get-Random -Minimum $MinIntervalSeconds -Maximum ($MaxIntervalSeconds + 1)
        Start-Sleep -Seconds $sleepSeconds
    }
}
catch {
    Write-Host ""
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
