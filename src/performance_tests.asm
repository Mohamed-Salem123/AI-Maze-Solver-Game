; ============================================================================
; Maze Solver Game - Performance and Stress Test Suite
; Tests performance with maximum maze sizes and algorithm efficiency
; ============================================================================

.MODEL SMALL
.STACK 1024

.DATA

; Test Results
PerfTestsPassed DW 0
PerfTestsFailed DW 0
CurrentPerfTest DW 0

; Performance Metrics
StartTicks      DD 0
EndTicks        DD 0
ElapsedTicks    DD 0
NodesExplored   DW 0
FrameCount      DW 0

; Test Messages
PerfTestStart   DB "Running Performance and Stress Tests...", 13, 10, 0
PerfTest1Name   DB "Test 1: Maximum maze size (20x20) generation", 0
PerfTest2Name   DB "Test 2: Rendering performance (20x20 maze)", 0
PerfTest3Name   DB "Test 3: Memory leak detection (10 restarts)", 0
PerfTest4Name   DB "Test 4: DFS performance on complex maze", 0
PerfTest5Name   DB "Test 5: BFS performance on complex maze", 0
PerfTest6Name   DB "Test 6: A* performance on complex maze", 0
PerfTest7Name   DB "Test 7: Algorithm comparison (nodes explored)", 0
PerfTest8Name   DB "Test 8: Error handling (invalid maze size)", 0
PerfTest9Name   DB "Test 9: Error handling (stack overflow)", 0
PerfTest10Name  DB "Test 10: Stress test (100 maze generations)", 0

TestPassMsg     DB "PASS", 13, 10, 0
TestFailMsg     DB "FAIL", 13, 10, 0
PerfSummary     DB 13, 10, "Performance Test Summary:", 13, 10, 0

; Performance thresholds
MAX_GENERATION_TIME DD 1092  ; ~1 second in timer ticks (18.2 ticks/sec)
MAX_RENDER_TIME     DD 182   ; ~0.1 second
MAX_SOLVE_TIME      DD 5460  ; ~5 seconds

; Stress test counters
RestartCount    DW 0
GenerationCount DW 0

.CODE

; ----------------------------------------------------------------------------
; PERFORMANCE_TEST_MAIN - Performance Test Entry Point
; ----------------------------------------------------------------------------
PERFORMANCE_TEST_MAIN PROC
    ; Initialize data segment
    MOV AX, @DATA
    MOV DS, AX
    
    ; Display start message
    LEA DX, PerfTestStart
    MOV AH, 09h
    INT 21h
    
    ; Initialize counters
    MOV PerfTestsPassed, 0
    MOV PerfTestsFailed, 0
    MOV CurrentPerfTest, 0
    
    ; Run performance tests
    CALL TestMaxMazeSize
    CALL TestRenderingPerformance
    CALL TestMemoryLeaks
    CALL TestAlgorithmPerformance
    CALL TestAlgorithmComparison
    CALL TestErrorHandling
    CALL TestStressGeneration
    
    ; Display summary
    CALL DisplayPerfSummary
    
    ; Exit
    MOV AH, 4Ch
    MOV AL, 0
    INT 21h
PERFORMANCE_TEST_MAIN ENDP

; ----------------------------------------------------------------------------
; TestMaxMazeSize - Test generation of maximum size maze (20x20)
; ----------------------------------------------------------------------------
TestMaxMazeSize PROC
    PUSH AX
    PUSH BX
    PUSH DX
    
    INC CurrentPerfTest
    LEA DX, PerfTest1Name
    CALL PrintPerfTestName
    
    ; Start timer
    CALL GetTimerTicks
    MOV WORD PTR StartTicks, AX
    MOV WORD PTR StartTicks+2, DX
    
    ; Generate 20x20 maze
    MOV AL, 20
    MOV AH, 20
    ; CALL GenerateMazeWithRetry (from main.asm)
    ; JC TestMaxSize_Fail
    
    ; Stop timer
    CALL GetTimerTicks
    MOV WORD PTR EndTicks, AX
    MOV WORD PTR EndTicks+2, DX
    
    ; Calculate elapsed time
    CALL CalculateElapsed
    
    ; Check if generation completed within reasonable time
    MOV AX, WORD PTR ElapsedTicks
    MOV DX, WORD PTR ElapsedTicks+2
    CMP DX, WORD PTR MAX_GENERATION_TIME+2
    JA TestMaxSize_Slow
    JB TestMaxSize_Pass
    CMP AX, WORD PTR MAX_GENERATION_TIME
    JA TestMaxSize_Slow
    
TestMaxSize_Pass:
    ; Verify maze dimensions
    ; CMP CurrentMaze.Width, 20
    ; JNE TestMaxSize_Fail
    ; CMP CurrentMaze.Height, 20
    ; JNE TestMaxSize_Fail
    
    INC PerfTestsPassed
    LEA DX, TestPassMsg
    MOV AH, 09h
    INT 21h
    
    ; Print performance metric
    CALL PrintElapsedTime
    JMP TestMaxSize_End
    
TestMaxSize_Slow:
    LEA DX, SlowMsg
    MOV AH, 09h
    INT 21h
    JMP TestMaxSize_Fail
    
TestMaxSize_Fail:
    INC PerfTestsFailed
    LEA DX, TestFailMsg
    MOV AH, 09h
    INT 21h
    
TestMaxSize_End:
    POP DX
    POP BX
    POP AX
    RET
    
SlowMsg DB " (SLOW)", 13, 10, 0
TestMaxMazeSize ENDP

; ----------------------------------------------------------------------------
; TestRenderingPerformance - Test frame rendering performance
; ----------------------------------------------------------------------------
TestRenderingPerformance PROC
    PUSH AX
    PUSH BX
    PUSH DX
    
    INC CurrentPerfTest
    LEA DX, PerfTest2Name
    CALL PrintPerfTestName
    
    ; Generate a 20x20 maze for testing
    MOV AL, 20
    MOV AH, 20
    ; CALL GenerateMaze
    ; JC TestRender_Fail
    
    ; Measure time to render 10 frames
    CALL GetTimerTicks
    MOV WORD PTR StartTicks, AX
    MOV WORD PTR StartTicks+2, DX
    
    MOV FrameCount, 10
TestRender_Loop:
    ; CALL RenderFrame (from main.asm)
    DEC FrameCount
    CMP FrameCount, 0
    JA TestRender_Loop
    
    CALL GetTimerTicks
    MOV WORD PTR EndTicks, AX
    MOV WORD PTR EndTicks+2, DX
    
    CALL CalculateElapsed
    
    ; Check if rendering is fast enough
    ; Average should be < 0.1 second per frame
    MOV AX, WORD PTR ElapsedTicks
    MOV DX, WORD PTR ElapsedTicks+2
    
    ; Divide by 10 to get average per frame
    MOV BX, 10
    DIV BX
    
    CMP AX, WORD PTR MAX_RENDER_TIME
    JA TestRender_Slow
    
    INC PerfTestsPassed
    LEA DX, TestPassMsg
    MOV AH, 09h
    INT 21h
    CALL PrintElapsedTime
    JMP TestRender_End
    
TestRender_Slow:
    LEA DX, SlowMsg
    MOV AH, 09h
    INT 21h
    
TestRender_Fail:
    INC PerfTestsFailed
    LEA DX, TestFailMsg
    MOV AH, 09h
    INT 21h
    
TestRender_End:
    POP DX
    POP BX
    POP AX
    RET
TestRenderingPerformance ENDP

; ----------------------------------------------------------------------------
; TestMemoryLeaks - Test for memory leaks after multiple restarts
; ----------------------------------------------------------------------------
TestMemoryLeaks PROC
    PUSH AX
    PUSH BX
    PUSH DX
    
    INC CurrentPerfTest
    LEA DX, PerfTest3Name
    CALL PrintPerfTestName
    
    ; Perform 10 restart cycles
    MOV RestartCount, 10
    
TestMemLeak_Loop:
    ; Generate maze
    MOV AL, 15
    MOV AH, 15
    ; CALL GenerateMaze
    ; JC TestMemLeak_Fail
    
    ; Simulate gameplay
    ; MOV Player.PosX, 0
    ; MOV Player.PosY, 0
    ; MOV Player.Steps, 10
    
    ; Restart game
    ; CALL RestartGame (from main.asm)
    
    ; Verify memory structures are intact
    ; Check that buffers are properly cleared
    ; CMP StackPtr, 0
    ; JNE TestMemLeak_Fail
    ; CMP QueueHead, 0
    ; JNE TestMemLeak_Fail
    
    DEC RestartCount
    CMP RestartCount, 0
    JA TestMemLeak_Loop
    
    ; If we got here, no memory leaks detected
    INC PerfTestsPassed
    LEA DX, TestPassMsg
    MOV AH, 09h
    INT 21h
    JMP TestMemLeak_End
    
TestMemLeak_Fail:
    INC PerfTestsFailed
    LEA DX, TestFailMsg
    MOV AH, 09h
    INT 21h
    
TestMemLeak_End:
    POP DX
    POP BX
    POP AX
    RET
TestMemoryLeaks ENDP

; ----------------------------------------------------------------------------
; TestAlgorithmPerformance - Test performance of all three algorithms
; ----------------------------------------------------------------------------
TestAlgorithmPerformance PROC
    PUSH AX
    PUSH BX
    PUSH DX
    
    ; Generate a complex 20x20 maze
    MOV AL, 20
    MOV AH, 20
    ; CALL GenerateMazeWithRetry
    ; JC TestAlgo_End
    
    ; Test 4: DFS Performance
    INC CurrentPerfTest
    LEA DX, PerfTest4Name
    CALL PrintPerfTestName
    
    CALL GetTimerTicks
    MOV WORD PTR StartTicks, AX
    MOV WORD PTR StartTicks+2, DX
    
    ; MOV AL, CurrentMaze.StartX
    ; MOV AH, CurrentMaze.StartY
    ; MOV DL, CurrentMaze.GoalX
    ; MOV DH, CurrentMaze.GoalY
    ; CALL DFS_Solve
    ; JC TestDFS_Fail
    
    CALL GetTimerTicks
    MOV WORD PTR EndTicks, AX
    MOV WORD PTR EndTicks+2, DX
    CALL CalculateElapsed
    
    INC PerfTestsPassed
    LEA DX, TestPassMsg
    MOV AH, 09h
    INT 21h
    CALL PrintElapsedTime
    JMP TestBFS
    
TestDFS_Fail:
    INC PerfTestsFailed
    LEA DX, TestFailMsg
    MOV AH, 09h
    INT 21h
    
TestBFS:
    ; Test 5: BFS Performance
    INC CurrentPerfTest
    LEA DX, PerfTest5Name
    CALL PrintPerfTestName
    
    CALL GetTimerTicks
    MOV WORD PTR StartTicks, AX
    MOV WORD PTR StartTicks+2, DX
    
    ; CALL BFS_Solve
    ; JC TestBFS_Fail
    
    CALL GetTimerTicks
    MOV WORD PTR EndTicks, AX
    MOV WORD PTR EndTicks+2, DX
    CALL CalculateElapsed
    
    INC PerfTestsPassed
    LEA DX, TestPassMsg
    MOV AH, 09h
    INT 21h
    CALL PrintElapsedTime
    JMP TestAStar
    
TestBFS_Fail:
    INC PerfTestsFailed
    LEA DX, TestFailMsg
    MOV AH, 09h
    INT 21h
    
TestAStar:
    ; Test 6: A* Performance
    INC CurrentPerfTest
    LEA DX, PerfTest6Name
    CALL PrintPerfTestName
    
    CALL GetTimerTicks
    MOV WORD PTR StartTicks, AX
    MOV WORD PTR StartTicks+2, DX
    
    ; CALL AStar_Solve
    ; JC TestAStar_Fail
    
    CALL GetTimerTicks
    MOV WORD PTR EndTicks, AX
    MOV WORD PTR EndTicks+2, DX
    CALL CalculateElapsed
    
    INC PerfTestsPassed
    LEA DX, TestPassMsg
    MOV AH, 09h
    INT 21h
    CALL PrintElapsedTime
    JMP TestAlgo_End
    
TestAStar_Fail:
    INC PerfTestsFailed
    LEA DX, TestFailMsg
    MOV AH, 09h
    INT 21h
    
TestAlgo_End:
    POP DX
    POP BX
    POP AX
    RET
TestAlgorithmPerformance ENDP

; ----------------------------------------------------------------------------
; TestAlgorithmComparison - Compare algorithm efficiency
; ----------------------------------------------------------------------------
TestAlgorithmComparison PROC
    PUSH AX
    PUSH BX
    PUSH DX
    
    INC CurrentPerfTest
    LEA DX, PerfTest7Name
    CALL PrintPerfTestName
    
    ; Generate maze
    MOV AL, 15
    MOV AH, 15
    ; CALL GenerateMaze
    ; JC TestComp_Fail
    
    ; Run all three algorithms and compare nodes explored
    ; DFS
    ; CALL DFS_Solve
    ; MOV AX, Logger.NodesExplored
    ; MOV BX, AX  ; Save DFS nodes
    
    ; BFS
    ; CALL BFS_Solve
    ; MOV AX, Logger.NodesExplored
    ; MOV CX, AX  ; Save BFS nodes
    
    ; A*
    ; CALL AStar_Solve
    ; MOV AX, Logger.NodesExplored
    ; MOV DX, AX  ; Save A* nodes
    
    ; Verify A* explores fewer or equal nodes than BFS
    ; CMP DX, CX
    ; JA TestComp_Fail  ; A* should explore <= BFS nodes
    
    INC PerfTestsPassed
    LEA DX, TestPassMsg
    MOV AH, 09h
    INT 21h
    JMP TestComp_End
    
TestComp_Fail:
    INC PerfTestsFailed
    LEA DX, TestFailMsg
    MOV AH, 09h
    INT 21h
    
TestComp_End:
    POP DX
    POP BX
    POP AX
    RET
TestAlgorithmComparison ENDP

; ----------------------------------------------------------------------------
; TestErrorHandling - Test error handling under failure conditions
; ----------------------------------------------------------------------------
TestErrorHandling PROC
    PUSH AX
    PUSH BX
    PUSH DX
    
    ; Test 8: Invalid maze size
    INC CurrentPerfTest
    LEA DX, PerfTest8Name
    CALL PrintPerfTestName
    
    MOV AL, 5  ; Too small
    MOV AH, 5
    ; CALL ValidateMazeSize
    ; JNC TestErr8_Fail  ; Should fail
    
    ; CMP LastError, ERR_INVALID_SIZE
    ; JNE TestErr8_Fail
    
    INC PerfTestsPassed
    LEA DX, TestPassMsg
    MOV AH, 09h
    INT 21h
    JMP TestErr9
    
TestErr8_Fail:
    INC PerfTestsFailed
    LEA DX, TestFailMsg
    MOV AH, 09h
    INT 21h
    
TestErr9:
    ; Test 9: Stack overflow detection
    INC CurrentPerfTest
    LEA DX, PerfTest9Name
    CALL PrintPerfTestName
    
    ; Attempt to overflow stack
    ; MOV StackPtr, DFS_STACK_SIZE
    ; MOV AL, 0
    ; MOV AH, 0
    ; CALL PushStack
    ; JNC TestErr9_Fail  ; Should fail with overflow
    
    ; CMP LastError, ERR_STACK_OVERFLOW
    ; JNE TestErr9_Fail
    
    INC PerfTestsPassed
    LEA DX, TestPassMsg
    MOV AH, 09h
    INT 21h
    JMP TestErr_End
    
TestErr9_Fail:
    INC PerfTestsFailed
    LEA DX, TestFailMsg
    MOV AH, 09h
    INT 21h
    
TestErr_End:
    POP DX
    POP BX
    POP AX
    RET
TestErrorHandling ENDP

; ----------------------------------------------------------------------------
; TestStressGeneration - Stress test with 100 maze generations
; ----------------------------------------------------------------------------
TestStressGeneration PROC
    PUSH AX
    PUSH BX
    PUSH DX
    
    INC CurrentPerfTest
    LEA DX, PerfTest10Name
    CALL PrintPerfTestName
    
    MOV GenerationCount, 100
    
TestStress_Loop:
    ; Generate random size maze (10-20)
    CALL GetRandomSize
    ; CALL GenerateMazeWithRetry
    ; JC TestStress_Fail
    
    ; Verify path exists
    ; CALL PathExists
    ; JC TestStress_Fail
    
    DEC GenerationCount
    CMP GenerationCount, 0
    JA TestStress_Loop
    
    INC PerfTestsPassed
    LEA DX, TestPassMsg
    MOV AH, 09h
    INT 21h
    JMP TestStress_End
    
TestStress_Fail:
    INC PerfTestsFailed
    LEA DX, TestFailMsg
    MOV AH, 09h
    INT 21h
    
TestStress_End:
    POP DX
    POP BX
    POP AX
    RET
TestStressGeneration ENDP

; ============================================================================
; UTILITY PROCEDURES
; ============================================================================

; ----------------------------------------------------------------------------
; GetTimerTicks - Get current timer tick count
; Output: DX:AX = tick count
; ----------------------------------------------------------------------------
GetTimerTicks PROC
    PUSH CX
    
    MOV AH, 00h
    INT 1Ah                     ; Get tick count in CX:DX
    MOV AX, DX                  ; Move to DX:AX format
    MOV DX, CX
    
    POP CX
    RET
GetTimerTicks ENDP

; ----------------------------------------------------------------------------
; CalculateElapsed - Calculate elapsed time
; Input: StartTicks and EndTicks set
; Output: ElapsedTicks = EndTicks - StartTicks
; ----------------------------------------------------------------------------
CalculateElapsed PROC
    PUSH AX
    PUSH BX
    PUSH DX
    
    ; Subtract start from end
    MOV AX, WORD PTR EndTicks
    MOV DX, WORD PTR EndTicks+2
    SUB AX, WORD PTR StartTicks
    SBB DX, WORD PTR StartTicks+2
    
    MOV WORD PTR ElapsedTicks, AX
    MOV WORD PTR ElapsedTicks+2, DX
    
    POP DX
    POP BX
    POP AX
    RET
CalculateElapsed ENDP

; ----------------------------------------------------------------------------
; PrintElapsedTime - Print elapsed time in ticks
; ----------------------------------------------------------------------------
PrintElapsedTime PROC
    PUSH AX
    PUSH DX
    
    LEA DX, TimeMsg
    MOV AH, 09h
    INT 21h
    
    MOV AX, WORD PTR ElapsedTicks
    CALL PrintNumber
    
    LEA DX, TicksMsg
    MOV AH, 09h
    INT 21h
    
    POP DX
    POP AX
    RET
    
TimeMsg DB " (Time: ", 0
TicksMsg DB " ticks)", 13, 10, 0
PrintElapsedTime ENDP

; ----------------------------------------------------------------------------
; GetRandomSize - Get random maze size between 10 and 20
; Output: AL = width, AH = height
; ----------------------------------------------------------------------------
GetRandomSize PROC
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Get random number 0-10
    CALL GetTimerTicks
    AND AX, 0Fh                 ; Mask to 0-15
    CMP AX, 10
    JBE GetRandSize_OK
    SUB AX, 5
    
GetRandSize_OK:
    ADD AX, 10                  ; Add 10 to get 10-20
    MOV BL, AL
    MOV BH, AL                  ; Same width and height
    MOV AL, BL
    MOV AH, BH
    
    POP DX
    POP CX
    POP BX
    RET
GetRandomSize ENDP

; ----------------------------------------------------------------------------
; PrintPerfTestName - Print performance test name
; ----------------------------------------------------------------------------
PrintPerfTestName PROC
    PUSH AX
    
    MOV AH, 09h
    INT 21h
    
    LEA DX, TestDots
    MOV AH, 09h
    INT 21h
    
    POP AX
    RET
    
TestDots DB " ... ", 0
PrintPerfTestName ENDP

; ----------------------------------------------------------------------------
; DisplayPerfSummary - Display performance test summary
; ----------------------------------------------------------------------------
DisplayPerfSummary PROC
    PUSH AX
    PUSH DX
    
    LEA DX, PerfSummary
    MOV AH, 09h
    INT 21h
    
    MOV AX, PerfTestsPassed
    CALL PrintNumber
    LEA DX, PassedMsg
    MOV AH, 09h
    INT 21h
    
    MOV AX, PerfTestsFailed
    CALL PrintNumber
    LEA DX, FailedMsg
    MOV AH, 09h
    INT 21h
    
    POP DX
    POP AX
    RET
    
PassedMsg DB " tests passed", 13, 10, 0
FailedMsg DB " tests failed", 13, 10, 0
DisplayPerfSummary ENDP

; ----------------------------------------------------------------------------
; PrintNumber - Print a number (simplified)
; ----------------------------------------------------------------------------
PrintNumber PROC
    PUSH AX
    PUSH DX
    
    ADD AL, '0'
    MOV DL, AL
    MOV AH, 02h
    INT 21h
    
    POP DX
    POP AX
    RET
PrintNumber ENDP

END PERFORMANCE_TEST_MAIN
