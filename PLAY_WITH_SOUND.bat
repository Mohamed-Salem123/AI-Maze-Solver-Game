@echo off
echo ============================================
echo MAZE SOLVER GAME - WITH SOUND EFFECTS
echo ============================================
echo.
echo Sound Effects Included:
echo - Movement beep (high pitch)
echo - Wall collision (low pitch)
echo - Hint notification (medium pitch)
echo - AI solve (triple beep)
echo - Victory melody (ascending tones)
echo.
echo Controls:
echo - Arrow keys or WASD: Move
echo - H: Get hint
echo - Space: AI solve
echo - R: Restart
echo - ESC: Menu
echo.
echo Starting game in DOSBox...
echo.
pause

dosbox -conf dosbox.conf COMPLETE.COM
