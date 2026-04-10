@echo off
echo ========================================
echo Maze Solver Game - Setup Wizard
echo ========================================
echo.

REM Check for assembler
echo [1/3] Checking for assembler...
if exist jwasm.exe (
    echo   ✓ JWASM found
    goto :check_dosbox
)

where ml.exe >nul 2>&1
if %errorlevel% equ 0 (
    echo   ✓ MASM found
    goto :check_dosbox
)

echo   ✗ No assembler found
echo.
echo   You need an assembler to compile the game.
echo   Recommended: JWASM (free)
echo.
echo   Download from: http://www.japheth.de/JWasm.html
echo   Extract jwasm.exe to this folder
echo.
set /p download="   Open download page in browser? (Y/N): "
if /i "%download%"=="Y" start http://www.japheth.de/JWasm.html
echo.
echo   After downloading, run this setup again.
pause
exit /b 1

:check_dosbox
echo [2/3] Checking for DOSBox...
where dosbox.exe >nul 2>&1
if %errorlevel% equ 0 (
    echo   ✓ DOSBox found
    goto :build
)

echo   ✗ DOSBox not found
echo.
echo   You need DOSBox to run the game.
echo.
echo   Download from: https://www.dosbox.com/
echo.
set /p download="   Open download page in browser? (Y/N): "
if /i "%download%"=="Y" start https://www.dosbox.com/download.php?main=1
echo.
echo   After installing DOSBox, you can run the game.
echo.

:build
echo [3/3] Building the game...
call build.bat
if errorlevel 1 (
    echo.
    echo   ✗ Build failed
    echo   Check the error messages above
    pause
    exit /b 1
)

echo.
echo ========================================
echo Setup Complete! ✓
echo ========================================
echo.
echo The game is ready to play!
echo.
echo To start the game, run: run_game.bat
echo Or read HOW_TO_RUN.md for detailed instructions
echo.
echo Game Controls:
echo   Arrow Keys / WASD - Move
echo   H - Get hint
echo   Space - Toggle AI solver
echo   + / - - Adjust AI speed
echo   R - Restart
echo   ESC - Exit
echo.
pause
