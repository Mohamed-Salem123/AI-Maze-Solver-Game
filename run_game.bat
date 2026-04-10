@echo off
echo Maze Solver Game Launcher
echo ========================
echo.

REM Check if game executable exists
if exist maze.com (
    set GAME=maze.com
    goto :check_dosbox
)

if exist main.com (
    set GAME=main.com
    goto :check_dosbox
)

echo ERROR: Game not compiled yet!
echo Please run build.bat first to compile the game.
echo.
pause
exit /b 1

:check_dosbox
REM Check if DOSBox is installed
where dosbox.exe >nul 2>&1
if %errorlevel% equ 0 (
    echo Starting game in DOSBox...
    dosbox.exe %GAME% -exit
    exit /b 0
)

echo DOSBox not found in PATH.
echo.
echo Please install DOSBox from: https://www.dosbox.com/
echo.
echo Or run manually:
echo 1. Open DOSBox
echo 2. Type: mount c: "%CD%"
echo 3. Type: c:
echo 4. Type: %GAME%
echo.
pause
