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

$featuredTabX = [int]($width * 0.287)
$featuredTabY = [int]($height * 0.965)

Write-Host "Launching Kuaishou..." -ForegroundColor Cyan
Invoke-Adb -Args @("shell", "am", "start", "-W", "-n", "com.smile.gifmaker/com.yxcorp.gifshow.HomeActivity") | Out-Null
Start-Sleep -Seconds 5
Assert-ForegroundPackage -ExpectedPackage "com.smile.gifmaker" -Step "Launch Kuaishou"

Write-Host "Switching to featured feed..." -ForegroundColor Cyan
Invoke-Adb shell input tap $featuredTabX $featuredTabY | Out-Null
Start-Sleep -Seconds 2
Assert-ForegroundPackage -ExpectedPackage "com.smile.gifmaker" -Step "Tap Featured"

& $swipeScript `
    -Serial $Serial `
    -MinIntervalSeconds $MinIntervalSeconds `
    -MaxIntervalSeconds $MaxIntervalSeconds `
    -SwipeDurationMs $SwipeDurationMs `
    -Count $Count `
    -ExpectedPackage "com.smile.gifmaker" `
    -StopIfPackageChanges
