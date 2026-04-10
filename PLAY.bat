@echo off
cls
echo ========================================
echo   MAZE SOLVER GAME
echo ========================================
echo.
echo Starting game...
echo.
echo Controls:
echo   Arrow Keys - Move the @ character
echo   ESC - Exit game
echo.
echo Goal: Move @ to the * to win!
echo.
pause
cls

REM Try to find and run DOSBox
where dosbox.exe >nul 2>&1
if %errorlevel% equ 0 (
    dosbox.exe maze.com -exit
    goto :end
)

REM Check common DOSBox installation paths
if exist "C:\Program Files (x86)\DOSBox-0.74-3\DOSBox.exe" (
    "C:\Program Files (x86)\DOSBox-0.74-3\DOSBox.exe" maze.com -exit
    goto :end
)

if exist "C:\Program Files\DOSBox-0.74-3\DOSBox.exe" (
    "C:\Program Files\DOSBox-0.74-3\DOSBox.exe" maze.com -exit
    goto :end
)

echo.
echo DOSBox not found automatically.
echo.
echo Please run DOSBox manually and type:
echo   mount c: %CD%
echo   c:
echo   maze.com
echo.
pause

:end
