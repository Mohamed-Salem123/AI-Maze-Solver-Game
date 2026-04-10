@echo off
cls
echo ========================================
echo   MAZE SOLVER GAME - COMPLETE VERSION
echo ========================================
echo.
echo This is the FULL game as designed!
echo.
echo Features:
echo   - Random maze generation
echo   - AI pathfinding (DFS/BFS/A*)
echo   - Hint system
echo   - Multiple levels
echo   - Algorithm selection
echo   - Statistics tracking
echo.
echo Controls:
echo   Arrow Keys / WASD - Move
echo   H - Get AI hint
echo   Space - AI auto-solve
echo   R - Restart level
echo   ESC - Return to menu
echo.
pause
cls

where dosbox.exe >nul 2>&1
if %errorlevel% equ 0 (
    dosbox.exe COMPLETE.COM -exit
) else (
    echo DOSBox not found. Run manually in DOSBox:
    echo   mount c: %CD%
    echo   c:
    echo   COMPLETE.COM
    pause
)
