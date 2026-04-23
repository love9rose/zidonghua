@echo off
setlocal EnableExtensions
cd /d "%~dp0"

set "PROJECT_ROOT=%~dp0"
set "TOOLS_ROOT="
set "DASHBOARD_URL=http://127.0.0.1:8765"

rem Idempotent start: if dashboard already running, do not start another process.
powershell -NoProfile -Command ^
  "$items = Get-CimInstance Win32_Process | Where-Object { $_.Name -match 'python|py' -and $_.CommandLine -match 'phone_dashboard.py' }; if ($items) { exit 0 } else { exit 1 }" >nul 2>nul
if not errorlevel 1 (
    echo [INFO] yeedPhotoControl already started.
    start "" "%DASHBOARD_URL%"
    exit /b 0
)

rem Step 1: external override
if defined PHONE_TOOLS_ROOT (
    if exist "%PHONE_TOOLS_ROOT%\platform-tools\adb.exe" (
        set "TOOLS_ROOT=%PHONE_TOOLS_ROOT%"
    )
)

rem Step 2: default external tools path
if not defined TOOLS_ROOT (
    if exist "D:\AndroidTools\platform-tools\adb.exe" (
        set "TOOLS_ROOT=D:\AndroidTools"
    )
)

rem Step 3: fallback to in-project tools path
if not defined TOOLS_ROOT (
    if exist "%PROJECT_ROOT%android_tools\platform-tools\adb.exe" (
        set "TOOLS_ROOT=%PROJECT_ROOT%android_tools"
    )
)

if not defined TOOLS_ROOT (
    echo [ERROR] adb.exe was not found.
    echo.
    echo Expected one of these paths:
    echo   [1] D:\AndroidTools\platform-tools\adb.exe
    echo   [2] %PROJECT_ROOT%android_tools\platform-tools\adb.exe
    echo.
    echo Project root: %PROJECT_ROOT%
    echo Tools root  : AndroidTools / platform-tools / scrcpy
    echo.
    pause
    exit /b 1
)

set "PHONE_TOOLS_ROOT=%TOOLS_ROOT%"
echo [INFO] Project root: %PROJECT_ROOT%
echo [INFO] Tools root  : %PHONE_TOOLS_ROOT%
echo.

where python >nul 2>nul
if not errorlevel 1 (
    python phone_dashboard.py
    exit /b %errorlevel%
)

where py >nul 2>nul
if not errorlevel 1 (
    py -3 phone_dashboard.py
    exit /b %errorlevel%
)

echo [ERROR] Python 3 was not found.
pause
exit /b 1
