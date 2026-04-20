param(
    [string]$Serial = "10CDBN0BDF000P3",
    [int]$MinWatchSeconds = 4,
    [int]$MaxWatchSeconds = 10,
    [int]$MinCardsPerScreen = 2,
    [int]$MaxCardsPerScreen = 3,
    [int]$RefreshCycleScreens = 5,
    [int]$MaxFeedScreens = 0
)

$ErrorActionPreference = "Stop"

$adb = Join-Path $PSScriptRoot "platform-tools\adb.exe"
if (-not (Test-Path $adb)) {
    Write-Host "adb.exe not found: $adb" -ForegroundColor Red
    exit 1
}

if ($MinWatchSeconds -lt 1) {
    throw "MinWatchSeconds must be >= 1."
}

if ($MaxWatchSeconds -lt $MinWatchSeconds) {
    throw "MaxWatchSeconds must be >= MinWatchSeconds."
}

if ($MinCardsPerScreen -lt 1) {
    throw "MinCardsPerScreen must be >= 1."
}

if ($MaxCardsPerScreen -lt $MinCardsPerScreen) {
    throw "MaxCardsPerScreen must be >= MinCardsPerScreen."
}

if ($RefreshCycleScreens -lt 1) {
    throw "RefreshCycleScreens must be >= 1."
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

function Invoke-Tap {
    param(
        [int]$X,
        [int]$Y
    )

    Invoke-Adb shell input tap $X $Y | Out-Null
}

function Invoke-Swipe {
    param(
        [int]$X1,
        [int]$Y1,
        [int]$X2,
        [int]$Y2,
        [int]$DurationMs = 260
    )

    Invoke-Adb shell input swipe $X1 $Y1 $X2 $Y2 $DurationMs | Out-Null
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

$devices = & $adb devices
if (-not ($devices | Select-String -SimpleMatch "$Serial`tdevice")) {
    Write-Host "Device $Serial is not in 'device' state." -ForegroundColor Yellow
    Write-Host "Run adb devices and confirm the phone is connected and authorized." -ForegroundColor Yellow
    exit 1
}

$sizeOutput = Invoke-Adb shell wm size
$sizeMatch = [regex]::Match(($sizeOutput -join "`n"), 'Physical size:\s*(\d+)x(\d+)')
if (-not $sizeMatch.Success) {
    throw "Could not read device screen size."
}

$width = [int]$sizeMatch.Groups[1].Value
$height = [int]$sizeMatch.Groups[2].Value

$discoverX = [int]($width * 0.50)
$discoverY = [int]($height * 0.07)
$recommendX = [int]($width * 0.08)
$recommendY = [int]($height * 0.12)

$swipeDownX = [int]($width * 0.50)
$swipeDownStartY = [int]($height * 0.80)
$swipeDownEndY = [int]($height * 0.36)
$swipeUpX = $swipeDownX
$swipeUpStartY = [int]($height * 0.38)
$swipeUpEndY = [int]($height * 0.84)
$refreshStartY = [int]($height * 0.16)
$refreshEndY = [int]($height * 0.72)

$cardTargets = @(
    @{ Name = "L1"; X = [int]($width * 0.25); Y = [int]($height * 0.27) },
    @{ Name = "R1"; X = [int]($width * 0.75); Y = [int]($height * 0.27) },
    @{ Name = "L2"; X = [int]($width * 0.25); Y = [int]($height * 0.55) },
    @{ Name = "R2"; X = [int]($width * 0.75); Y = [int]($height * 0.55) }
)

Write-Host "Launching Xiaohongshu to Discover -> Recommend..." -ForegroundColor Cyan
Invoke-Adb -Args @("shell", "am", "start", "-W", "-n", "com.xingin.xhs/.index.v2.IndexActivityV2") | Out-Null
Start-Sleep -Seconds 5
Assert-ForegroundPackage -ExpectedPackage "com.xingin.xhs" -Step "Launch Xiaohongshu"
Invoke-Tap -X $discoverX -Y $discoverY
Start-Sleep -Milliseconds 900
Assert-ForegroundPackage -ExpectedPackage "com.xingin.xhs" -Step "Tap Discover"
Invoke-Tap -X $recommendX -Y $recommendY
Start-Sleep -Seconds 2
Assert-ForegroundPackage -ExpectedPackage "com.xingin.xhs" -Step "Tap Recommend"

$package = Get-ForegroundPackage
if ($package -ne "com.xingin.xhs") {
    Write-Host "Foreground package is '$package', expected 'com.xingin.xhs'." -ForegroundColor Yellow
    exit 1
}

Write-Host "Connected device: $Serial" -ForegroundColor Cyan
Write-Host "Screen size: ${width}x${height}" -ForegroundColor Cyan
Write-Host "Watch interval: ${MinWatchSeconds}-${MaxWatchSeconds}s per opened card" -ForegroundColor Cyan
Write-Host "Cards per feed screen: ${MinCardsPerScreen}-${MaxCardsPerScreen}" -ForegroundColor Cyan
Write-Host "Refresh after every $RefreshCycleScreens feed swipes" -ForegroundColor Cyan
Write-Host "Press Ctrl+C to stop." -ForegroundColor Yellow
Write-Host ""

$feedScreenIndex = 0

try {
    while ($true) {
        if ($MaxFeedScreens -gt 0 -and $feedScreenIndex -ge $MaxFeedScreens) {
            break
        }

        $package = Get-ForegroundPackage
        if ($package -ne "com.xingin.xhs") {
            Write-Host ""
            Write-Host "Foreground package changed to '$package'. Stopping." -ForegroundColor Yellow
            break
        }

        $feedScreenIndex++
        $cardsThisScreen = Get-Random -Minimum $MinCardsPerScreen -Maximum ($MaxCardsPerScreen + 1)
        $pickedCards = $cardTargets | Sort-Object { Get-Random } | Select-Object -First $cardsThisScreen

        Write-Host "Feed screen #${feedScreenIndex}: opening $cardsThisScreen random cards" -ForegroundColor Green
        foreach ($card in $pickedCards) {
            $watchSeconds = Get-Random -Minimum $MinWatchSeconds -Maximum ($MaxWatchSeconds + 1)
            Write-Host " - Open $($card.Name) at ($($card.X),$($card.Y)), watch ${watchSeconds}s"
            Invoke-Tap -X $card.X -Y $card.Y
            Start-Sleep -Seconds 2
            Start-Sleep -Seconds $watchSeconds
            Invoke-Adb shell input keyevent 4 | Out-Null
            Start-Sleep -Seconds 2
        }

        if (($feedScreenIndex % $RefreshCycleScreens) -eq 0) {
            Write-Host "Refreshing feed after $feedScreenIndex screens..." -ForegroundColor Magenta
            for ($i = 0; $i -lt $RefreshCycleScreens; $i++) {
                Invoke-Swipe -X1 $swipeUpX -Y1 $swipeUpStartY -X2 $swipeUpX -Y2 $swipeUpEndY -DurationMs 220
                Start-Sleep -Milliseconds 850
            }

            Start-Sleep -Seconds 1
            Invoke-Swipe -X1 $swipeDownX -Y1 $refreshStartY -X2 $swipeDownX -Y2 $refreshEndY -DurationMs 520
            Start-Sleep -Seconds 3
        }
        else {
            Invoke-Swipe -X1 $swipeDownX -Y1 $swipeDownStartY -X2 $swipeDownX -Y2 $swipeDownEndY -DurationMs 260
            Start-Sleep -Seconds 2
        }
    }
}
catch {
    Write-Host ""
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
