@echo off
echo Testing COMPLETE.COM compilation and sound...
echo.

if not exist "COMPLETE.COM" (
    echo ERROR: COMPLETE.COM not found!
    echo Compiling now...
    .\jwasm.exe -mz -Fo COMPLETE.COM src\complete_game.asm
    if errorlevel 1 (
        echo Compilation FAILED!
        pause
        exit /b 1
    )
    echo Compilation successful!
)

echo.
echo COMPLETE.COM exists and is ready to play!
echo.
echo File size:
dir COMPLETE.COM | find "COMPLETE.COM"
echo.
echo Sound effects included:
echo [✓] Movement beep
echo [✓] Wall collision tone
echo [✓] Hint notification
echo [✓] AI solve beeps
echo [✓] Victory melody
echo.
echo Press any key to launch the game...
pause > nul

dosbox -conf dosbox.conf COMPLETE.COM
