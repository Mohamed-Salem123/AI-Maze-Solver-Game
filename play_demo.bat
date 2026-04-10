@echo off
echo ========================================
echo   MAZE SOLVER GAME - DEMO VERSION
echo ========================================
echo.
echo Starting game in DOSBox...
echo.
echo Controls:
echo   Arrow Keys - Move the @ character
echo   ESC - Exit game
echo.
echo Goal: Move @ to the * symbol
echo.
pause

REM Check if DOSBox is available
where dosbox.exe >nul 2>&1
if %errorlevel% equ 0 (
    dosbox.exe maze_demo.com -exit
) else (
    echo DOSBox not found in PATH.
    echo.
    echo Please install DOSBox from: https://www.dosbox.com/
    echo.
    echo Or run manually in DOSBox:
    echo 1. Open DOSBox
    echo 2. Type: mount c: "%CD%"
    echo 3. Type: c:
    echo 4. Type: maze_demo.com
    echo.
    pause
)
