@echo off
cls
echo.
echo  ███╗   ███╗ █████╗ ███████╗███████╗    ███████╗ ██████╗ ██╗    ██╗   ██╗███████╗██████╗ 
echo  ████╗ ████║██╔══██╗╚══███╔╝██╔════╝    ██╔════╝██╔═══██╗██║    ██║   ██║██╔════╝██╔══██╗
echo  ██╔████╔██║███████║  ███╔╝ █████╗      ███████╗██║   ██║██║    ██║   ██║█████╗  ██████╔╝
echo  ██║╚██╔╝██║██╔══██║ ███╔╝  ██╔══╝      ╚════██║██║   ██║██║    ╚██╗ ██╔╝██╔══╝  ██╔══██╗
echo  ██║ ╚═╝ ██║██║  ██║███████╗███████╗    ███████║╚██████╔╝███████╗╚████╔╝ ███████╗██║  ██║
echo  ╚═╝     ╚═╝╚═╝  ╚═╝╚══════╝╚══════╝    ╚══════╝ ╚═════╝ ╚══════╝ ╚═══╝  ╚══════╝╚═╝  ╚═╝
echo.
echo  ═══════════════════════════════════════════════════════════════════════════════════════
echo  🎮 AI PATHFINDING GAME - WITH SOUND EFFECTS 🔊
echo  ═══════════════════════════════════════════════════════════════════════════════════════
echo.
echo  🎵 SOUND EFFECTS:
echo     • Movement: High beep
echo     • Wall Hit: Low tone  
echo     • Hint: Medium beep
echo     • AI Solve: Triple beep
echo     • Victory: 5-note melody
echo.
echo  🎯 CONTROLS:
echo     • Arrow Keys / WASD - Move
echo     • H - Get Hint
echo     • Space - AI Auto-Solve
echo     • R - Restart
echo     • ESC - Menu
echo     • M - Mute/Unmute
echo.
echo  🤖 AI ALGORITHMS:
echo     • DFS - Depth-First Search
echo     • BFS - Breadth-First Search  
echo     • A* - Optimal Pathfinding
echo.
echo  ═══════════════════════════════════════════════════════════════════════════════════════
echo.
echo  Press any key to start the game...
pause > nul

dosbox -conf dosbox.conf COMPLETE.COM
