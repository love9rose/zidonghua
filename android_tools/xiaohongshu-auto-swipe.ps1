param(
    [string]$Serial = "10CDBN0BDF000P3",
    [int]$MinIntervalSeconds = 20,
    [int]$MaxIntervalSeconds = 120,
    [int]$SwipeDurationMs = 180,
    [int]$Count = 0
)

$ErrorActionPreference = "Stop"

$adb = Join-Path $PSScriptRoot "platform-tools\adb.exe"
$swipeScript = Join-Path $PSScriptRoot "auto-swipe-videos.ps1"

if (-not (Test-Path $adb)) {
    Write-Host "adb.exe not found: $adb" -ForegroundColor Red
    exit 1
}

if (-not (Test-Path $swipeScript)) {
    Write-Host "auto-swipe-videos.ps1 not found: $swipeScript" -ForegroundColor Red
    exit 1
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
        $joined = ($focusLines | ForEach-Object { $_.Line }) -join "`n"
        $matches = [regex]::Matches($joined, '([A-Za-z0-9\._]+)/')
        if ($matches.Count -gt 0) {
            return $matches[$matches.Count - 1].Groups[1].Value
        }
    }

    return $null
}

function Assert-ForegroundPackage {
    param(
        [string]$ExpectedPackage,
        [string]$Step
    )

    $package = Get-ForegroundPackage
    Write-Host "$Step -> foreground: $package" -ForegroundColor DarkCyan
    if ($package -ne $ExpectedPackage) {
        throw "Expected foreground package '$ExpectedPackage' before '$Step', got '$package'."
    }
}

$sizeOutput = Invoke-Adb shell wm size
$match = [regex]::Match(($sizeOutput -join "`n"), 'Physical size:\s*(\d+)x(\d+)')
if (-not $match.Success) {
    throw "Could not read device screen size."
}

$width = [int]$match.Groups[1].Value
$height = [int]$match.Groups[2].Value

$discoverTabX = [int]($width * 0.50)
$discoverTabY = [int]($height * 0.07)
$videoTabX = [int]($width * 0.236)
$videoTabY = [int]($height * 0.120)
$firstCardX = [int]($width * 0.250)
$firstCardY = [int]($height * 0.288)

Write-Host "Launching Xiaohongshu..." -ForegroundColor Cyan
Invoke-Adb -Args @("shell", "am", "start", "-W", "-n", "com.xingin.xhs/.index.v2.IndexActivityV2") | Out-Null
Start-Sleep -Seconds 5
Assert-ForegroundPackage -ExpectedPackage "com.xingin.xhs" -Step "Launch Xiaohongshu"

Write-Host "Switching to Discover..." -ForegroundColor Cyan
Invoke-Adb shell input tap $discoverTabX $discoverTabY | Out-Null
Start-Sleep -Milliseconds 900
Assert-ForegroundPackage -ExpectedPackage "com.xingin.xhs" -Step "Tap Discover"

Write-Host "Switching to video tab..." -ForegroundColor Cyan
Invoke-Adb shell input tap $videoTabX $videoTabY | Out-Null
Start-Sleep -Seconds 2
Assert-ForegroundPackage -ExpectedPackage "com.xingin.xhs" -Step "Tap Video Tab"

Write-Host "Opening the first video..." -ForegroundColor Cyan
Invoke-Adb shell input tap $firstCardX $firstCardY | Out-Null
Start-Sleep -Seconds 2
Assert-ForegroundPackage -ExpectedPackage "com.xingin.xhs" -Step "Open First Video"

& $swipeScript `
    -Serial $Serial `
    -MinIntervalSeconds $MinIntervalSeconds `
    -MaxIntervalSeconds $MaxIntervalSeconds `
    -SwipeDurationMs $SwipeDurationMs `
    -Count $Count `
    -ExpectedPackage "com.xingin.xhs" `
    -StopIfPackageChanges
