@echo off
echo Building Maze Solver Game...

REM Check if JWASM exists
if exist jwasm.exe (
    echo Using JWASM...
    jwasm.exe -mz -Fo maze.com src\main.asm
    if errorlevel 1 (
        echo Build failed!
        pause
        exit /b 1
    )
    echo Build successful! Created maze.com
    goto :run
)

REM Check if MASM exists
where ml.exe >nul 2>&1
if %errorlevel% equ 0 (
    echo Using MASM...
    ml.exe /c /Zm src\main.asm
    if errorlevel 1 (
        echo Build failed!
        pause
        exit /b 1
    )
    link.exe /TINY main.obj
    if errorlevel 1 (
        echo Link failed!
        pause
        exit /b 1
    )
    del main.obj
    echo Build successful! Created main.com
    goto :run
)

echo ERROR: No assembler found!
echo Please download JWASM from: http://www.japheth.de/JWasm.html
echo Or install Visual Studio with C++ tools for MASM
pause
exit /b 1

:run
echo.
echo To run the game:
echo 1. Install DOSBox from https://www.dosbox.com/
echo 2. Run DOSBox
echo 3. Mount this folder: mount c: "%CD%"
echo 4. Switch to C: drive: c:
echo 5. Run the game: maze.com (or main.com)
echo.
pause
