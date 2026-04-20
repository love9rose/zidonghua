param()

$ErrorActionPreference = "Stop"

function Start-ToolProcess {
    param(
        [string]$ScriptPath,
        [string[]]$Arguments = @()
    )

    if (-not (Test-Path $ScriptPath)) {
        Write-Host "Script not found: $ScriptPath" -ForegroundColor Red
        return
    }

    $argList = @("-ExecutionPolicy", "Bypass", "-File", $ScriptPath) + $Arguments
    $process = Start-Process -FilePath "powershell.exe" -ArgumentList $argList -PassThru
    Write-Host "Started PID $($process.Id): $(Split-Path $ScriptPath -Leaf)" -ForegroundColor Green
}

function Stop-PhoneAutomations {
    $patterns = @(
        "douyin-auto-swipe\.ps1",
        "xiaohongshu-auto-swipe\.ps1",
        "xiaohongshu-recommend-browse\.ps1",
        "kuaishou-auto-swipe\.ps1"
    )

    $targets = Get-CimInstance Win32_Process | Where-Object {
        $cmd = $_.CommandLine
        if ($_.Name -ne "powershell.exe" -or -not $cmd) {
            return $false
        }

        foreach ($pattern in $patterns) {
            if ($cmd -match $pattern) {
                return $true
            }
        }

        return $false
    }

    if (-not $targets) {
        Write-Host "No running phone automation process found." -ForegroundColor Yellow
        return
    }

    foreach ($target in $targets) {
        Stop-Process -Id $target.ProcessId -Force
        Write-Host "Stopped PID $($target.ProcessId)" -ForegroundColor Yellow
    }
}

$base = $PSScriptRoot
$douyin = Join-Path $base "douyin-auto-swipe.ps1"
$xhsVideo = Join-Path $base "xiaohongshu-auto-swipe.ps1"
$xhsRecommend = Join-Path $base "xiaohongshu-recommend-browse.ps1"
$kuaishou = Join-Path $base "kuaishou-auto-swipe.ps1"
$scrcpyCmd = Join-Path $base "launch-android-control.cmd"

while ($true) {
    Clear-Host
    Write-Host "Phone Tools" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "1. Douyin auto swipe"
    Write-Host "2. Xiaohongshu video auto swipe"
    Write-Host "3. Xiaohongshu recommend browse"
    Write-Host "4. Kuaishou auto swipe"
    Write-Host "5. Screen mirror (scrcpy)"
    Write-Host "6. Stop all phone automations"
    Write-Host "0. Exit"
    Write-Host ""

    $choice = Read-Host "Select"

    switch ($choice) {
        "1" {
            Start-ToolProcess -ScriptPath $douyin
        }
        "2" {
            Start-ToolProcess -ScriptPath $xhsVideo
        }
        "3" {
            Start-ToolProcess -ScriptPath $xhsRecommend
        }
        "4" {
            Start-ToolProcess -ScriptPath $kuaishou
        }
        "5" {
            if (-not (Test-Path $scrcpyCmd)) {
                Write-Host "File not found: $scrcpyCmd" -ForegroundColor Red
            }
            else {
                $process = Start-Process -FilePath $scrcpyCmd -PassThru
                Write-Host "Started PID $($process.Id): $(Split-Path $scrcpyCmd -Leaf)" -ForegroundColor Green
            }
        }
        "6" {
            Stop-PhoneAutomations
        }
        "0" {
            break
        }
        default {
            Write-Host "Invalid selection." -ForegroundColor Red
        }
    }

    Write-Host ""
    Read-Host "Press Enter to continue" | Out-Null
}
