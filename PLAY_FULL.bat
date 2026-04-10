@echo off
cls
echo ========================================
echo   MAZE SOLVER GAME - FULL VERSION
echo ========================================
echo.
echo Features:
echo   - Random maze generation
echo   - Pathfinding hints
echo   - Step counter
echo   - Multiple mazes
echo.
echo Controls:
echo   Arrow Keys / WASD - Move
echo   H - Show hint
echo   Space - AI solve
echo   R - New maze
echo   ESC - Exit
echo.
pause
cls

where dosbox.exe >nul 2>&1
if %errorlevel% equ 0 (
    dosbox.exe maze_full.com -exit
) else (
    echo DOSBox not found. Run manually in DOSBox:
    echo   mount c: %CD%
    echo   c:
    echo   maze_full.com
    pause
)
