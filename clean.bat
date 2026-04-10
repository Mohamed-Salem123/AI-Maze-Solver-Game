@echo off
REM Maze Solver Game - Clean Script
REM Removes all build artifacts and temporary files

echo ========================================
echo   Maze Solver Game - Clean Build
echo ========================================
echo.

echo Removing build artifacts...

REM Remove executable
if exist maze.exe (
    del maze.exe
    echo   - Deleted maze.exe
)

REM Remove object files
if exist src\main.obj (
    del src\main.obj
    echo   - Deleted src\main.obj
)

REM Remove map files
if exist maze.map (
    del maze.map
    echo   - Deleted maze.map
)

REM Remove listing files
if exist src\main.lst (
    del src\main.lst
    echo   - Deleted src\main.lst
)

REM Remove debug files
if exist maze.pdb (
    del maze.pdb
    echo   - Deleted maze.pdb
)

REM Remove DOSBox capture files
if exist capture\*.* (
    del /Q capture\*.*
    echo   - Cleaned capture directory
)

echo.
echo ========================================
echo   Clean completed successfully!
echo ========================================
echo.
pause
