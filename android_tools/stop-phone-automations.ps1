param()

$ErrorActionPreference = "Stop"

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
    exit 0
}

foreach ($target in $targets) {
    Stop-Process -Id $target.ProcessId -Force
    Write-Host "Stopped PID $($target.ProcessId)" -ForegroundColor Green
}
