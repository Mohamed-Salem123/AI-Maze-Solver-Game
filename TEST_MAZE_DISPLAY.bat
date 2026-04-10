@echo off
cls
echo ============================================
echo TESTING MAZE DISPLAY - COMPLETE.COM
echo ============================================
echo.
echo This test will verify:
echo [1] Maze borders display correctly
echo [2] Player character (@) is visible
echo [3] Goal character (*) is visible
echo [4] Walls (solid blocks) are visible
echo [5] Open paths (spaces) are visible
echo [6] Sound effects work
echo.
echo What to look for:
echo - You should see a bordered maze
echo - @ symbol at top-left (player)
echo - * symbol at bottom-right (goal)
echo - Solid block characters for walls
echo - Empty spaces for paths
echo.
echo Controls to test:
echo - Arrow keys or WASD to move
echo - Listen for beep when moving
echo - Try hitting a wall (low tone)
echo - Press H for hint (medium beep)
echo - Press ESC to exit
echo.
echo Press any key to launch the game...
pause > nul

dosbox -conf dosbox.conf COMPLETE.COM
