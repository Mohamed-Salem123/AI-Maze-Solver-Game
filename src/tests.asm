; ============================================================================
; Maze Solver Game - Comprehensive Test Suite
; x86 Assembly (MASM) for DOS/DOSBox
; 
; This test suite validates core functionality of the maze solver game.
; It tests maze generation, pathfinding algorithms, collision detection,
; and other critical components.
;
; To run: Assemble and link this file, then execute in DOSBox
; ============================================================================

.MODEL SMALL
.STACK 1024

; ============================================================================
; TEST DATA SEGMENT
; ============================================================================

.DATA

; Test Results
TestsPassed     DW 0
TestsFailed     DW 0
CurrentTestNum  DW 0

; Test Messages
TestStartMsg    DB "Running Maze Solver Test Suite...", 13, 10, 0
TestPassMsg     DB "PASS", 0
TestFailMsg     DB "FAIL", 0
TestSummaryMsg  DB 13, 10, "Test Summary:", 13, 10, 0
TestPassedMsg   DB " tests passed", 13, 10, 0
TestFailedMsg   DB " tests failed", 13, 10, 0
AllPassMsg      DB "All tests passed!", 13, 10, 0

; Test Names
Test1Name       DB "Test 1: Validate maze size (valid)", 0
Test2Name       DB "Test 2: Validate maze size (too small)", 0
Test3Name       DB "Test 3: Validate maze size (too large)", 0
Test4Name       DB "Test 4: Initialize maze structure", 0
Test5Name       DB "Test 5: Wall encoding/decoding", 0
Test6Name       DB "Test 6: SetStartGoal", 0
Test7Name       DB "Test 7: Visited bit operations", 0
Test8Name       DB "Test 8: ClearAllVisited", 0
Test9Name       DB "Test 9: Maze generation 10x10", 0
Test10Name      DB "Test 10: Maze generation 15x15", 0
Test11Name      DB "Test 11: Maze generation 20x20", 0
Test12Name      DB "Test 12: PathExists validation", 0
Test13Name      DB "Test 13: GenerateMazeWithRetry", 0
Test14Name      DB "Test 14: Collision detection North", 0
Test15Name      DB "Test 15: Collision detection South", 0
Test16Name      DB "Test 16: Collision detection East", 0
Test17Name      DB "Test 17: Collision detection West", 0
Test18Name      DB "Test 18: Manhattan distance calculation", 0
Test19Name      DB "Test 19: DFS pathfinding", 0
Test20Name      DB "Test 20: BFS pathfinding", 0
Test21Name      DB "Test 21: A* pathfinding", 0

; Known test maze (5x5 with predetermined solution)
TestMazeWidth   DB 5
TestMazeHeight  DB 5

; ============================================================================
; TEST CODE SEGMENT
; ============================================================================

.CODE

; ----------------------------------------------------------------------------
; TEST_MAIN - Test Suite Entry Point
; ----------------------------------------------------------------------------
TEST_MAIN PROC
    ; Initialize data segment
    MOV AX, @DATA
    MOV DS, AX
    
    ; Display test start message
    LEA DX, TestStartMsg
    MOV AH, 09h
    INT 21h
    
    ; Initialize test counters
    MOV TestsPassed, 0
    MOV TestsFailed, 0
    MOV CurrentTestNum, 0
    
    ; Run all unit tests
    CALL RunUnitTests
    
    ; Run collision detection tests
    CALL RunCollisionTests
    
    ; Run pathfinding algorithm tests
    CALL RunPathfindingTests
    
    ; Display test summary
    CALL DisplayTestSummary
    
    ; Exit to DOS
    MOV AH, 4Ch
    MOV AL, 0
    INT 21h
TEST_MAIN ENDP

; ============================================================================
; UNIT TESTS FOR CORE FUNCTIONS
; ============================================================================

; ----------------------------------------------------------------------------
; RunUnitTests - Execute all unit tests for core maze functions
; Input:  None
; Output: TestsPassed and TestsFailed updated
; Destroys: AX, BX, CX, DX
; ----------------------------------------------------------------------------
RunUnitTests PROC
    PUSH SI
    PUSH DI
    
    ; Test 1: Validate maze size (valid size)
    INC CurrentTestNum
    LEA SI, Test1Name
    CALL PrintTestName
    
    MOV AL, 15
    MOV AH, 15
    CALL ValidateMazeSize
    JC Test1_Fail
    CALL RecordPass
    JMP Test2
Test1_Fail:
    CALL RecordFail
    
Test2:
    ; Test 2: Validate maze size (invalid size - too small)
    INC CurrentTestNum
    LEA SI, Test2Name
    CALL PrintTestName
    
    MOV AL, 5
    MOV AH, 5
    CALL ValidateMazeSize
    JNC Test2_Fail              ; Should fail (carry should be set)
    CALL RecordPass
    JMP Test3
Test2_Fail:
    CALL RecordFail
    
Test3:
    ; Test 3: Validate maze size (invalid size - too large)
    INC CurrentTestNum
    LEA SI, Test3Name
    CALL PrintTestName
    
    MOV AL, 25
    MOV AH, 25
    CALL ValidateMazeSize
    JNC Test3_Fail              ; Should fail (carry should be set)
    CALL RecordPass
    JMP Test4
Test3_Fail:
    CALL RecordFail
    
Test4:
    ; Test 4: Initialize maze and check dimensions
    INC CurrentTestNum
    LEA SI, Test4Name
    CALL PrintTestName
    
    MOV AL, 15
    MOV AH, 15
    CALL InitializeMaze
    JC Test4_Fail
    CMP CurrentMaze.Width, 15
    JNE Test4_Fail
    CMP CurrentMaze.Height, 15
    JNE Test4_Fail
    CALL RecordPass
    JMP Test5
Test4_Fail:
    CALL RecordFail
    
Test5:
    ; Test 5: Check wall encoding/decoding
    INC CurrentTestNum
    LEA SI, Test5Name
    CALL PrintTestName
    
    ; Initialize a test maze
    MOV AL, 10
    MOV AH, 10
    CALL InitializeMaze
    JC Test5_Fail
    
    ; Check that cell (0,0) has all walls initially
    MOV AL, 0
    MOV AH, 0
    CALL GetWallState
    CMP AL, 0Fh                 ; Should have all 4 walls
    JNE Test5_Fail
    
    ; Clear North wall and verify
    MOV AL, 0
    MOV AH, 0
    MOV CL, 0                   ; North direction
    CALL ClearWall
    
    MOV AL, 0
    MOV AH, 0
    CALL GetWallState
    TEST AL, WALL_NORTH
    JNZ Test5_Fail              ; North wall should be cleared
    
    CALL RecordPass
    JMP Test6
Test5_Fail:
    CALL RecordFail
    
Test6:
    ; Test 6: Test SetStartGoal
    INC CurrentTestNum
    LEA SI, Test6Name
    CALL PrintTestName
    
    MOV AL, 15
    MOV AH, 15
    CALL InitializeMaze
    JC Test6_Fail
    
    MOV AL, 0                   ; Start at (0,0)
    MOV AH, 0
    MOV DL, 14                  ; Goal at (14,14)
    MOV DH, 14
    CALL SetStartGoal
    JC Test6_Fail
    CMP CurrentMaze.StartX, 0
    JNE Test6_Fail
    CMP CurrentMaze.GoalX, 14
    JNE Test6_Fail
    CMP Player.PosX, 0
    JNE Test6_Fail
    CMP Player.PosY, 0
    JNE Test6_Fail
    CALL RecordPass
    JMP Test7
Test6_Fail:
    CALL RecordFail
    
Test7:
    ; Test 7: Test visited bit operations
    INC CurrentTestNum
    LEA SI, Test7Name
    CALL PrintTestName
    
    CALL ClearAllVisited
    
    ; Mark cell (5,5) as visited
    MOV AL, 5
    MOV AH, 5
    CALL MarkVisited
    
    ; Check if it's visited
    MOV AL, 5
    MOV AH, 5
    CALL IsVisited
    JNZ Test7_Fail              ; Should be visited (ZF=1 means visited)
    
    CALL RecordPass
    JMP Test8
Test7_Fail:
    CALL RecordFail
    
Test8:
    ; Test 8: Test ClearAllVisited
    INC CurrentTestNum
    LEA SI, Test8Name
    CALL PrintTestName
    
    ; Mark several cells as visited
    MOV AL, 3
    MOV AH, 3
    CALL MarkVisited
    MOV AL, 7
    MOV AH, 7
    CALL MarkVisited
    
    ; Clear all visited flags
    CALL ClearAllVisited
    
    ; Check that cells are no longer visited
    MOV AL, 3
    MOV AH, 3
    CALL IsVisited
    JZ Test8_Fail               ; Should NOT be visited (ZF=0 means not visited)
    
    MOV AL, 7
    MOV AH, 7
    CALL IsVisited
    JZ Test8_Fail               ; Should NOT be visited
    
    CALL RecordPass
    JMP Test9
Test8_Fail:
    CALL RecordFail
    
Test9:
    ; Test 9: Test maze generation (10x10)
    INC CurrentTestNum
    LEA SI, Test9Name
    CALL PrintTestName
    
    MOV AL, 10
    MOV AH, 10
    CALL GenerateMaze
    JC Test9_Fail
    CMP CurrentMaze.Width, 10
    JNE Test9_Fail
    CMP CurrentMaze.Height, 10
    JNE Test9_Fail
    ; Verify start and goal are set
    CMP CurrentMaze.StartX, 0
    JNE Test9_Fail
    CMP CurrentMaze.GoalX, 9
    JNE Test9_Fail
    CALL RecordPass
    JMP Test10
Test9_Fail:
    CALL RecordFail
    
Test10:
    ; Test 10: Test maze generation (15x15)
    INC CurrentTestNum
    LEA SI, Test10Name
    CALL PrintTestName
    
    MOV AL, 15
    MOV AH, 15
    CALL GenerateMaze
    JC Test10_Fail
    CMP CurrentMaze.Width, 15
    JNE Test10_Fail
    CMP CurrentMaze.Height, 15
    JNE Test10_Fail
    CALL RecordPass
    JMP Test11
Test10_Fail:
    CALL RecordFail
    
Test11:
    ; Test 11: Test maze generation (20x20)
    INC CurrentTestNum
    LEA SI, Test11Name
    CALL PrintTestName
    
    MOV AL, 20
    MOV AH, 20
    CALL GenerateMaze
    JC Test11_Fail
    CMP CurrentMaze.Width, 20
    JNE Test11_Fail
    CMP CurrentMaze.Height, 20
    JNE Test11_Fail
    CALL RecordPass
    JMP Test12
Test11_Fail:
    CALL RecordFail
    
Test12:
    ; Test 12: Test PathExists on generated maze
    INC CurrentTestNum
    LEA SI, Test12Name
    CALL PrintTestName
    
    MOV AL, 15
    MOV AH, 15
    CALL GenerateMaze
    JC Test12_Fail
    CALL PathExists
    JC Test12_Fail              ; Path should exist
    CALL RecordPass
    JMP Test13
Test12_Fail:
    CALL RecordFail
    
Test13:
    ; Test 13: Test GenerateMazeWithRetry
    INC CurrentTestNum
    LEA SI, Test13Name
    CALL PrintTestName
    
    MOV AL, 15
    MOV AH, 15
    CALL GenerateMazeWithRetry
    JC Test13_Fail
    CMP CurrentMaze.Width, 15
    JNE Test13_Fail
    CMP CurrentMaze.Height, 15
    JNE Test13_Fail
    ; Verify path exists
    CALL PathExists
    JC Test13_Fail
    CALL RecordPass
    JMP TestUnitEnd
Test13_Fail:
    CALL RecordFail
    
TestUnitEnd:
    POP DI
    POP SI
    RET
RunUnitTests ENDP

; ============================================================================
; COLLISION DETECTION TESTS
; ============================================================================

; ----------------------------------------------------------------------------
; RunCollisionTests - Test collision detection in all directions
; Input:  None
; Output: TestsPassed and TestsFailed updated
; Destroys: AX, BX, CX, DX
; ----------------------------------------------------------------------------
RunCollisionTests PROC
    PUSH SI
    PUSH DI
    
    ; Create a simple test maze with known walls
    MOV AL, 10
    MOV AH, 10
    CALL InitializeMaze
    JC CollTest_End
    
    ; Set player at position (5,5)
    MOV Player.PosX, 5
    MOV Player.PosY, 5
    
    ; Test 14: Collision detection North
    INC CurrentTestNum
    LEA SI, Test14Name
    CALL PrintTestName
    
    ; Cell (5,5) should have North wall initially (all walls set)
    MOV AL, 5
    MOV AH, 5
    MOV CL, 0                   ; North direction
    CALL HasWall
    JZ Test14_Fail              ; Wall should exist (ZF=1 means wall exists)
    CALL RecordPass
    JMP Test15
Test14_Fail:
    CALL RecordFail
    
Test15:
    ; Test 15: Collision detection South
    INC CurrentTestNum
    LEA SI, Test15Name
    CALL PrintTestName
    
    MOV AL, 5
    MOV AH, 5
    MOV CL, 1                   ; South direction
    CALL HasWall
    JZ Test15_Fail              ; Wall should exist
    CALL RecordPass
    JMP Test16
Test15_Fail:
    CALL RecordFail
    
Test16:
    ; Test 16: Collision detection East
    INC CurrentTestNum
    LEA SI, Test16Name
    CALL PrintTestName
    
    MOV AL, 5
    MOV AH, 5
    MOV CL, 2                   ; East direction
    CALL HasWall
    JZ Test16_Fail              ; Wall should exist
    CALL RecordPass
    JMP Test17
Test17_Fail:
    CALL RecordFail
    
Test17:
    ; Test 17: Collision detection West
    INC CurrentTestNum
    LEA SI, Test17Name
    CALL PrintTestName
    
    MOV AL, 5
    MOV AH, 5
    MOV CL, 3                   ; West direction
    CALL HasWall
    JZ Test17_Fail              ; Wall should exist
    CALL RecordPass
    JMP CollTest_End
Test17_Fail:
    CALL RecordFail
    
CollTest_End:
    POP DI
    POP SI
    RET
RunCollisionTests ENDP

; ============================================================================
; PATHFINDING ALGORITHM TESTS
; ============================================================================

; ----------------------------------------------------------------------------
; RunPathfindingTests - Test all pathfinding algorithms
; Input:  None
; Output: TestsPassed and TestsFailed updated
; Destroys: AX, BX, CX, DX
; ----------------------------------------------------------------------------
RunPathfindingTests PROC
    PUSH SI
    PUSH DI
    
    ; Test 18: Manhattan distance calculation
    INC CurrentTestNum
    LEA SI, Test18Name
    CALL PrintTestName
    
    ; Test distance from (0,0) to (3,4) should be 7
    MOV AX, 0                   ; x1 = 0
    MOV BX, 0                   ; y1 = 0
    MOV CX, 3                   ; x2 = 3
    MOV DX, 4                   ; y2 = 4
    CALL ManhattanDistance
    CMP AX, 7
    JNE Test18_Fail
    
    ; Test distance from (5,5) to (5,5) should be 0
    MOV AX, 5
    MOV BX, 5
    MOV CX, 5
    MOV DX, 5
    CALL ManhattanDistance
    CMP AX, 0
    JNE Test18_Fail
    
    ; Test distance from (10,10) to (5,5) should be 10
    MOV AX, 10
    MOV BX, 10
    MOV CX, 5
    MOV DX, 5
    CALL ManhattanDistance
    CMP AX, 10
    JNE Test18_Fail
    
    CALL RecordPass
    JMP Test19
Test18_Fail:
    CALL RecordFail
    
Test19:
    ; Test 19: DFS pathfinding
    INC CurrentTestNum
    LEA SI, Test19Name
    CALL PrintTestName
    
    ; Generate a small maze
    MOV AL, 10
    MOV AH, 10
    CALL GenerateMazeWithRetry
    JC Test19_Fail
    
    ; Run DFS solver
    MOV AL, CurrentMaze.StartX
    MOV AH, CurrentMaze.StartY
    MOV DL, CurrentMaze.GoalX
    MOV DH, CurrentMaze.GoalY
    CALL DFS_Solve
    JC Test19_Fail              ; Should find a path
    
    ; Verify path length is > 0
    CMP Logger.PathLength, 0
    JE Test19_Fail
    
    CALL RecordPass
    JMP Test20
Test19_Fail:
    CALL RecordFail
    
Test20:
    ; Test 20: BFS pathfinding
    INC CurrentTestNum
    LEA SI, Test20Name
    CALL PrintTestName
    
    ; Use the same maze
    MOV AL, CurrentMaze.StartX
    MOV AH, CurrentMaze.StartY
    MOV DL, CurrentMaze.GoalX
    MOV DH, CurrentMaze.GoalY
    CALL BFS_Solve
    JC Test20_Fail              ; Should find a path
    
    ; Verify path length is > 0
    CMP Logger.PathLength, 0
    JE Test20_Fail
    
    CALL RecordPass
    JMP Test21
Test20_Fail:
    CALL RecordFail
    
Test21:
    ; Test 21: A* pathfinding
    INC CurrentTestNum
    LEA SI, Test21Name
    CALL PrintTestName
    
    ; Use the same maze
    MOV AL, CurrentMaze.StartX
    MOV AH, CurrentMaze.StartY
    MOV DL, CurrentMaze.GoalX
    MOV DH, CurrentMaze.GoalY
    CALL AStar_Solve
    JC Test21_Fail              ; Should find a path
    
    ; Verify path length is > 0
    CMP Logger.PathLength, 0
    JE Test21_Fail
    
    ; A* should explore fewer or equal nodes than BFS for optimal path
    ; (This is a heuristic check, not always guaranteed in all cases)
    
    CALL RecordPass
    JMP PathTest_End
Test21_Fail:
    CALL RecordFail
    
PathTest_End:
    POP DI
    POP SI
    RET
RunPathfindingTests ENDP

; ============================================================================
; TEST UTILITY PROCEDURES
; ============================================================================

; ----------------------------------------------------------------------------
; PrintTestName - Print the name of the current test
; Input:  SI = pointer to test name string
; Output: Test name printed to console
; Destroys: AX, DX
; ----------------------------------------------------------------------------
PrintTestName PROC
    PUSH AX
    PUSH DX
    PUSH SI
    
    ; Print test number
    MOV AX, CurrentTestNum
    CALL PrintNumber
    
    ; Print ": "
    MOV DL, ':'
    MOV AH, 02h
    INT 21h
    MOV DL, ' '
    INT 21h
    
    ; Print test name
    MOV DX, SI
    MOV AH, 09h
    INT 21h
    
    ; Print " ... "
    LEA DX, TestDots
    MOV AH, 09h
    INT 21h
    
    POP SI
    POP DX
    POP AX
    RET
    
TestDots DB " ... ", 0
PrintTestName ENDP

; ----------------------------------------------------------------------------
; RecordPass - Record a test pass
; Input:  None
; Output: TestsPassed incremented, "PASS" printed
; Destroys: AX, DX
; ----------------------------------------------------------------------------
RecordPass PROC
    PUSH AX
    PUSH DX
    
    INC TestsPassed
    
    LEA DX, TestPassMsg
    MOV AH, 09h
    INT 21h
    
    ; Print newline
    MOV DL, 13
    MOV AH, 02h
    INT 21h
    MOV DL, 10
    INT 21h
    
    POP DX
    POP AX
    RET
RecordPass ENDP

; ----------------------------------------------------------------------------
; RecordFail - Record a test failure
; Input:  None
; Output: TestsFailed incremented, "FAIL" printed
; Destroys: AX, DX
; ----------------------------------------------------------------------------
RecordFail PROC
    PUSH AX
    PUSH DX
    
    INC TestsFailed
    
    LEA DX, TestFailMsg
    MOV AH, 09h
    INT 21h
    
    ; Print newline
    MOV DL, 13
    MOV AH, 02h
    INT 21h
    MOV DL, 10
    INT 21h
    
    POP DX
    POP AX
    RET
RecordFail ENDP

; ----------------------------------------------------------------------------
; DisplayTestSummary - Display final test results
; Input:  None
; Output: Test summary printed to console
; Destroys: AX, DX
; ----------------------------------------------------------------------------
DisplayTestSummary PROC
    PUSH AX
    PUSH DX
    
    ; Print summary header
    LEA DX, TestSummaryMsg
    MOV AH, 09h
    INT 21h
    
    ; Print number of tests passed
    MOV AX, TestsPassed
    CALL PrintNumber
    LEA DX, TestPassedMsg
    MOV AH, 09h
    INT 21h
    
    ; Print number of tests failed
    MOV AX, TestsFailed
    CALL PrintNumber
    LEA DX, TestFailedMsg
    MOV AH, 09h
    INT 21h
    
    ; If all tests passed, print special message
    CMP TestsFailed, 0
    JNE Summary_End
    LEA DX, AllPassMsg
    MOV AH, 09h
    INT 21h
    
Summary_End:
    POP DX
    POP AX
    RET
DisplayTestSummary ENDP

; ----------------------------------------------------------------------------
; PrintNumber - Print a 16-bit number in decimal
; Input:  AX = number to print
; Output: Number printed to console
; Destroys: AX, BX, CX, DX
; ----------------------------------------------------------------------------
PrintNumber PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Handle zero case
    CMP AX, 0
    JNE PrintNum_NotZero
    MOV DL, '0'
    MOV AH, 02h
    INT 21h
    JMP PrintNum_End
    
PrintNum_NotZero:
    ; Convert number to string (reverse order)
    MOV CX, 0                   ; Digit counter
    MOV BX, 10                  ; Divisor
    
PrintNum_Loop:
    XOR DX, DX                  ; Clear DX for division
    DIV BX                      ; AX = AX / 10, DX = AX % 10
    PUSH DX                     ; Save digit
    INC CX                      ; Increment digit count
    CMP AX, 0
    JNE PrintNum_Loop
    
    ; Print digits in correct order
PrintNum_Print:
    POP DX                      ; Get digit
    ADD DL, '0'                 ; Convert to ASCII
    MOV AH, 02h
    INT 21h
    LOOP PrintNum_Print
    
PrintNum_End:
    POP DX
    POP CX
    POP BX
    POP AX
    RET
PrintNumber ENDP

; ============================================================================
; END OF TEST SUITE
; ============================================================================

END TEST_MAIN
