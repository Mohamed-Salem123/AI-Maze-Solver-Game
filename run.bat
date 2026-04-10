@echo off
REM Maze Solver Game - Run Script
REM Launches the game in DOSBox

echo ========================================
echo   Maze Solver Game - Launcher
echo ========================================
echo.

REM Check if maze.exe exists
if not exist maze.exe (
    echo ERROR: maze.exe not found
    echo Please run 'build.bat' first to compile the game
    echo.
    pause
    exit /b 1
)

REM Check if DOSBox is available
where dosbox >nul 2>nul
if %ERRORLEVEL% NEQ 0 (
    echo ERROR: DOSBox not found in PATH
    echo Please install DOSBox or add it to your PATH
    echo Download from: https://www.dosbox.com/download.php
    echo.
    pause
    exit /b 1
)

echo Launching Maze Solver Game in DOSBox...
echo.

REM Launch DOSBox with custom configuration
dosbox -conf dosbox.conf maze.exe -exit

echo.
echo Game closed.
pause
