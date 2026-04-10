@echo off
REM ============================================================================
REM Maze Solver Game - Test Runner Script
REM Compiles and runs all test suites
REM ============================================================================

echo ========================================
echo Maze Solver Game - Test Suite Runner
echo ========================================
echo.

REM Check if MASM is available
where masm >nul 2>nul
if %ERRORLEVEL% NEQ 0 (
    echo ERROR: MASM not found in PATH
    echo Please install MASM or add it to your PATH
    pause
    exit /b 1
)

REM Create test output directory
if not exist "test_results" mkdir test_results

echo [1/3] Running Unit Tests...
echo ----------------------------------------
cd src
masm tests.asm;
if %ERRORLEVEL% NEQ 0 (
    echo ERROR: Failed to assemble unit tests
    cd ..
    pause
    exit /b 1
)
link tests.obj;
if %ERRORLEVEL% NEQ 0 (
    echo ERROR: Failed to link unit tests
    cd ..
    pause
    exit /b 1
)
dosbox -c "mount c ." -c "c:" -c "tests.exe" -c "exit" > ..\test_results\unit_tests.log 2>&1
cd ..
echo Unit tests completed. Results saved to test_results\unit_tests.log
echo.

echo [2/3] Running Integration Tests...
echo ----------------------------------------
cd src
masm integration_tests.asm;
if %ERRORLEVEL% NEQ 0 (
    echo ERROR: Failed to assemble integration tests
    cd ..
    pause
    exit /b 1
)
link integration_tests.obj;
if %ERRORLEVEL% NEQ 0 (
    echo ERROR: Failed to link integration tests
    cd ..
    pause
    exit /b 1
)
dosbox -c "mount c ." -c "c:" -c "integration_tests.exe" -c "exit" > ..\test_results\integration_tests.log 2>&1
cd ..
echo Integration tests completed. Results saved to test_results\integration_tests.log
echo.

echo [3/3] Running Performance Tests...
echo ----------------------------------------
cd src
masm performance_tests.asm;
if %ERRORLEVEL% NEQ 0 (
    echo ERROR: Failed to assemble performance tests
    cd ..
    pause
    exit /b 1
)
link performance_tests.obj;
if %ERRORLEVEL% NEQ 0 (
    echo ERROR: Failed to link performance tests
    cd ..
    pause
    exit /b 1
)
dosbox -c "mount c ." -c "c:" -c "performance_tests.exe" -c "exit" > ..\test_results\performance_tests.log 2>&1
cd ..
echo Performance tests completed. Results saved to test_results\performance_tests.log
echo.

echo ========================================
echo All test suites completed!
echo ========================================
echo.
echo Test results are available in the test_results directory:
echo   - unit_tests.log
echo   - integration_tests.log
echo   - performance_tests.log
echo.
echo Review the logs to see detailed test results.
echo.

pause
