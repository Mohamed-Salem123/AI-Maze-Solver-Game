; ============================================================================
; Maze Solver Game - Main Entry Point
; x86 Assembly (MASM) for DOS/DOSBox
; 
; PERFORMANCE OPTIMIZATIONS (Task 18.1):
; - Lookup tables for Y*Width calculations (common maze sizes: 10, 15, 20)
; - Bit shift optimization in WriteCharToBuffer (row*80 = row<<6 + row<<4)
; - PowerOf2 lookup table for bit masking operations
; - Reduced memory access in IsVisited/MarkVisited procedures
; - Optimized FrameDelay for better responsiveness
; - Direct memory writes where possible (combined char+attribute writes)
; ============================================================================

.MODEL SMALL
.STACK 1024

; ============================================================================
; CONSTANT DEFINITIONS
; ============================================================================

; Maze Size Constants
MAZE_MIN_SIZE       EQU 10
MAZE_MAX_SIZE       EQU 20
MAZE_DEFAULT_WIDTH  EQU 15
MAZE_DEFAULT_HEIGHT EQU 15

; Error Codes
ERR_NONE            EQU 0
ERR_MEMORY          EQU 1
ERR_INVALID_SIZE    EQU 2
ERR_NO_SOLUTION     EQU 3
ERR_STACK_OVERFLOW  EQU 4
ERR_KEYBOARD        EQU 5
ERR_QUEUE_FULL      EQU 6
ERR_QUEUE_EMPTY     EQU 7
ERR_BOUNDS          EQU 8
ERR_ITER_LIMIT      EQU 9

; Key Mappings
KEY_UP              EQU 48h     ; Arrow Up
KEY_DOWN            EQU 50h     ; Arrow Down
KEY_LEFT            EQU 4Bh     ; Arrow Left
KEY_RIGHT           EQU 4Dh     ; Arrow Right
KEY_W               EQU 77h     ; W key
KEY_A               EQU 61h     ; A key
KEY_S               EQU 73h     ; S key
KEY_D               EQU 64h     ; D key
KEY_H               EQU 68h     ; H key (Hint)
KEY_SPACE           EQU 20h     ; Space (Toggle AI)
KEY_ESC             EQU 1Bh     ; ESC (Exit)
KEY_R               EQU 72h     ; R key (Restart)
KEY_DEBUG           EQU 44h     ; D key (Debug mode)
KEY_M               EQU 6Dh     ; M key (Mute/Toggle Sound)
KEY_PLUS            EQU 2Bh     ; + key (Increase AI speed)
KEY_MINUS           EQU 2Dh     ; - key (Decrease AI speed)
KEY_TAB             EQU 09h     ; Tab key (Show statistics)

; Direction Constants
DIR_UP              EQU 0
DIR_DOWN            EQU 1
DIR_LEFT            EQU 2
DIR_RIGHT           EQU 3

; Wall Bit Flags
WALL_NORTH          EQU 01h     ; Bit 0
WALL_SOUTH          EQU 02h     ; Bit 1
WALL_EAST           EQU 04h     ; Bit 2
WALL_WEST           EQU 08h     ; Bit 3
CELL_VISITED        EQU 10h     ; Bit 4
CELL_PATH           EQU 20h     ; Bit 5
CELL_AI_EXPLORED    EQU 40h     ; Bit 6

; Game State Constants
STATE_MENU          EQU 0
STATE_PLAYING       EQU 1
STATE_AI_ASSIST     EQU 2
STATE_AI_SOLVE      EQU 3
STATE_PAUSED        EQU 4
STATE_COMPLETED     EQU 5
STATE_EXIT          EQU 6

; Algorithm Selection
ALGO_DFS            EQU 0
ALGO_BFS            EQU 1
ALGO_ASTAR          EQU 2

; Display Mode
DISPLAY_TEXT        EQU 0
DISPLAY_VGA         EQU 1

; Buffer Sizes
VIDEO_BUFFER_SIZE   EQU 4000    ; 80x25x2 bytes
DFS_STACK_SIZE      EQU 800     ; Max 400 positions x 2 bytes
BFS_QUEUE_SIZE      EQU 800     ; Max 400 positions x 2 bytes
PATH_BUFFER_SIZE    EQU 400     ; Max nodes
VISITED_BITS_SIZE   EQU 50      ; 400 cells / 8 bits = 50 bytes

; ASCII Characters for Rendering
CHAR_WALL           EQU 0DBh    ; █
CHAR_PATH           EQU 20h     ; Space
CHAR_PLAYER         EQU 40h     ; @
CHAR_GOAL           EQU 2Ah     ; *
CHAR_AI_EXPLORED    EQU 2Eh     ; .
CHAR_AI_PATH        EQU 2Bh     ; +

; ============================================================================
; DATA SEGMENT
; ============================================================================

.DATA

; ----------------------------------------------------------------------------
; MazeData Structure
; ----------------------------------------------------------------------------
MazeData STRUC
    Width       DB ?
    Height      DB ?
    StartX      DB ?
    StartY      DB ?
    GoalX       DB ?
    GoalY       DB ?
    Grid        DB MAZE_MAX_SIZE * MAZE_MAX_SIZE DUP(?)
MazeData ENDS

CurrentMaze MazeData <>

; ----------------------------------------------------------------------------
; PlayerState Structure
; ----------------------------------------------------------------------------
PlayerState STRUC
    PosX        DB ?            ; Current X coordinate
    PosY        DB ?            ; Current Y coordinate
    Steps       DW ?            ; Total steps taken
    Hints       DB ?            ; Hints used
    Mode        DB ?            ; 0=Manual, 1=AI assist, 2=AI auto
PlayerState ENDS

Player PlayerState <>

; ----------------------------------------------------------------------------
; PathNode Structure (for AI pathfinding)
; ----------------------------------------------------------------------------
PathNode STRUC
    X           DB ?            ; X coordinate
    Y           DB ?            ; Y coordinate
    ParentIdx   DW ?            ; Index of parent node
    GScore      DW ?            ; Cost from start (A*)
    FScore      DW ?            ; Total cost (A*)
PathNode ENDS

PathBuffer PathNode PATH_BUFFER_SIZE DUP(<>)

; ----------------------------------------------------------------------------
; DebugLog Structure
; ----------------------------------------------------------------------------
DebugLog STRUC
    AlgorithmUsed   DB ?        ; 0=DFS, 1=BFS, 2=A*
    NodesExplored   DW ?        ; Total nodes visited
    PathLength      DW ?        ; Solution path length
    TimeElapsed     DD ?        ; CPU cycles or timer ticks
    PlayerSteps     DW ?        ; Steps taken by player
    HintsUsed       DB ?        ; Number of hints requested
DebugLog ENDS

Logger DebugLog <>

; ----------------------------------------------------------------------------
; Game State Variables
; ----------------------------------------------------------------------------
GameState       DB STATE_MENU
SelectedAlgo    DB ALGO_DFS
DisplayMode     DB DISPLAY_TEXT
DebugMode       DB 0

; ----------------------------------------------------------------------------
; Memory Buffers
; ----------------------------------------------------------------------------
VideoBuffer     DB VIDEO_BUFFER_SIZE DUP(0)
DFSStack        DB DFS_STACK_SIZE DUP(?)
StackPtr        DW 0
BFSQueue        DB BFS_QUEUE_SIZE DUP(?)
QueueHead       DW 0
QueueTail       DW 0
VisitedBits     DB VISITED_BITS_SIZE DUP(0)

; ----------------------------------------------------------------------------
; Optimization: Lookup Tables for Performance
; ----------------------------------------------------------------------------
; Multiplication lookup table for Y * Width (for common maze sizes)
; Pre-computed for widths 10, 15, 20
MulTable10      DW 0, 10, 20, 30, 40, 50, 60, 70, 80, 90
                DW 100, 110, 120, 130, 140, 150, 160, 170, 180, 190
MulTable15      DW 0, 15, 30, 45, 60, 75, 90, 105, 120, 135
                DW 150, 165, 180, 195, 210, 225, 240, 255, 270, 285
MulTable20      DW 0, 20, 40, 60, 80, 100, 120, 140, 160, 180
                DW 200, 220, 240, 260, 280, 300, 320, 340, 360, 380

; Bit shift lookup for powers of 2
PowerOf2Table   DB 1, 2, 4, 8, 16, 32, 64, 128

; ----------------------------------------------------------------------------
; Timer Variables
; ----------------------------------------------------------------------------
StartTime       DD 0
EndTime         DD 0

; ----------------------------------------------------------------------------
; Configuration Variables
; ----------------------------------------------------------------------------
ConfigWidth     DB MAZE_DEFAULT_WIDTH
ConfigHeight    DB MAZE_DEFAULT_HEIGHT
ConfigSound     DB 1            ; 1 = sound enabled, 0 = muted

; ----------------------------------------------------------------------------
; User Experience Enhancements (Task 18.2)
; ----------------------------------------------------------------------------
AISpeed         DB 1            ; 0=slow (500ms), 1=medium (250ms), 2=fast (100ms)
AIDelayTable    DW 9000, 4500, 1800  ; Delay values for slow/medium/fast
ShowStatistics  DB 0            ; 1 = show stats screen after completion
AnimationFrame  DB 0            ; Current animation frame counter

; ----------------------------------------------------------------------------
; Error Handling
; ----------------------------------------------------------------------------
LastError       DB ERR_NONE

; ============================================================================
; CODE SEGMENT
; ============================================================================

.CODE

; ----------------------------------------------------------------------------
; MAIN - Program Entry Point
; ----------------------------------------------------------------------------
MAIN PROC
    ; Initialize data segment
    MOV AX, @DATA
    MOV DS, AX
    
    ; Initialize all game systems
    CALL InitializeGame
    JC Main_Error
    
    ; Display configuration menu
    CALL DisplayMenu
    
    ; Generate initial maze
    CALL NewMaze
    JC Main_Error
    
    ; Set initial game state
    MOV GameState, STATE_PLAYING
    
    ; Start game timer
    CALL StartTimer
    
Main_GameLoop:
    ; Check if we should exit
    CMP GameState, STATE_EXIT
    JE Main_Cleanup
    
    ; Process input
    CALL HandleInput
    
    ; Update game logic based on state
    CALL UpdateGameLogic
    
    ; Run AI if in AI mode
    CALL UpdateAI
    
    ; Render frame
    CALL RenderFrame
    
    ; Update message timeout
    CALL UpdateMessageTimeout
    
    ; Small delay for frame timing (approximately 60 FPS)
    CALL FrameDelay
    
    ; Continue loop
    JMP Main_GameLoop
    
Main_Cleanup:
    ; Cleanup and exit
    CALL ShutdownGame
    
    ; Exit to DOS
    MOV AH, 4Ch
    MOV AL, 0
    INT 21h
    
Main_Error:
    ; Display error and exit
    CALL HandleError
    MOV AH, 4Ch
    MOV AL, 1               ; Exit with error code
    INT 21h
MAIN ENDP

; ============================================================================
; MAZE DATA STRUCTURE PROCEDURES
; ============================================================================

; ----------------------------------------------------------------------------
; GetCellOffset - Calculate memory offset for a cell in the maze grid
; OPTIMIZED: Uses lookup tables for common maze sizes
; Input:  AL = X coordinate, AH = Y coordinate
; Output: BX = offset into Grid array
; Destroys: AX, BX
; ----------------------------------------------------------------------------
GetCellOffset PROC
    PUSH CX
    PUSH SI
    
    ; Offset = Y * Width + X
    ; Optimization: Use lookup table for common widths (10, 15, 20)
    MOV CL, CurrentMaze.Width
    MOV BL, AH                  ; BL = Y
    MOV BH, 0                   ; BX = Y
    
    ; Check for common widths and use lookup table
    CMP CL, 10
    JE GetOffset_Width10
    CMP CL, 15
    JE GetOffset_Width15
    CMP CL, 20
    JE GetOffset_Width20
    
    ; Fallback to multiplication for non-standard widths
    MOV CH, 0                   ; CX = Width
    PUSH AX
    MOV AX, BX                  ; AX = Y
    MUL CX                      ; AX = Y * Width
    MOV BX, AX                  ; BX = Y * Width
    POP AX
    JMP GetOffset_AddX
    
GetOffset_Width10:
    ; Use lookup table for width 10
    SHL BX, 1                   ; BX = Y * 2 (word offset)
    LEA SI, MulTable10
    ADD SI, BX
    MOV BX, [SI]                ; BX = Y * 10
    JMP GetOffset_AddX
    
GetOffset_Width15:
    ; Use lookup table for width 15
    SHL BX, 1                   ; BX = Y * 2 (word offset)
    LEA SI, MulTable15
    ADD SI, BX
    MOV BX, [SI]                ; BX = Y * 15
    JMP GetOffset_AddX
    
GetOffset_Width20:
    ; Use lookup table for width 20
    SHL BX, 1                   ; BX = Y * 2 (word offset)
    LEA SI, MulTable20
    ADD SI, BX
    MOV BX, [SI]                ; BX = Y * 20
    
GetOffset_AddX:
    ; Add X coordinate
    MOV AH, 0                   ; AX = X
    ADD BX, AX                  ; BX = Y * Width + X
    
    POP SI
    POP CX
    RET
GetCellOffset ENDP

; ----------------------------------------------------------------------------
; GetWallState - Get wall flags for a specific cell
; Input:  AL = X coordinate, AH = Y coordinate
; Output: AL = wall flags byte (bits 0-3 = walls, bits 4-7 = flags)
; Destroys: BX
; ----------------------------------------------------------------------------
GetWallState PROC
    PUSH BX
    
    CALL GetCellOffset          ; BX = offset
    LEA BX, CurrentMaze.Grid
    ADD BX, BX                  ; Adjust for actual offset
    MOV AL, [BX]                ; AL = cell data
    
    POP BX
    RET
GetWallState ENDP

; ----------------------------------------------------------------------------
; SetWallState - Set wall flags for a specific cell
; Input:  AL = X coordinate, AH = Y coordinate, DL = wall flags byte
; Output: None
; Destroys: BX
; ----------------------------------------------------------------------------
SetWallState PROC
    PUSH BX
    PUSH AX
    
    CALL GetCellOffset          ; BX = offset
    LEA BX, CurrentMaze.Grid
    ADD BX, BX                  ; Adjust for actual offset
    MOV [BX], DL                ; Store wall flags
    
    POP AX
    POP BX
    RET
SetWallState ENDP

; ----------------------------------------------------------------------------
; HasWall - Check if a specific wall exists in a cell
; Input:  AL = X coordinate, AH = Y coordinate, CL = wall direction
;         (0=North, 1=South, 2=East, 3=West)
; Output: ZF = 1 if wall exists, ZF = 0 if no wall
; Destroys: BX, DL
; ----------------------------------------------------------------------------
HasWall PROC
    PUSH AX
    PUSH CX
    
    CALL GetWallState           ; AL = cell flags
    
    ; Create bit mask based on direction
    MOV DL, 1
    SHL DL, CL                  ; DL = 1 << direction
    
    TEST AL, DL                 ; Test if wall bit is set
    
    POP CX
    POP AX
    RET
HasWall ENDP

; ----------------------------------------------------------------------------
; SetWall - Set a specific wall in a cell
; Input:  AL = X coordinate, AH = Y coordinate, CL = wall direction
;         (0=North, 1=South, 2=East, 3=West)
; Output: None
; Destroys: BX, DL
; ----------------------------------------------------------------------------
SetWall PROC
    PUSH AX
    PUSH CX
    PUSH DX
    
    ; Get current wall state
    CALL GetWallState           ; AL = current flags
    MOV DL, AL                  ; DL = current flags
    
    ; Create bit mask
    MOV AL, 1
    MOV CL, CL                  ; Ensure CL has direction
    SHL AL, CL                  ; AL = 1 << direction
    
    ; Set the wall bit
    OR DL, AL                   ; DL = flags | wall_bit
    
    ; Restore coordinates and set wall state
    POP AX                      ; Get original DX
    PUSH AX                     ; Save it again
    POP DX
    POP CX
    POP AX
    PUSH AX
    PUSH CX
    PUSH DX
    
    ; Now set the wall state
    MOV AL, [BP-2]              ; Get X from stack
    MOV AH, [BP-1]              ; Get Y from stack
    ; DL already has new flags
    CALL SetWallState
    
    POP DX
    POP CX
    POP AX
    RET
SetWall ENDP

; ----------------------------------------------------------------------------
; ClearWall - Clear a specific wall in a cell
; Input:  AL = X coordinate, AH = Y coordinate, CL = wall direction
;         (0=North, 1=South, 2=East, 3=West)
; Output: None
; Destroys: BX, DL
; ----------------------------------------------------------------------------
ClearWall PROC
    PUSH AX
    PUSH CX
    PUSH DX
    
    ; Get current wall state
    CALL GetWallState           ; AL = current flags
    MOV DL, AL                  ; DL = current flags
    
    ; Create bit mask
    MOV AL, 1
    SHL AL, CL                  ; AL = 1 << direction
    NOT AL                      ; AL = ~(1 << direction)
    
    ; Clear the wall bit
    AND DL, AL                  ; DL = flags & ~wall_bit
    
    ; Set the wall state
    POP AX                      ; Get original DX
    PUSH AX
    POP DX
    POP CX
    POP AX
    PUSH AX
    PUSH CX
    PUSH DX
    
    CALL SetWallState
    
    POP DX
    POP CX
    POP AX
    RET
ClearWall ENDP

; ============================================================================
; VISITED CELL TRACKING (BITMASK OPERATIONS)
; ============================================================================

; ----------------------------------------------------------------------------
; GetCellIndex - Calculate linear index for a cell
; Input:  AL = X coordinate, AH = Y coordinate
; Output: AX = cell index (0-399)
; Destroys: None
; ----------------------------------------------------------------------------
GetCellIndex PROC
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Index = Y * Width + X
    MOV BL, AH                  ; BL = Y
    MOV BH, 0                   ; BX = Y
    MOV CL, CurrentMaze.Width   ; CL = Width
    MOV CH, 0
    
    PUSH AX
    MOV AX, BX                  ; AX = Y
    MUL CX                      ; AX = Y * Width
    MOV BX, AX                  ; BX = Y * Width
    POP AX
    
    MOV AH, 0                   ; AX = X
    ADD AX, BX                  ; AX = Y * Width + X
    
    POP DX
    POP CX
    POP BX
    RET
GetCellIndex ENDP

; ----------------------------------------------------------------------------
; IsVisited - Check if a cell has been visited
; OPTIMIZED: Reduced memory access and register usage
; Input:  AL = X coordinate, AH = Y coordinate
; Output: ZF = 1 if visited, ZF = 0 if not visited
; Destroys: BX, CX
; ----------------------------------------------------------------------------
IsVisited PROC
    PUSH AX
    PUSH DX
    
    CALL GetCellIndex           ; AX = cell index
    
    ; Calculate byte index and bit index
    MOV BX, AX
    MOV CL, AL
    SHR BX, 3                   ; BX = cell_index / 8 (byte index)
    AND CL, 7                   ; CL = cell_index % 8 (bit index)
    
    ; Use lookup table for bit mask (faster than shift)
    PUSH SI
    LEA SI, PowerOf2Table
    MOV CH, 0
    ADD SI, CX
    MOV AL, [SI]                ; AL = bit mask
    POP SI
    
    ; Test the bit - direct access without LEA
    MOV BX, OFFSET VisitedBits
    ADD BX, BX                  ; Adjust offset
    TEST BYTE PTR [BX], AL
    
    POP DX
    POP AX
    RET
IsVisited ENDP

; ----------------------------------------------------------------------------
; MarkVisited - Mark a cell as visited
; OPTIMIZED: Uses lookup table for bit mask
; Input:  AL = X coordinate, AH = Y coordinate
; Output: None
; Destroys: BX, CX
; ----------------------------------------------------------------------------
MarkVisited PROC
    PUSH AX
    PUSH DX
    
    CALL GetCellIndex           ; AX = cell index
    
    ; Calculate byte index and bit index
    MOV BX, AX
    MOV CL, AL
    SHR BX, 3                   ; BX = cell_index / 8 (byte index)
    AND CL, 7                   ; CL = cell_index % 8 (bit index)
    
    ; Use lookup table for bit mask (faster than shift)
    PUSH SI
    LEA SI, PowerOf2Table
    MOV CH, 0
    ADD SI, CX
    MOV AL, [SI]                ; AL = bit mask
    POP SI
    
    ; Set the bit - direct access
    MOV BX, OFFSET VisitedBits
    ADD BX, BX                  ; Adjust offset
    OR BYTE PTR [BX], AL
    
    POP DX
    POP AX
    RET
MarkVisited ENDP

; ----------------------------------------------------------------------------
; ClearVisited - Clear visited flag for a cell
; Input:  AL = X coordinate, AH = Y coordinate
; Output: None
; Destroys: BX, CX
; ----------------------------------------------------------------------------
ClearVisited PROC
    PUSH AX
    PUSH DX
    
    CALL GetCellIndex           ; AX = cell index
    
    ; Calculate byte index and bit index
    MOV BX, AX
    SHR BX, 3                   ; BX = cell_index / 8 (byte index)
    MOV CL, AL
    AND CL, 7                   ; CL = cell_index % 8 (bit index)
    
    ; Create bit mask
    MOV AL, 1
    SHL AL, CL                  ; AL = 1 << bit_index
    NOT AL                      ; AL = ~(1 << bit_index)
    
    ; Clear the bit
    LEA BX, VisitedBits
    ADD BX, BX                  ; Adjust offset
    AND BYTE PTR [BX], AL
    
    POP DX
    POP AX
    RET
ClearVisited ENDP

; ----------------------------------------------------------------------------
; ClearAllVisited - Clear all visited flags
; Input:  None
; Output: None
; Destroys: CX, DI
; ----------------------------------------------------------------------------
ClearAllVisited PROC
    PUSH AX
    PUSH ES
    
    ; Set ES to DS
    MOV AX, DS
    MOV ES, AX
    
    ; Clear VisitedBits array
    LEA DI, VisitedBits
    MOV CX, VISITED_BITS_SIZE
    XOR AL, AL
    REP STOSB
    
    POP ES
    POP AX
    RET
ClearAllVisited ENDP

; ============================================================================
; MAZE INITIALIZATION AND VALIDATION
; ============================================================================

; ----------------------------------------------------------------------------
; InitializeMaze - Initialize maze with all walls set and clear all flags
; Input:  AL = width, AH = height
; Output: CF = 0 on success, CF = 1 on error (LastError set)
; Destroys: BX, CX, DX
; ----------------------------------------------------------------------------
InitializeMaze PROC
    PUSH AX
    PUSH DI
    PUSH ES
    
    ; Validate maze size first
    CALL ValidateMazeSize
    JC InitMaze_Error           ; If validation fails, exit
    
    ; Store dimensions
    POP ES
    POP DI
    POP AX
    PUSH AX
    PUSH DI
    PUSH ES
    
    MOV CurrentMaze.Width, AL
    MOV CurrentMaze.Height, AH
    
    ; Initialize all cells with all walls set (0x0F)
    ; Each cell starts with North, South, East, West walls
    MOV AX, DS
    MOV ES, AX
    LEA DI, CurrentMaze.Grid
    MOV CX, MAZE_MAX_SIZE * MAZE_MAX_SIZE
    MOV AL, 0Fh                 ; All 4 walls set
    REP STOSB
    
    ; Clear all visited flags
    CALL ClearAllVisited
    
    ; Clear player state
    MOV Player.PosX, 0
    MOV Player.PosY, 0
    MOV Player.Steps, 0
    MOV Player.Hints, 0
    MOV Player.Mode, 0
    
    ; Clear error flag
    MOV LastError, ERR_NONE
    CLC                         ; Clear carry flag (success)
    
InitMaze_Exit:
    POP ES
    POP DI
    POP AX
    RET
    
InitMaze_Error:
    STC                         ; Set carry flag (error)
    JMP InitMaze_Exit
InitializeMaze ENDP

; ----------------------------------------------------------------------------
; ValidateMazeSize - Validate maze dimensions are within acceptable range
; Input:  AL = width, AH = height
; Output: CF = 0 if valid, CF = 1 if invalid (LastError set to ERR_INVALID_SIZE)
; Destroys: None
; ----------------------------------------------------------------------------
ValidateMazeSize PROC
    PUSH AX
    
    ; Check width >= MAZE_MIN_SIZE
    CMP AL, MAZE_MIN_SIZE
    JB ValidateSize_Invalid
    
    ; Check width <= MAZE_MAX_SIZE
    CMP AL, MAZE_MAX_SIZE
    JA ValidateSize_Invalid
    
    ; Check height >= MAZE_MIN_SIZE
    CMP AH, MAZE_MIN_SIZE
    JB ValidateSize_Invalid
    
    ; Check height <= MAZE_MAX_SIZE
    CMP AH, MAZE_MAX_SIZE
    JA ValidateSize_Invalid
    
    ; Valid size
    MOV LastError, ERR_NONE
    CLC                         ; Clear carry flag (valid)
    JMP ValidateSize_Exit
    
ValidateSize_Invalid:
    MOV LastError, ERR_INVALID_SIZE
    STC                         ; Set carry flag (invalid)
    
ValidateSize_Exit:
    POP AX
    RET
ValidateMazeSize ENDP

; ----------------------------------------------------------------------------
; SetStartGoal - Set start and goal positions in the maze
; Input:  AL = start X, AH = start Y, DL = goal X, DH = goal Y
; Output: CF = 0 on success, CF = 1 on error
; Destroys: None
; ----------------------------------------------------------------------------
SetStartGoal PROC
    PUSH AX
    PUSH BX
    PUSH DX
    
    ; Validate start position is within bounds
    CMP AL, CurrentMaze.Width
    JAE SetSG_Error
    CMP AH, CurrentMaze.Height
    JAE SetSG_Error
    
    ; Validate goal position is within bounds
    CMP DL, CurrentMaze.Width
    JAE SetSG_Error
    CMP DH, CurrentMaze.Height
    JAE SetSG_Error
    
    ; Store start position
    MOV CurrentMaze.StartX, AL
    MOV CurrentMaze.StartY, AH
    
    ; Store goal position
    MOV CurrentMaze.GoalX, DL
    MOV CurrentMaze.GoalY, DH
    
    ; Set player at start position
    MOV Player.PosX, AL
    MOV Player.PosY, AH
    
    ; Success
    CLC
    JMP SetSG_Exit
    
SetSG_Error:
    MOV LastError, ERR_INVALID_SIZE
    STC
    
SetSG_Exit:
    POP DX
    POP BX
    POP AX
    RET
SetStartGoal ENDP

; ============================================================================
; RANDOM NUMBER GENERATOR
; ============================================================================

; ----------------------------------------------------------------------------
; Random Number Generator State
; ----------------------------------------------------------------------------
RandSeed        DW 1234h        ; Initial seed value

; ----------------------------------------------------------------------------
; InitRandom - Initialize random number generator with timer-based seed
; Input:  None
; Output: None
; Destroys: AX, CX, DX
; ----------------------------------------------------------------------------
InitRandom PROC
    PUSH AX
    PUSH CX
    PUSH DX
    
    ; Get system time from BIOS (INT 1Ah)
    MOV AH, 00h
    INT 1Ah                     ; CX:DX = tick count
    
    ; Use lower 16 bits as seed
    MOV RandSeed, DX
    
    ; If seed is 0, use default
    CMP RandSeed, 0
    JNE InitRand_Exit
    MOV RandSeed, 1234h
    
InitRand_Exit:
    POP DX
    POP CX
    POP AX
    RET
InitRandom ENDP

; ----------------------------------------------------------------------------
; GetRandom - Generate pseudo-random number using Linear Congruential Generator
; Input:  AX = maximum value (exclusive, result will be 0 to AX-1)
; Output: AX = random number in range [0, input_AX)
; Destroys: DX
; ----------------------------------------------------------------------------
GetRandom PROC
    PUSH BX
    PUSH CX
    
    ; Save max value
    MOV BX, AX
    
    ; LCG formula: seed = (seed * 25173 + 13849) mod 65536
    MOV AX, RandSeed
    MOV CX, 25173
    MUL CX                      ; DX:AX = seed * 25173
    ADD AX, 13849               ; AX = (seed * 25173 + 13849)
    MOV RandSeed, AX            ; Update seed
    
    ; Scale to range [0, max)
    XOR DX, DX                  ; Clear DX for division
    DIV BX                      ; AX = seed / max, DX = seed % max
    MOV AX, DX                  ; AX = result (remainder)
    
    POP CX
    POP BX
    RET
GetRandom ENDP

; ============================================================================
; MAZE GENERATION ALGORITHM
; ============================================================================

; ----------------------------------------------------------------------------
; Stack for maze generation (separate from DFS/BFS stacks)
; ----------------------------------------------------------------------------
GenStack        DB 800 DUP(?)   ; Stack for generation (X,Y pairs)
GenStackPtr     DW 0             ; Stack pointer

; ----------------------------------------------------------------------------
; PushGenStack - Push coordinates onto generation stack
; Input:  AL = X coordinate, AH = Y coordinate
; Output: CF = 0 on success, CF = 1 on overflow
; Destroys: BX
; ----------------------------------------------------------------------------
PushGenStack PROC
    PUSH AX
    PUSH BX
    
    ; Check for overflow
    MOV BX, GenStackPtr
    CMP BX, 800
    JAE PushGen_Overflow
    
    ; Push X coordinate
    LEA BX, GenStack
    ADD BX, GenStackPtr
    MOV [BX], AL
    INC GenStackPtr
    
    ; Push Y coordinate
    LEA BX, GenStack
    ADD BX, GenStackPtr
    MOV [BX], AH
    INC GenStackPtr
    
    ; Success
    CLC
    JMP PushGen_Exit
    
PushGen_Overflow:
    MOV LastError, ERR_STACK_OVERFLOW
    STC
    
PushGen_Exit:
    POP BX
    POP AX
    RET
PushGenStack ENDP

; ----------------------------------------------------------------------------
; PopGenStack - Pop coordinates from generation stack
; Input:  None
; Output: AL = X coordinate, AH = Y coordinate, CF = 0 on success, CF = 1 if empty
; Destroys: BX
; ----------------------------------------------------------------------------
PopGenStack PROC
    PUSH BX
    
    ; Check if stack is empty
    CMP GenStackPtr, 0
    JE PopGen_Empty
    
    ; Pop Y coordinate
    DEC GenStackPtr
    LEA BX, GenStack
    ADD BX, GenStackPtr
    MOV AH, [BX]
    
    ; Pop X coordinate
    DEC GenStackPtr
    LEA BX, GenStack
    ADD BX, GenStackPtr
    MOV AL, [BX]
    
    ; Success
    CLC
    JMP PopGen_Exit
    
PopGen_Empty:
    STC
    
PopGen_Exit:
    POP BX
    RET
PopGenStack ENDP

; ----------------------------------------------------------------------------
; GetUnvisitedNeighbors - Find all unvisited neighbors of a cell
; Input:  AL = X coordinate, AH = Y coordinate
; Output: BX = count of unvisited neighbors (0-4)
;         NeighborList filled with neighbor coordinates
; Destroys: CX, DX, SI
; ----------------------------------------------------------------------------
NeighborList    DB 8 DUP(?)     ; Up to 4 neighbors (X,Y pairs)

GetUnvisitedNeighbors PROC
    PUSH AX
    PUSH DI
    
    MOV BX, 0                   ; Neighbor count
    LEA DI, NeighborList
    
    ; Save current position
    MOV CL, AL                  ; CL = X
    MOV CH, AH                  ; CH = Y
    
    ; Check North neighbor (X, Y-1)
    CMP CH, 0                   ; Check if Y > 0
    JE CheckSouth
    MOV AL, CL
    MOV AH, CH
    DEC AH                      ; Y-1
    CALL IsVisited
    JZ CheckSouth               ; Skip if visited (ZF=1 means visited)
    ; Add to neighbor list
    MOV [DI], AL                ; Store X
    INC DI
    MOV [DI], AH                ; Store Y
    INC DI
    INC BX                      ; Increment count
    
CheckSouth:
    ; Check South neighbor (X, Y+1)
    MOV AL, CL
    MOV AH, CH
    INC AH                      ; Y+1
    CMP AH, CurrentMaze.Height
    JAE CheckEast               ; Skip if out of bounds
    CALL IsVisited
    JZ CheckEast                ; Skip if visited
    ; Add to neighbor list
    MOV [DI], AL                ; Store X
    INC DI
    MOV [DI], AH                ; Store Y
    INC DI
    INC BX                      ; Increment count
    
CheckEast:
    ; Check East neighbor (X+1, Y)
    MOV AL, CL
    INC AL                      ; X+1
    MOV AH, CH
    CMP AL, CurrentMaze.Width
    JAE CheckWest               ; Skip if out of bounds
    CALL IsVisited
    JZ CheckWest                ; Skip if visited
    ; Add to neighbor list
    MOV [DI], AL                ; Store X
    INC DI
    MOV [DI], AH                ; Store Y
    INC DI
    INC BX                      ; Increment count
    
CheckWest:
    ; Check West neighbor (X-1, Y)
    CMP CL, 0                   ; Check if X > 0
    JE CheckDone
    MOV AL, CL
    DEC AL                      ; X-1
    MOV AH, CH
    CALL IsVisited
    JZ CheckDone                ; Skip if visited
    ; Add to neighbor list
    MOV [DI], AL                ; Store X
    INC DI
    MOV [DI], AH                ; Store Y
    INC DI
    INC BX                      ; Increment count
    
CheckDone:
    POP DI
    POP AX
    RET
GetUnvisitedNeighbors ENDP

; ----------------------------------------------------------------------------
; RemoveWall - Remove wall between two adjacent cells
; Input:  AL = X1, AH = Y1 (first cell)
;         DL = X2, DH = Y2 (second cell)
; Output: None
; Destroys: BX, CX
; ----------------------------------------------------------------------------
RemoveWall PROC
    PUSH AX
    PUSH DX
    
    ; Determine direction from cell1 to cell2
    CMP AH, DH                  ; Compare Y coordinates
    JE RemoveWall_Horizontal
    
    ; Vertical movement (North or South)
    CMP AH, DH
    JA RemoveWall_North         ; Y1 > Y2, moving North
    
RemoveWall_South:
    ; Moving South: Remove South wall from cell1, North wall from cell2
    ; Remove South wall from cell1 (AL, AH)
    PUSH DX
    MOV CL, 1                   ; South = bit 1
    CALL ClearWall
    POP DX
    
    ; Remove North wall from cell2 (DL, DH)
    MOV AL, DL
    MOV AH, DH
    MOV CL, 0                   ; North = bit 0
    CALL ClearWall
    JMP RemoveWall_Done
    
RemoveWall_North:
    ; Moving North: Remove North wall from cell1, South wall from cell2
    ; Remove North wall from cell1 (AL, AH)
    PUSH DX
    MOV CL, 0                   ; North = bit 0
    CALL ClearWall
    POP DX
    
    ; Remove South wall from cell2 (DL, DH)
    MOV AL, DL
    MOV AH, DH
    MOV CL, 1                   ; South = bit 1
    CALL ClearWall
    JMP RemoveWall_Done
    
RemoveWall_Horizontal:
    ; Horizontal movement (East or West)
    CMP AL, DL
    JA RemoveWall_West          ; X1 > X2, moving West
    
RemoveWall_East:
    ; Moving East: Remove East wall from cell1, West wall from cell2
    ; Remove East wall from cell1 (AL, AH)
    PUSH DX
    MOV CL, 2                   ; East = bit 2
    CALL ClearWall
    POP DX
    
    ; Remove West wall from cell2 (DL, DH)
    MOV AL, DL
    MOV AH, DH
    MOV CL, 3                   ; West = bit 3
    CALL ClearWall
    JMP RemoveWall_Done
    
RemoveWall_West:
    ; Moving West: Remove West wall from cell1, East wall from cell2
    ; Remove West wall from cell1 (AL, AH)
    PUSH DX
    MOV CL, 3                   ; West = bit 3
    CALL ClearWall
    POP DX
    
    ; Remove East wall from cell2 (DL, DH)
    MOV AL, DL
    MOV AH, DH
    MOV CL, 2                   ; East = bit 2
    CALL ClearWall
    
RemoveWall_Done:
    POP DX
    POP AX
    RET
RemoveWall ENDP

; ----------------------------------------------------------------------------
; GenerateMaze - Generate random maze using recursive backtracking (DFS)
; Input:  AL = width, AH = height
; Output: CF = 0 on success, CF = 1 on error
; Destroys: BX, CX, DX, SI, DI
; ----------------------------------------------------------------------------
GenerateMaze PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI
    
    ; Initialize maze structure
    CALL InitializeMaze
    JC GenMaze_Error
    
    ; Initialize random number generator
    CALL InitRandom
    
    ; Clear all visited flags
    CALL ClearAllVisited
    
    ; Reset generation stack
    MOV GenStackPtr, 0
    
    ; Start from random cell (for variety, we'll start at 0,0)
    MOV AL, 0
    MOV AH, 0
    
    ; Mark starting cell as visited
    CALL MarkVisited
    
    ; Push starting cell onto stack
    CALL PushGenStack
    JC GenMaze_Error
    
GenMaze_Loop:
    ; Check if stack is empty
    CMP GenStackPtr, 0
    JE GenMaze_Complete
    
    ; Peek at current cell (pop and push back)
    CALL PopGenStack
    JC GenMaze_Complete
    
    ; Save current cell coordinates
    MOV CL, AL                  ; CL = current X
    MOV CH, AH                  ; CH = current Y
    
    ; Get unvisited neighbors
    CALL GetUnvisitedNeighbors  ; BX = count
    
    ; If no unvisited neighbors, backtrack (don't push back)
    CMP BX, 0
    JE GenMaze_Loop
    
    ; Push current cell back onto stack (we have neighbors)
    MOV AL, CL
    MOV AH, CH
    CALL PushGenStack
    JC GenMaze_Error
    
    ; Choose random neighbor
    MOV AX, BX                  ; AX = neighbor count
    CALL GetRandom              ; AX = random index [0, count)
    
    ; Get the chosen neighbor from NeighborList
    SHL AX, 1                   ; Multiply by 2 (each entry is 2 bytes)
    LEA SI, NeighborList
    ADD SI, AX
    MOV AL, [SI]                ; AL = neighbor X
    INC SI
    MOV AH, [SI]                ; AH = neighbor Y
    
    ; Save neighbor coordinates
    MOV DL, AL                  ; DL = neighbor X
    MOV DH, AH                  ; DH = neighbor Y
    
    ; Remove wall between current cell and chosen neighbor
    MOV AL, CL                  ; AL = current X
    MOV AH, CH                  ; AH = current Y
    CALL RemoveWall
    
    ; Mark neighbor as visited
    MOV AL, DL
    MOV AH, DH
    CALL MarkVisited
    
    ; Push neighbor onto stack
    CALL PushGenStack
    JC GenMaze_Error
    
    ; Continue loop
    JMP GenMaze_Loop
    
GenMaze_Complete:
    ; Set start position at (0, 0)
    MOV AL, 0
    MOV AH, 0
    
    ; Set goal position at (width-1, height-1)
    MOV DL, CurrentMaze.Width
    DEC DL
    MOV DH, CurrentMaze.Height
    DEC DH
    
    CALL SetStartGoal
    JC GenMaze_Error
    
    ; Success
    CLC
    JMP GenMaze_Exit
    
GenMaze_Error:
    STC
    
GenMaze_Exit:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
GenerateMaze ENDP

; ============================================================================
; MAZE VALIDATION
; ============================================================================

; ----------------------------------------------------------------------------
; PathExists - Verify that a path exists from start to goal using simple DFS
; Input:  None (uses CurrentMaze start and goal positions)
; Output: CF = 0 if path exists, CF = 1 if no path
; Destroys: AX, BX, CX, DX
; ----------------------------------------------------------------------------
PathExists PROC
    PUSH SI
    PUSH DI
    
    ; Clear all visited flags for path checking
    CALL ClearAllVisited
    
    ; Reset generation stack for path checking
    MOV GenStackPtr, 0
    
    ; Push start position onto stack
    MOV AL, CurrentMaze.StartX
    MOV AH, CurrentMaze.StartY
    CALL PushGenStack
    JC PathExists_NoPath
    
    ; Mark start as visited
    CALL MarkVisited
    
PathExists_Loop:
    ; Check if stack is empty
    CMP GenStackPtr, 0
    JE PathExists_NoPath
    
    ; Pop current cell
    CALL PopGenStack
    JC PathExists_NoPath
    
    ; Check if we reached the goal
    CMP AL, CurrentMaze.GoalX
    JNE PathExists_NotGoal
    CMP AH, CurrentMaze.GoalY
    JNE PathExists_NotGoal
    
    ; Path found!
    CLC
    JMP PathExists_Exit
    
PathExists_NotGoal:
    ; Save current position
    MOV CL, AL                  ; CL = current X
    MOV CH, AH                  ; CH = current Y
    
    ; Check all 4 neighbors and push unvisited ones with no wall
    
    ; Check North (X, Y-1)
    CMP CH, 0
    JE PathExists_CheckSouth
    MOV AL, CL
    MOV AH, CH
    DEC AH
    ; Check if there's a wall
    PUSH AX
    MOV AL, CL
    MOV AH, CH
    PUSH CX
    MOV CL, 0                   ; North direction
    CALL HasWall
    POP CX
    POP AX
    JNZ PathExists_CheckSouth   ; Wall exists, skip
    ; Check if visited
    CALL IsVisited
    JZ PathExists_CheckSouth    ; Already visited, skip
    ; Mark as visited and push
    CALL MarkVisited
    CALL PushGenStack
    
PathExists_CheckSouth:
    ; Check South (X, Y+1)
    MOV AL, CL
    MOV AH, CH
    INC AH
    CMP AH, CurrentMaze.Height
    JAE PathExists_CheckEast
    ; Check if there's a wall
    PUSH AX
    MOV AL, CL
    MOV AH, CH
    PUSH CX
    MOV CL, 1                   ; South direction
    CALL HasWall
    POP CX
    POP AX
    JNZ PathExists_CheckEast    ; Wall exists, skip
    ; Check if visited
    CALL IsVisited
    JZ PathExists_CheckEast     ; Already visited, skip
    ; Mark as visited and push
    CALL MarkVisited
    CALL PushGenStack
    
PathExists_CheckEast:
    ; Check East (X+1, Y)
    MOV AL, CL
    INC AL
    MOV AH, CH
    CMP AL, CurrentMaze.Width
    JAE PathExists_CheckWest
    ; Check if there's a wall
    PUSH AX
    MOV AL, CL
    MOV AH, CH
    PUSH CX
    MOV CL, 2                   ; East direction
    CALL HasWall
    POP CX
    POP AX
    JNZ PathExists_CheckWest    ; Wall exists, skip
    ; Check if visited
    CALL IsVisited
    JZ PathExists_CheckWest     ; Already visited, skip
    ; Mark as visited and push
    CALL MarkVisited
    CALL PushGenStack
    
PathExists_CheckWest:
    ; Check West (X-1, Y)
    CMP CL, 0
    JE PathExists_Continue
    MOV AL, CL
    DEC AL
    MOV AH, CH
    ; Check if there's a wall
    PUSH AX
    MOV AL, CL
    MOV AH, CH
    PUSH CX
    MOV CL, 3                   ; West direction
    CALL HasWall
    POP CX
    POP AX
    JNZ PathExists_Continue     ; Wall exists, skip
    ; Check if visited
    CALL IsVisited
    JZ PathExists_Continue      ; Already visited, skip
    ; Mark as visited and push
    CALL MarkVisited
    CALL PushGenStack
    
PathExists_Continue:
    JMP PathExists_Loop
    
PathExists_NoPath:
    MOV LastError, ERR_NO_SOLUTION
    STC
    
PathExists_Exit:
    POP DI
    POP SI
    RET
PathExists ENDP

; ----------------------------------------------------------------------------
; GenerateMazeWithRetry - Generate maze with validation and retry logic
; Input:  AL = width, AH = height
; Output: CF = 0 on success, CF = 1 on error (failed after 3 attempts)
; Destroys: BX, CX, DX, SI, DI
; ----------------------------------------------------------------------------
GenerateMazeWithRetry PROC
    PUSH AX
    PUSH BX
    
    MOV BL, 3                   ; Maximum 3 attempts
    
GenRetry_Loop:
    ; Save width and height
    PUSH AX
    
    ; Attempt to generate maze
    CALL GenerateMaze
    JC GenRetry_Failed
    
    ; Validate that path exists
    CALL PathExists
    JNC GenRetry_Success        ; Path exists, we're done!
    
    ; Path doesn't exist, try again
    POP AX                      ; Restore width/height
    DEC BL
    CMP BL, 0
    JA GenRetry_Loop            ; Try again if attempts remain
    
    ; All attempts failed
    MOV LastError, ERR_NO_SOLUTION
    STC
    JMP GenRetry_Exit
    
GenRetry_Failed:
    ; Generation itself failed
    POP AX
    DEC BL
    CMP BL, 0
    JA GenRetry_Loop
    STC
    JMP GenRetry_Exit
    
GenRetry_Success:
    POP AX                      ; Clean up stack
    CLC
    
GenRetry_Exit:
    POP BX
    POP AX
    RET
GenerateMazeWithRetry ENDP

; ============================================================================
; UNIT TEST PROCEDURES
; ============================================================================

; ----------------------------------------------------------------------------
; TestMazeStructure - Verify maze structure integrity
; Input:  None
; Output: AL = number of tests passed, AH = number of tests failed
; Destroys: BX, CX, DX
; ----------------------------------------------------------------------------
TestMazeStructure PROC
    PUSH SI
    PUSH DI
    
    MOV AL, 0                   ; Tests passed counter
    MOV AH, 0                   ; Tests failed counter
    
    ; Test 1: Validate maze size validation (valid size)
    PUSH AX
    MOV AL, 15
    MOV AH, 15
    CALL ValidateMazeSize
    POP AX
    JC Test1_Fail
    INC AL                      ; Test passed
    JMP Test2
Test1_Fail:
    INC AH                      ; Test failed
    
Test2:
    ; Test 2: Validate maze size validation (invalid size - too small)
    PUSH AX
    MOV AL, 5
    MOV AH, 5
    CALL ValidateMazeSize
    POP AX
    JNC Test2_Fail              ; Should fail (carry should be set)
    INC AL                      ; Test passed
    JMP Test3
Test2_Fail:
    INC AH                      ; Test failed
    
Test3:
    ; Test 3: Validate maze size validation (invalid size - too large)
    PUSH AX
    MOV AL, 25
    MOV AH, 25
    CALL ValidateMazeSize
    POP AX
    JNC Test3_Fail              ; Should fail (carry should be set)
    INC AL                      ; Test passed
    JMP Test4
Test3_Fail:
    INC AH                      ; Test failed
    
Test4:
    ; Test 4: Initialize maze and check dimensions
    PUSH AX
    MOV AL, 15
    MOV AH, 15
    CALL InitializeMaze
    POP AX
    JC Test4_Fail
    CMP CurrentMaze.Width, 15
    JNE Test4_Fail
    CMP CurrentMaze.Height, 15
    JNE Test4_Fail
    INC AL                      ; Test passed
    JMP Test5
Test4_Fail:
    INC AH                      ; Test failed
    
Test5:
    ; Test 5: Check that all cells are initialized with walls
    PUSH AX
    MOV AL, 0
    MOV AH, 0
    CALL GetWallState
    CMP AL, 0Fh                 ; Should have all 4 walls
    POP AX
    JNE Test5_Fail
    INC AL                      ; Test passed
    JMP Test6
Test5_Fail:
    INC AH                      ; Test failed
    
Test6:
    ; Test 6: Test SetStartGoal
    PUSH AX
    MOV AL, 0                   ; Start at (0,0)
    MOV AH, 0
    MOV DL, 14                  ; Goal at (14,14)
    MOV DH, 14
    CALL SetStartGoal
    POP AX
    JC Test6_Fail
    CMP CurrentMaze.StartX, 0
    JNE Test6_Fail
    CMP CurrentMaze.GoalX, 14
    JNE Test6_Fail
    INC AL                      ; Test passed
    JMP Test7
Test6_Fail:
    INC AH                      ; Test failed
    
Test7:
    ; Test 7: Test visited bit operations
    PUSH AX
    MOV AL, 5
    MOV AH, 5
    CALL MarkVisited
    MOV AL, 5
    MOV AH, 5
    CALL IsVisited
    POP AX
    JNZ Test7_Fail              ; Should be visited (ZF=1)
    INC AL                      ; Test passed
    JMP Test8
Test7_Fail:
    INC AH                      ; Test failed
    
Test8:
    ; Test 8: Test ClearAllVisited
    PUSH AX
    CALL ClearAllVisited
    MOV AL, 5
    MOV AH, 5
    CALL IsVisited
    POP AX
    JZ Test8_Fail               ; Should NOT be visited (ZF=0)
    INC AL                      ; Test passed
    JMP Test9
Test8_Fail:
    INC AH                      ; Test failed
    
Test9:
    ; Test 9: Test maze generation (10x10)
    PUSH AX
    MOV AL, 10
    MOV AH, 10
    CALL GenerateMaze
    POP AX
    JC Test9_Fail
    CMP CurrentMaze.Width, 10
    JNE Test9_Fail
    CMP CurrentMaze.Height, 10
    JNE Test9_Fail
    INC AL                      ; Test passed
    JMP Test10
Test9_Fail:
    INC AH                      ; Test failed
    
Test10:
    ; Test 10: Test maze generation (15x15)
    PUSH AX
    MOV AL, 15
    MOV AH, 15
    CALL GenerateMaze
    POP AX
    JC Test10_Fail
    CMP CurrentMaze.Width, 15
    JNE Test10_Fail
    CMP CurrentMaze.Height, 15
    JNE Test10_Fail
    INC AL                      ; Test passed
    JMP Test11
Test10_Fail:
    INC AH                      ; Test failed
    
Test11:
    ; Test 11: Test maze generation (20x20)
    PUSH AX
    MOV AL, 20
    MOV AH, 20
    CALL GenerateMaze
    POP AX
    JC Test11_Fail
    CMP CurrentMaze.Width, 20
    JNE Test11_Fail
    CMP CurrentMaze.Height, 20
    JNE Test11_Fail
    INC AL                      ; Test passed
    JMP Test12
Test11_Fail:
    INC AH                      ; Test failed
    
Test12:
    ; Test 12: Test PathExists on generated maze
    PUSH AX
    MOV AL, 15
    MOV AH, 15
    CALL GenerateMaze
    JC Test12_Fail_Pop
    CALL PathExists
    POP AX
    JC Test12_Fail
    INC AL                      ; Test passed
    JMP Test13
Test12_Fail_Pop:
    POP AX
Test12_Fail:
    INC AH                      ; Test failed
    
Test13:
    ; Test 13: Test GenerateMazeWithRetry
    PUSH AX
    MOV AL, 15
    MOV AH, 15
    CALL GenerateMazeWithRetry
    POP AX
    JC Test13_Fail
    CMP CurrentMaze.Width, 15
    JNE Test13_Fail
    CMP CurrentMaze.Height, 15
    JNE Test13_Fail
    INC AL                      ; Test passed
    JMP Test14
Test13_Fail:
    INC AH                      ; Test failed
    
Test14:
    ; Test 14: Verify generated maze has valid solution
    PUSH AX
    MOV AL, 15
    MOV AH, 15
    CALL GenerateMazeWithRetry
    JC Test14_Fail_Pop
    CALL PathExists
    POP AX
    JC Test14_Fail
    INC AL                      ; Test passed
    JMP TestEnd
Test14_Fail_Pop:
    POP AX
Test14_Fail:
    INC AH                      ; Test failed
    
TestEnd:
    POP DI
    POP SI
    RET
TestMazeStructure ENDP

; ============================================================================
; RENDERING ENGINE - TEXT MODE
; ============================================================================

; ----------------------------------------------------------------------------
; ClearScreen - Clear the screen using BIOS INT 10h
; Input:  None
; Output: Screen cleared, cursor at (0,0)
; Destroys: AX, BX, CX, DX
; ----------------------------------------------------------------------------
ClearScreen PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Set video mode to refresh screen (mode 03h = 80x25 text)
    MOV AH, 00h
    MOV AL, 03h                 ; 80x25 text mode
    INT 10h
    
    ; Alternative: Scroll window to clear
    ; MOV AH, 06h               ; Scroll up function
    ; MOV AL, 00h               ; Clear entire window
    ; MOV BH, 07h               ; Attribute (white on black)
    ; MOV CX, 0000h             ; Upper left (0,0)
    ; MOV DX, 184Fh             ; Lower right (24,79)
    ; INT 10h
    
    ; Set cursor to home position
    MOV AH, 02h
    MOV BH, 0                   ; Page 0
    MOV DX, 0                   ; Row 0, Column 0
    INT 10h
    
    POP DX
    POP CX
    POP BX
    POP AX
    RET
ClearScreen ENDP

; ----------------------------------------------------------------------------
; SetCursorPosition - Set cursor position on screen
; Input:  DH = row (0-24), DL = column (0-79)
; Output: Cursor moved to specified position
; Destroys: AX, BX
; ----------------------------------------------------------------------------
SetCursorPosition PROC
    PUSH AX
    PUSH BX
    
    MOV AH, 02h                 ; Set cursor position function
    MOV BH, 0                   ; Page 0
    ; DH and DL already contain row and column
    INT 10h
    
    POP BX
    POP AX
    RET
SetCursorPosition ENDP

; ----------------------------------------------------------------------------
; WriteChar - Write a character at a specific position with attribute
; Input:  DH = row (0-24), DL = column (0-79)
;         AL = character to write
;         BL = attribute (color)
; Output: Character written to screen
; Destroys: AX, BX, CX
; ----------------------------------------------------------------------------
WriteChar PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Save character and attribute
    MOV CL, AL                  ; CL = character
    MOV CH, BL                  ; CH = attribute
    
    ; Set cursor position
    CALL SetCursorPosition
    
    ; Write character with attribute
    MOV AH, 09h                 ; Write character and attribute
    MOV AL, CL                  ; Character to write
    MOV BH, 0                   ; Page 0
    MOV BL, CH                  ; Attribute
    MOV CX, 1                   ; Write 1 character
    INT 10h
    
    POP DX
    POP CX
    POP BX
    POP AX
    RET
WriteChar ENDP

; ----------------------------------------------------------------------------
; WriteCharToBuffer - Write a character to the video buffer
; OPTIMIZED: Uses bit shifts and reduced memory access
; Input:  DH = row (0-24), DL = column (0-79)
;         AL = character to write
;         AH = attribute (color)
; Output: Character written to VideoBuffer
; Destroys: BX, DI
; ----------------------------------------------------------------------------
WriteCharToBuffer PROC
    PUSH AX
    PUSH DX
    
    ; Calculate offset in buffer: (row * 80 + col) * 2
    ; Optimization: row * 80 = row * 64 + row * 16 = (row << 6) + (row << 4)
    PUSH AX                     ; Save character and attribute
    
    MOV AL, DH                  ; AL = row
    MOV AH, 0
    MOV DI, AX                  ; DI = row
    SHL AX, 6                   ; AX = row * 64
    MOV BX, DI                  ; BX = row
    SHL BX, 4                   ; BX = row * 16
    ADD AX, BX                  ; AX = row * 80
    MOV BL, DL                  ; BL = column
    MOV BH, 0                   ; BX = column
    ADD AX, BX                  ; AX = row * 80 + column
    SHL AX, 1                   ; AX = (row * 80 + column) * 2
    MOV DI, AX                  ; DI = offset
    
    POP AX                      ; Restore character and attribute
    
    ; Write to buffer - direct memory access
    MOV BX, OFFSET VideoBuffer
    ADD BX, DI
    MOV [BX], AX                ; Write both character and attribute in one operation
    
    POP DX
    POP AX
    RET
WriteCharToBuffer ENDP

; ----------------------------------------------------------------------------
; ClearVideoBuffer - Clear the video buffer with spaces
; Input:  None
; Output: VideoBuffer filled with spaces (attribute 07h)
; Destroys: AX, CX, DI, ES
; ----------------------------------------------------------------------------
ClearVideoBuffer PROC
    PUSH AX
    PUSH CX
    PUSH DI
    PUSH ES
    
    ; Set ES to DS
    MOV AX, DS
    MOV ES, AX
    
    ; Fill buffer with spaces
    LEA DI, VideoBuffer
    MOV CX, 2000                ; 80 * 25 = 2000 characters
    MOV AX, 0720h               ; AL = space (20h), AH = attribute (07h = white on black)
    REP STOSW                   ; Fill buffer
    
    POP ES
    POP DI
    POP CX
    POP AX
    RET
ClearVideoBuffer ENDP

; ----------------------------------------------------------------------------
; WriteString - Write a null-terminated string at a specific position
; Input:  DH = row, DL = column
;         SI = pointer to null-terminated string
;         BL = attribute (color)
; Output: String written to screen
; Destroys: AX, SI
; ----------------------------------------------------------------------------
WriteString PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    
WriteStr_Loop:
    ; Load character
    LODSB                       ; AL = [SI], SI++
    
    ; Check for null terminator
    CMP AL, 0
    JE WriteStr_Done
    
    ; Write character
    PUSH SI
    CALL WriteChar
    POP SI
    
    ; Move to next column
    INC DL
    CMP DL, 80                  ; Check if we've reached end of line
    JB WriteStr_Loop
    
WriteStr_Done:
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
WriteString ENDP

; ----------------------------------------------------------------------------
; WriteStringToBuffer - Write a null-terminated string to video buffer
; Input:  DH = row, DL = column
;         SI = pointer to null-terminated string
;         AH = attribute (color)
; Output: String written to VideoBuffer
; Destroys: AL, SI
; ----------------------------------------------------------------------------
WriteStringToBuffer PROC
    PUSH AX
    PUSH DX
    PUSH SI
    
WriteStrBuf_Loop:
    ; Load character
    LODSB                       ; AL = [SI], SI++
    
    ; Check for null terminator
    CMP AL, 0
    JE WriteStrBuf_Done
    
    ; Write character to buffer
    PUSH SI
    CALL WriteCharToBuffer
    POP SI
    
    ; Move to next column
    INC DL
    CMP DL, 80                  ; Check if we've reached end of line
    JB WriteStrBuf_Loop
    
WriteStrBuf_Done:
    POP SI
    POP DX
    POP AX
    RET
WriteStringToBuffer ENDP

; ----------------------------------------------------------------------------
; Color Attributes for Rendering
; ----------------------------------------------------------------------------
ATTR_WALL           EQU 08h     ; Dark gray on black
ATTR_PATH           EQU 07h     ; White on black
ATTR_PLAYER         EQU 0Eh     ; Yellow on black
ATTR_GOAL           EQU 0Ah     ; Green on black
ATTR_AI_EXPLORED    EQU 09h     ; Blue on black
ATTR_AI_PATH        EQU 0Bh     ; Cyan on black
ATTR_VISITED        EQU 03h     ; Cyan on black (dim)

; ----------------------------------------------------------------------------
; DrawMaze - Render the entire maze to the video buffer
; Input:  None (reads from CurrentMaze)
; Output: Maze drawn to VideoBuffer
; Destroys: AX, BX, CX, DX, SI
; ----------------------------------------------------------------------------
DrawMaze PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    
    ; Start at row 2, column 2 (leave room for UI)
    MOV DH, 2                   ; Starting row
    MOV SI, 0                   ; Cell index
    
    ; Iterate through each row
    MOV CL, 0                   ; Y coordinate
DrawMaze_RowLoop:
    CMP CL, CurrentMaze.Height
    JAE DrawMaze_Done
    
    ; Start column for this row
    MOV DL, 2                   ; Starting column
    MOV CH, 0                   ; X coordinate
    
DrawMaze_ColLoop:
    CMP CH, CurrentMaze.Width
    JAE DrawMaze_NextRow
    
    ; Get cell at (CH, CL)
    MOV AL, CH                  ; X coordinate
    MOV AH, CL                  ; Y coordinate
    CALL GetWallState           ; AL = wall flags
    
    ; Determine character to display based on walls
    ; For simplicity: if any wall exists, show wall character
    ; Otherwise show path character
    PUSH AX
    AND AL, 0Fh                 ; Mask to get only wall bits
    CMP AL, 0Fh                 ; All walls present?
    JE DrawMaze_DrawWall
    
    ; Check if this is a path cell (some walls removed)
    CMP AL, 0                   ; No walls at all?
    JE DrawMaze_DrawPath
    
    ; Partial walls - show as path for now
    JMP DrawMaze_DrawPath
    
DrawMaze_DrawWall:
    POP AX
    MOV AL, CHAR_WALL           ; █ character
    MOV AH, ATTR_WALL           ; Dark gray
    CALL WriteCharToBuffer
    JMP DrawMaze_NextCell
    
DrawMaze_DrawPath:
    POP AX
    
    ; Check if this cell has special flags
    PUSH AX
    AND AL, 0F0h                ; Get flag bits
    TEST AL, CELL_AI_PATH
    JNZ DrawMaze_DrawAIPath
    TEST AL, CELL_AI_EXPLORED
    JNZ DrawMaze_DrawExplored
    TEST AL, CELL_VISITED
    JNZ DrawMaze_DrawVisitedCell
    POP AX
    
    ; Regular path
    MOV AL, CHAR_PATH           ; Space character
    MOV AH, ATTR_PATH           ; White on black
    CALL WriteCharToBuffer
    JMP DrawMaze_NextCell
    
DrawMaze_DrawAIPath:
    POP AX
    MOV AL, CHAR_AI_PATH        ; + character
    MOV AH, ATTR_AI_PATH        ; Cyan
    CALL WriteCharToBuffer
    JMP DrawMaze_NextCell
    
DrawMaze_DrawExplored:
    POP AX
    MOV AL, CHAR_AI_EXPLORED    ; . character
    MOV AH, ATTR_AI_EXPLORED    ; Blue
    CALL WriteCharToBuffer
    JMP DrawMaze_NextCell
    
DrawMaze_DrawVisitedCell:
    POP AX
    MOV AL, CHAR_PATH           ; Space (or could use different char)
    MOV AH, ATTR_VISITED        ; Dim cyan
    CALL WriteCharToBuffer
    
DrawMaze_NextCell:
    INC CH                      ; Next X coordinate
    INC DL                      ; Next column
    JMP DrawMaze_ColLoop
    
DrawMaze_NextRow:
    INC CL                      ; Next Y coordinate
    INC DH                      ; Next row
    JMP DrawMaze_RowLoop
    
DrawMaze_Done:
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
DrawMaze ENDP

; ----------------------------------------------------------------------------
; DrawPlayer - Draw the player character at current position
; Input:  None (reads from Player.PosX, Player.PosY)
; Output: Player drawn to VideoBuffer
; Destroys: AX, DX
; ----------------------------------------------------------------------------
DrawPlayer PROC
    PUSH AX
    PUSH DX
    
    ; Calculate screen position
    ; Screen row = Player.PosY + 2 (offset for UI)
    ; Screen col = Player.PosX + 2 (offset for UI)
    MOV DH, Player.PosY
    ADD DH, 2                   ; Add offset
    MOV DL, Player.PosX
    ADD DL, 2                   ; Add offset
    
    ; Draw player character
    MOV AL, CHAR_PLAYER         ; @ character
    MOV AH, ATTR_PLAYER         ; Yellow on black
    CALL WriteCharToBuffer
    
    POP DX
    POP AX
    RET
DrawPlayer ENDP

; ----------------------------------------------------------------------------
; DrawGoal - Draw the goal marker at goal position
; Input:  None (reads from CurrentMaze.GoalX, CurrentMaze.GoalY)
; Output: Goal drawn to VideoBuffer
; Destroys: AX, DX
; ----------------------------------------------------------------------------
DrawGoal PROC
    PUSH AX
    PUSH DX
    
    ; Calculate screen position
    MOV DH, CurrentMaze.GoalY
    ADD DH, 2                   ; Add offset
    MOV DL, CurrentMaze.GoalX
    ADD DL, 2                   ; Add offset
    
    ; Draw goal character
    MOV AL, CHAR_GOAL           ; * character
    MOV AH, ATTR_GOAL           ; Green on black
    CALL WriteCharToBuffer
    
    POP DX
    POP AX
    RET
DrawGoal ENDP

; ----------------------------------------------------------------------------
; DrawUI - Draw user interface elements (title, stats, controls)
; Input:  None
; Output: UI elements drawn to VideoBuffer
; Destroys: AX, BX, DX, SI
; ----------------------------------------------------------------------------
DrawUI PROC
    PUSH AX
    PUSH BX
    PUSH DX
    PUSH SI
    
    ; Draw title at top
    MOV DH, 0                   ; Row 0
    MOV DL, 2                   ; Column 2
    LEA SI, TitleString
    MOV AH, 0Fh                 ; Bright white
    CALL WriteStringToBuffer
    
    ; Draw stats on right side or bottom
    ; Show steps
    MOV DH, 0
    MOV DL, 50
    LEA SI, StepsLabel
    MOV AH, 07h
    CALL WriteStringToBuffer
    
    ; Draw controls hint at bottom
    MOV DH, 24                  ; Bottom row
    MOV DL, 2
    LEA SI, ControlsString
    MOV AH, 07h
    CALL WriteStringToBuffer
    
    POP SI
    POP DX
    POP BX
    POP AX
    RET
DrawUI ENDP

; ----------------------------------------------------------------------------
; UI Strings
; ----------------------------------------------------------------------------
TitleString     DB "MAZE SOLVER GAME - AI Pathfinding Demo", 0
StepsLabel      DB "Steps: ", 0
ControlsString  DB "Arrow/WASD:Move | H:Hint | Space:AI | M:Mute | R:Restart | ESC:Exit", 0

; ----------------------------------------------------------------------------
; UpdateScreen - Copy video buffer to video memory for display
; Input:  None
; Output: VideoBuffer contents copied to video memory (0xB800:0000)
; Destroys: AX, CX, SI, DI, ES, DS
; ----------------------------------------------------------------------------
UpdateScreen PROC
    PUSH AX
    PUSH CX
    PUSH SI
    PUSH DI
    PUSH ES
    PUSH DS
    
    ; Set up source (VideoBuffer in DS)
    MOV AX, @DATA
    MOV DS, AX
    LEA SI, VideoBuffer
    
    ; Set up destination (video memory at 0xB800:0000)
    MOV AX, 0B800h
    MOV ES, AX
    XOR DI, DI                  ; DI = 0 (start of video memory)
    
    ; Copy 2000 words (4000 bytes) using REP MOVSW
    MOV CX, 2000                ; 80 * 25 = 2000 character/attribute pairs
    REP MOVSW                   ; Fast memory transfer
    
    POP DS
    POP ES
    POP DI
    POP SI
    POP CX
    POP AX
    RET
UpdateScreen ENDP

; ----------------------------------------------------------------------------
; RenderFrame - Orchestrate all drawing operations for one frame
; Input:  None
; Output: Complete frame rendered to screen
; Destroys: AX, BX, CX, DX, SI, DI
; ----------------------------------------------------------------------------
RenderFrame PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI
    
    ; Step 1: Clear the video buffer
    CALL ClearVideoBuffer
    
    ; Step 2: Draw UI elements
    CALL DrawUI
    
    ; Step 3: Draw the maze
    CALL DrawMaze
    
    ; Step 4: Draw the goal marker
    CALL DrawGoal
    
    ; Step 5: Draw the player (drawn last so it appears on top)
    CALL DrawPlayer
    
    ; Step 6: Copy buffer to video memory
    CALL UpdateScreen
    
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
RenderFrame ENDP

; ----------------------------------------------------------------------------
; InitializeRenderer - Initialize the rendering system
; Input:  None
; Output: Screen cleared, video mode set
; Destroys: AX, BX, CX, DX
; ----------------------------------------------------------------------------
InitializeRenderer PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Set video mode to 80x25 text mode
    MOV AH, 00h
    MOV AL, 03h                 ; Mode 03h = 80x25 color text
    INT 10h
    
    ; Hide cursor for cleaner display
    MOV AH, 01h                 ; Set cursor shape
    MOV CX, 2000h               ; Invisible cursor (start > end)
    INT 10h
    
    ; Clear the video buffer
    CALL ClearVideoBuffer
    
    ; Initial screen update
    CALL UpdateScreen
    
    POP DX
    POP CX
    POP BX
    POP AX
    RET
InitializeRenderer ENDP

; ----------------------------------------------------------------------------
; ShutdownRenderer - Cleanup rendering system before exit
; Input:  None
; Output: Cursor restored, screen cleared
; Destroys: AX, CX
; ----------------------------------------------------------------------------
ShutdownRenderer PROC
    PUSH AX
    PUSH CX
    
    ; Restore cursor
    MOV AH, 01h                 ; Set cursor shape
    MOV CX, 0607h               ; Normal cursor (lines 6-7)
    INT 10h
    
    ; Clear screen
    CALL ClearScreen
    
    POP CX
    POP AX
    RET
ShutdownRenderer ENDP


; ============================================================================
; PLAYER INPUT SYSTEM
; ============================================================================

; ----------------------------------------------------------------------------
; GetPlayerInput - Read keyboard input (non-blocking)
; Input:  None
; Output: AL = key code (0 if no key pressed)
;         AH = scan code for extended keys (arrow keys)
;         ZF = 1 if no key pressed, ZF = 0 if key pressed
; Destroys: None (all registers preserved except return values)
; ----------------------------------------------------------------------------
GetPlayerInput PROC
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Check if keystroke is available (non-blocking)
    MOV AH, 01h                 ; Check for keystroke
    INT 16h                     ; ZF = 1 if no key, ZF = 0 if key available
    JZ GetInput_NoKey           ; No key pressed
    
    ; Read the keystroke (this removes it from buffer)
    MOV AH, 00h                 ; Read keystroke
    INT 16h                     ; AL = ASCII code, AH = scan code
    
    ; Key was pressed, clear ZF to indicate key available
    OR AL, AL                   ; Clear ZF (key available)
    JMP GetInput_Exit
    
GetInput_NoKey:
    ; No key pressed, set AL = 0 and ZF = 1
    XOR AL, AL                  ; AL = 0
    XOR AH, AH                  ; AH = 0
    CMP AL, 0                   ; Set ZF = 1
    
GetInput_Exit:
    POP DX
    POP CX
    POP BX
    RET
GetPlayerInput ENDP

; ----------------------------------------------------------------------------
; MapKeyToDirection - Map key code to direction constant
; Input:  AL = ASCII key code, AH = scan code
; Output: AL = direction (0=up, 1=down, 2=left, 3=right)
;         CF = 0 if valid direction key, CF = 1 if not a direction key
; Destroys: None
; ----------------------------------------------------------------------------
MapKeyToDirection PROC
    PUSH BX
    
    ; Check for arrow keys (extended keys, AL = 0)
    CMP AL, 0
    JNE MapKey_CheckWASD
    
    ; Extended key - check scan code
    CMP AH, KEY_UP              ; Up arrow
    JE MapKey_Up
    CMP AH, KEY_DOWN            ; Down arrow
    JE MapKey_Down
    CMP AH, KEY_LEFT            ; Left arrow
    JE MapKey_Left
    CMP AH, KEY_RIGHT           ; Right arrow
    JE MapKey_Right
    JMP MapKey_NotDirection
    
MapKey_CheckWASD:
    ; Check for WASD keys
    CMP AL, KEY_W               ; W key
    JE MapKey_Up
    CMP AL, KEY_S               ; S key
    JE MapKey_Down
    CMP AL, KEY_A               ; A key
    JE MapKey_Left
    CMP AL, KEY_D               ; D key
    JE MapKey_Right
    
    ; Also check uppercase WASD
    CMP AL, 'W'
    JE MapKey_Up
    CMP AL, 'S'
    JE MapKey_Down
    CMP AL, 'A'
    JE MapKey_Left
    CMP AL, 'D'
    JE MapKey_Right
    
    JMP MapKey_NotDirection
    
MapKey_Up:
    MOV AL, DIR_UP
    CLC                         ; Valid direction
    JMP MapKey_Exit
    
MapKey_Down:
    MOV AL, DIR_DOWN
    CLC                         ; Valid direction
    JMP MapKey_Exit
    
MapKey_Left:
    MOV AL, DIR_LEFT
    CLC                         ; Valid direction
    JMP MapKey_Exit
    
MapKey_Right:
    MOV AL, DIR_RIGHT
    CLC                         ; Valid direction
    JMP MapKey_Exit
    
MapKey_NotDirection:
    STC                         ; Not a direction key
    
MapKey_Exit:
    POP BX
    RET
MapKeyToDirection ENDP

; ----------------------------------------------------------------------------
; IsSpecialKey - Check if key is a special command key
; Input:  AL = ASCII key code, AH = scan code
; Output: BL = special key type:
;         0 = Not special
;         1 = Hint (H)
;         2 = Toggle AI (Space)
;         3 = Exit (ESC)
;         4 = Restart (R)
;         5 = Debug (D)
;         6 = Mute (M)
;         7 = Increase Speed (+)
;         8 = Decrease Speed (-)
;         9 = Show Stats (Tab)
; Destroys: None (except BL)
; ----------------------------------------------------------------------------
IsSpecialKey PROC
    ; Check for special keys
    CMP AL, KEY_H               ; H key (hint)
    JE SpecialKey_Hint
    CMP AL, 'H'                 ; Uppercase H
    JE SpecialKey_Hint
    
    CMP AL, KEY_SPACE           ; Space (toggle AI)
    JE SpecialKey_ToggleAI
    
    CMP AL, KEY_ESC             ; ESC (exit)
    JE SpecialKey_Exit
    
    CMP AL, KEY_R               ; R key (restart)
    JE SpecialKey_Restart
    CMP AL, 'R'                 ; Uppercase R
    JE SpecialKey_Restart
    
    CMP AL, KEY_DEBUG           ; D key (debug)
    JE SpecialKey_Debug
    CMP AL, 'd'                 ; Lowercase d
    JE SpecialKey_Debug
    
    CMP AL, KEY_M               ; M key (mute/sound toggle)
    JE SpecialKey_Mute
    CMP AL, 'M'                 ; Uppercase M
    JE SpecialKey_Mute
    
    CMP AL, KEY_PLUS            ; + key (increase AI speed)
    JE SpecialKey_IncSpeed
    CMP AL, '='                 ; = key (also increase, same key as +)
    JE SpecialKey_IncSpeed
    
    CMP AL, KEY_MINUS           ; - key (decrease AI speed)
    JE SpecialKey_DecSpeed
    CMP AL, '_'                 ; _ key (also decrease, same key as -)
    JE SpecialKey_DecSpeed
    
    CMP AL, KEY_TAB             ; Tab key (show statistics)
    JE SpecialKey_ShowStats
    
    ; Not a special key
    MOV BL, 0
    JMP SpecialKey_Done
    
SpecialKey_Hint:
    MOV BL, 1
    JMP SpecialKey_Done
    
SpecialKey_ToggleAI:
    MOV BL, 2
    JMP SpecialKey_Done
    
SpecialKey_Exit:
    MOV BL, 3
    JMP SpecialKey_Done
    
SpecialKey_Restart:
    MOV BL, 4
    JMP SpecialKey_Done
    
SpecialKey_Debug:
    MOV BL, 5
    JMP SpecialKey_Done
    
SpecialKey_Mute:
    MOV BL, 6
    JMP SpecialKey_Done
    
SpecialKey_IncSpeed:
    MOV BL, 7
    JMP SpecialKey_Done
    
SpecialKey_DecSpeed:
    MOV BL, 8
    JMP SpecialKey_Done
    
SpecialKey_ShowStats:
    MOV BL, 9
    JMP SpecialKey_Done
    
SpecialKey_Mute:
    MOV BL, 6
    
SpecialKey_Done:
    RET
IsSpecialKey ENDP

; ----------------------------------------------------------------------------
; ProcessInput - Process keyboard input and return action
; Input:  None
; Output: BL = action type:
;         0 = No action
;         1 = Move (CL = direction)
;         2 = Hint requested
;         3 = Toggle AI mode
;         4 = Exit game
;         5 = Restart game
;         6 = Toggle debug mode
;         7 = Toggle sound
;         8 = Increase AI speed
;         9 = Decrease AI speed
;         10 = Show statistics
;         CL = direction (if BL = 1)
; Destroys: AH
; ----------------------------------------------------------------------------
ProcessInput PROC
    PUSH CX
    PUSH DX
    
    ; Get keyboard input
    CALL GetPlayerInput
    JZ ProcessInput_NoAction    ; No key pressed
    
    ; Save key codes
    MOV CL, AL                  ; CL = ASCII code
    MOV CH, AH                  ; CH = scan code
    
    ; Check if it's a direction key
    CALL MapKeyToDirection
    JNC ProcessInput_Movement   ; Valid direction key
    
    ; Not a direction key, check if special key
    MOV AL, CL                  ; Restore ASCII code
    MOV AH, CH                  ; Restore scan code
    CALL IsSpecialKey
    
    CMP BL, 0
    JE ProcessInput_NoAction    ; Not a special key either
    
    ; Special key pressed
    ; BL already contains special key type (1-9)
    INC BL                      ; Adjust to action type (2-10)
    JMP ProcessInput_Exit
    
ProcessInput_Movement:
    ; Direction key pressed
    MOV CL, AL                  ; CL = direction
    MOV BL, 1                   ; Action type = Move
    JMP ProcessInput_Exit
    
ProcessInput_NoAction:
    MOV BL, 0                   ; No action
    MOV CL, 0
    
ProcessInput_Exit:
    POP DX
    POP CX
    RET
ProcessInput ENDP

; ============================================================================
; PLAYER MOVEMENT AND COLLISION DETECTION
; ============================================================================

; ----------------------------------------------------------------------------
; CheckCollision - Check if player can move in a specific direction
; Input:  AL = direction (0=up, 1=down, 2=left, 3=right)
; Output: CF = 0 if move is valid (no collision)
;         CF = 1 if collision (wall or boundary)
;         BL = collision type (0=none, 1=wall, 2=boundary)
; Destroys: AH, CX, DX
; ----------------------------------------------------------------------------
CheckCollision PROC
    PUSH AX
    PUSH CX
    PUSH DX
    
    ; Get current player position
    MOV CL, Player.PosX         ; CL = current X
    MOV CH, Player.PosY         ; CH = current Y
    
    ; Calculate new position based on direction
    MOV DL, CL                  ; DL = new X
    MOV DH, CH                  ; DH = new Y
    
    ; Get direction from stack
    MOV AL, [BP+4]              ; Get direction parameter
    
    CMP AL, DIR_UP
    JE CheckColl_Up
    CMP AL, DIR_DOWN
    JE CheckColl_Down
    CMP AL, DIR_LEFT
    JE CheckColl_Left
    CMP AL, DIR_RIGHT
    JE CheckColl_Right
    JMP CheckColl_Invalid
    
CheckColl_Up:
    ; Check boundary
    CMP CH, 0
    JE CheckColl_Boundary
    DEC DH                      ; New Y = Y - 1
    ; Check wall
    MOV AL, CL
    MOV AH, CH
    PUSH CX
    MOV CL, DIR_UP              ; North wall
    CALL HasWall
    POP CX
    JNZ CheckColl_Wall          ; Wall exists
    JMP CheckColl_Valid
    
CheckColl_Down:
    ; Check boundary
    MOV AL, CH
    INC AL
    CMP AL, CurrentMaze.Height
    JAE CheckColl_Boundary
    INC DH                      ; New Y = Y + 1
    ; Check wall
    MOV AL, CL
    MOV AH, CH
    PUSH CX
    MOV CL, DIR_DOWN            ; South wall
    CALL HasWall
    POP CX
    JNZ CheckColl_Wall          ; Wall exists
    JMP CheckColl_Valid
    
CheckColl_Left:
    ; Check boundary
    CMP CL, 0
    JE CheckColl_Boundary
    DEC DL                      ; New X = X - 1
    ; Check wall
    MOV AL, CL
    MOV AH, CH
    PUSH CX
    MOV CL, DIR_LEFT            ; West wall
    CALL HasWall
    POP CX
    JNZ CheckColl_Wall          ; Wall exists
    JMP CheckColl_Valid
    
CheckColl_Right:
    ; Check boundary
    MOV AL, CL
    INC AL
    CMP AL, CurrentMaze.Width
    JAE CheckColl_Boundary
    INC DL                      ; New X = X + 1
    ; Check wall
    MOV AL, CL
    MOV AH, CH
    PUSH CX
    MOV CL, DIR_RIGHT           ; East wall
    CALL HasWall
    POP CX
    JNZ CheckColl_Wall          ; Wall exists
    JMP CheckColl_Valid
    
CheckColl_Boundary:
    MOV BL, 2                   ; Boundary collision
    STC                         ; Set carry flag (collision)
    JMP CheckColl_Exit
    
CheckColl_Wall:
    MOV BL, 1                   ; Wall collision
    STC                         ; Set carry flag (collision)
    JMP CheckColl_Exit
    
CheckColl_Valid:
    MOV BL, 0                   ; No collision
    CLC                         ; Clear carry flag (valid move)
    JMP CheckColl_Exit
    
CheckColl_Invalid:
    MOV BL, 2                   ; Invalid direction treated as boundary
    STC
    
CheckColl_Exit:
    POP DX
    POP CX
    POP AX
    RET
CheckCollision ENDP

; ----------------------------------------------------------------------------
; MovePlayer - Move player in specified direction if valid
; Input:  AL = direction (0=up, 1=down, 2=left, 3=right)
; Output: CF = 0 if move successful
;         CF = 1 if move blocked (collision)
;         BL = collision type (0=none, 1=wall, 2=boundary)
; Destroys: AH, CX, DX
; ----------------------------------------------------------------------------
MovePlayer PROC
    PUSH AX
    PUSH CX
    PUSH DX
    
    ; Save direction
    MOV CL, AL
    
    ; Check for collision
    CALL CheckCollision
    JC MovePlayer_Blocked       ; Collision detected
    
    ; No collision, update player position
    MOV AL, CL                  ; Restore direction
    
    CMP AL, DIR_UP
    JE MovePlayer_Up
    CMP AL, DIR_DOWN
    JE MovePlayer_Down
    CMP AL, DIR_LEFT
    JE MovePlayer_Left
    CMP AL, DIR_RIGHT
    JE MovePlayer_Right
    JMP MovePlayer_Invalid
    
MovePlayer_Up:
    DEC Player.PosY
    JMP MovePlayer_Success
    
MovePlayer_Down:
    INC Player.PosY
    JMP MovePlayer_Success
    
MovePlayer_Left:
    DEC Player.PosX
    JMP MovePlayer_Success
    
MovePlayer_Right:
    INC Player.PosX
    JMP MovePlayer_Success
    
MovePlayer_Success:
    ; Increment step counter
    INC Player.Steps
    
    ; Play movement sound effect
    CALL PlayMoveSound
    
    ; Clear carry flag (success)
    MOV BL, 0
    CLC
    JMP MovePlayer_Exit
    
MovePlayer_Blocked:
    ; Collision occurred, BL already set by CheckCollision
    
    ; Play collision sound effect
    CALL PlayCollisionSound
    
    STC                         ; Set carry flag (blocked)
    JMP MovePlayer_Exit
    
MovePlayer_Invalid:
    MOV BL, 2                   ; Invalid direction
    STC
    
MovePlayer_Exit:
    POP DX
    POP CX
    POP AX
    RET
MovePlayer ENDP

; ----------------------------------------------------------------------------
; GetPlayerPosition - Get current player position
; Input:  None
; Output: AL = player X coordinate
;         AH = player Y coordinate
; Destroys: None
; ----------------------------------------------------------------------------
GetPlayerPosition PROC
    MOV AL, Player.PosX
    MOV AH, Player.PosY
    RET
GetPlayerPosition ENDP

; ----------------------------------------------------------------------------
; SetPlayerPosition - Set player position (for initialization/restart)
; Input:  AL = X coordinate
;         AH = Y coordinate
; Output: None
; Destroys: None
; ----------------------------------------------------------------------------
SetPlayerPosition PROC
    MOV Player.PosX, AL
    MOV Player.PosY, AH
    RET
SetPlayerPosition ENDP

; ----------------------------------------------------------------------------
; ResetPlayerStats - Reset player statistics (steps, hints)
; Input:  None
; Output: Player.Steps = 0, Player.Hints = 0
; Destroys: None
; ----------------------------------------------------------------------------
ResetPlayerStats PROC
    MOV Player.Steps, 0
    MOV Player.Hints, 0
    RET
ResetPlayerStats ENDP

; ----------------------------------------------------------------------------
; IncrementHintCounter - Increment the hint usage counter
; Input:  None
; Output: Player.Hints incremented
; Destroys: None
; ----------------------------------------------------------------------------
IncrementHintCounter PROC
    INC Player.Hints
    RET
IncrementHintCounter ENDP

; ============================================================================
; GOAL DETECTION AND WIN CONDITION
; ============================================================================

; ----------------------------------------------------------------------------
; CheckGoalReached - Check if player has reached the goal
; Input:  None
; Output: ZF = 1 if goal reached, ZF = 0 if not reached
; Destroys: AL, AH
; ----------------------------------------------------------------------------
CheckGoalReached PROC
    ; Compare player position with goal position
    MOV AL, Player.PosX
    CMP AL, CurrentMaze.GoalX
    JNE CheckGoal_NotReached
    
    MOV AL, Player.PosY
    CMP AL, CurrentMaze.GoalY
    JNE CheckGoal_NotReached
    
    ; Goal reached - set ZF = 1
    CMP AL, AL                  ; Always sets ZF = 1
    JMP CheckGoal_Exit
    
CheckGoal_NotReached:
    ; Goal not reached - set ZF = 0
    OR AL, 1                    ; Sets ZF = 0
    
CheckGoal_Exit:
    RET
CheckGoalReached ENDP

; ----------------------------------------------------------------------------
; Message strings for win screen
; ----------------------------------------------------------------------------
WinMessage          DB "CONGRATULATIONS! You solved the maze!", 0
StatsMessage        DB "Statistics:", 0
StepsLabel          DB "Total Steps: ", 0
HintsLabel          DB "Hints Used: ", 0
TimeLabel           DB "Time Elapsed: ", 0
SecondsLabel        DB " seconds", 0
PromptMessage       DB "Press R to restart or ESC to exit", 0

; ----------------------------------------------------------------------------
; DisplayWinMessage - Display win message with statistics
; Input:  None (reads from Player and Logger structures)
; Output: Win screen displayed
; Destroys: AX, BX, CX, DX, SI
; ----------------------------------------------------------------------------
DisplayWinMessage PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    
    ; Stop timer
    CALL StopTimer
    
    ; Play victory melody
    CALL PlayWinMelody
    
    ; Clear screen
    CALL ClearScreen
    
    ; Display congratulations message (centered at row 8)
    MOV DH, 8                   ; Row 8
    MOV DL, 20                  ; Column 20 (approximate center)
    LEA SI, WinMessage
    MOV BL, 0Eh                 ; Yellow color
    CALL WriteString
    
    ; Display "Statistics:" (row 10)
    MOV DH, 10
    MOV DL, 30
    LEA SI, StatsMessage
    MOV BL, 0Fh                 ; White color
    CALL WriteString
    
    ; Display "Total Steps: X" (row 12)
    MOV DH, 12
    MOV DL, 28
    LEA SI, StepsLabel
    MOV BL, 07h                 ; Gray color
    CALL WriteString
    
    ; Convert steps to string and display
    MOV AX, Player.Steps
    MOV DH, 12
    MOV DL, 42                  ; After "Total Steps: "
    MOV BL, 0Ah                 ; Green color
    CALL DisplayNumber
    
    ; Display "Hints Used: X" (row 13)
    MOV DH, 13
    MOV DL, 28
    LEA SI, HintsLabel
    MOV BL, 07h                 ; Gray color
    CALL WriteString
    
    ; Convert hints to string and display
    MOV AL, Player.Hints
    MOV AH, 0
    MOV DH, 13
    MOV DL, 42                  ; After "Hints Used: "
    MOV BL, 0Ah                 ; Green color
    CALL DisplayNumber
    
    ; Display "Time Elapsed: X seconds" (row 14)
    MOV DH, 14
    MOV DL, 28
    LEA SI, TimeLabel
    MOV BL, 07h                 ; Gray color
    CALL WriteString
    
    ; Calculate elapsed time in seconds
    CALL CalculateElapsedTime   ; Returns AX = seconds
    MOV DH, 14
    MOV DL, 42                  ; After "Time Elapsed: "
    MOV BL, 0Ah                 ; Green color
    CALL DisplayNumber
    
    ; Display " seconds"
    MOV DH, 14
    MOV DL, 45                  ; After number
    LEA SI, SecondsLabel
    MOV BL, 07h
    CALL WriteString
    
    ; Display prompt message (row 18)
    MOV DH, 18
    MOV DL, 22
    LEA SI, PromptMessage
    MOV BL, 0Bh                 ; Cyan color
    CALL WriteString
    
    ; Change game state to completed
    MOV GameState, STATE_COMPLETED
    
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
DisplayWinMessage ENDP

; ----------------------------------------------------------------------------
; DisplayNumber - Display a number at specified position
; Input:  AX = number to display (0-65535)
;         DH = row, DL = column
;         BL = attribute (color)
; Output: Number displayed on screen
; Destroys: AX, CX, SI
; ----------------------------------------------------------------------------
DisplayNumber PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    
    ; Convert number to string
    LEA SI, NumberBuffer
    CALL NumberToString         ; Converts AX to string at SI
    
    ; Display the string
    CALL WriteString
    
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
DisplayNumber ENDP

; ----------------------------------------------------------------------------
; Buffer for number to string conversion
; ----------------------------------------------------------------------------
NumberBuffer        DB 6 DUP(0) ; Max 5 digits + null terminator

; ----------------------------------------------------------------------------
; NumberToString - Convert number to decimal string
; Input:  AX = number to convert
;         SI = pointer to buffer (at least 6 bytes)
; Output: String written to buffer (null-terminated)
; Destroys: AX, BX, CX, DX
; ----------------------------------------------------------------------------
NumberToString PROC
    PUSH SI
    PUSH DI
    
    ; Handle zero case
    CMP AX, 0
    JNE NumToStr_NotZero
    MOV BYTE PTR [SI], '0'
    INC SI
    MOV BYTE PTR [SI], 0
    JMP NumToStr_Done
    
NumToStr_NotZero:
    ; Save starting position
    MOV DI, SI
    
    ; Convert digits (in reverse order)
    MOV BX, 10                  ; Divisor
    
NumToStr_Loop:
    CMP AX, 0
    JE NumToStr_Reverse
    
    XOR DX, DX                  ; Clear DX for division
    DIV BX                      ; AX = AX / 10, DX = AX % 10
    
    ; Convert remainder to ASCII
    ADD DL, '0'
    MOV [SI], DL
    INC SI
    
    JMP NumToStr_Loop
    
NumToStr_Reverse:
    ; Null terminate
    MOV BYTE PTR [SI], 0
    
    ; Reverse the string
    DEC SI                      ; Point to last digit
    
NumToStr_RevLoop:
    CMP DI, SI
    JAE NumToStr_Done           ; Pointers crossed, done
    
    ; Swap characters
    MOV AL, [DI]
    MOV AH, [SI]
    MOV [DI], AH
    MOV [SI], AL
    
    INC DI
    DEC SI
    JMP NumToStr_RevLoop
    
NumToStr_Done:
    POP DI
    POP SI
    RET
NumberToString ENDP

; ----------------------------------------------------------------------------
; StopTimer - Stop the game timer
; Input:  None
; Output: EndTime updated with current time
; Destroys: AX, CX, DX
; ----------------------------------------------------------------------------
StopTimer PROC
    PUSH AX
    PUSH CX
    PUSH DX
    
    ; Get current time from BIOS
    MOV AH, 00h
    INT 1Ah                     ; CX:DX = tick count
    
    ; Store end time
    MOV WORD PTR EndTime, DX
    MOV WORD PTR EndTime+2, CX
    
    POP DX
    POP CX
    POP AX
    RET
StopTimer ENDP

; ----------------------------------------------------------------------------
; CalculateElapsedTime - Calculate elapsed time in seconds
; Input:  None (uses StartTime and EndTime)
; Output: AX = elapsed time in seconds
; Destroys: BX, CX, DX
; ----------------------------------------------------------------------------
CalculateElapsedTime PROC
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Calculate elapsed ticks
    ; Ticks = EndTime - StartTime
    MOV AX, WORD PTR EndTime
    MOV DX, WORD PTR EndTime+2
    SUB AX, WORD PTR StartTime
    SBB DX, WORD PTR StartTime+2
    
    ; Convert ticks to seconds
    ; BIOS timer ticks at 18.2 Hz (approximately 18.2 ticks per second)
    ; Seconds = Ticks / 18.2 ≈ Ticks / 18
    
    ; DX:AX contains ticks, divide by 18
    MOV BX, 18
    DIV BX                      ; AX = ticks / 18 (seconds)
    
    POP DX
    POP CX
    POP BX
    RET
CalculateElapsedTime ENDP

; ----------------------------------------------------------------------------
; WaitForRestartOrExit - Wait for player to press R or ESC after winning
; Input:  None
; Output: AL = action (0 = restart, 1 = exit)
; Destroys: AH
; ----------------------------------------------------------------------------
WaitForRestartOrExit PROC
    PUSH BX
    PUSH CX
    PUSH DX
    
WaitRestart_Loop:
    ; Get keyboard input (blocking)
    MOV AH, 00h                 ; Wait for keystroke
    INT 16h                     ; AL = ASCII, AH = scan code
    
    ; Check for R key (restart)
    CMP AL, KEY_R
    JE WaitRestart_Restart
    CMP AL, 'R'
    JE WaitRestart_Restart
    
    ; Check for ESC key (exit)
    CMP AL, KEY_ESC
    JE WaitRestart_Exit
    
    ; Invalid key, wait for another
    JMP WaitRestart_Loop
    
WaitRestart_Restart:
    MOV AL, 0                   ; Return 0 for restart
    JMP WaitRestart_Done
    
WaitRestart_Exit:
    MOV AL, 1                   ; Return 1 for exit
    
WaitRestart_Done:
    POP DX
    POP CX
    POP BX
    RET
WaitForRestartOrExit ENDP


; ============================================================================
; AI PATHFINDING - DFS STACK OPERATIONS
; ============================================================================

; ----------------------------------------------------------------------------
; PushStack - Push a cell position onto the DFS stack
; Input:  AL = X coordinate, AH = Y coordinate
; Output: CF = 0 on success, CF = 1 on overflow
; Destroys: BX
; ----------------------------------------------------------------------------
PushStack PROC
    PUSH AX
    PUSH BX
    
    ; Check for stack overflow
    MOV BX, StackPtr
    CMP BX, DFS_STACK_SIZE
    JAE PushStack_Overflow
    
    ; Push X coordinate
    LEA BX, DFSStack
    ADD BX, StackPtr
    MOV [BX], AL
    INC StackPtr
    
    ; Push Y coordinate
    LEA BX, DFSStack
    ADD BX, StackPtr
    MOV [BX], AH
    INC StackPtr
    
    ; Success
    CLC
    JMP PushStack_Exit
    
PushStack_Overflow:
    MOV LastError, ERR_STACK_OVERFLOW
    STC
    
PushStack_Exit:
    POP BX
    POP AX
    RET
PushStack ENDP

; ----------------------------------------------------------------------------
; PopStack - Pop a cell position from the DFS stack
; Input:  None
; Output: AL = X coordinate, AH = Y coordinate
;         CF = 0 on success, CF = 1 if stack is empty
; Destroys: BX
; ----------------------------------------------------------------------------
PopStack PROC
    PUSH BX
    
    ; Check if stack is empty
    CMP StackPtr, 0
    JE PopStack_Empty
    
    ; Pop Y coordinate
    DEC StackPtr
    LEA BX, DFSStack
    ADD BX, StackPtr
    MOV AH, [BX]
    
    ; Pop X coordinate
    DEC StackPtr
    LEA BX, DFSStack
    ADD BX, StackPtr
    MOV AL, [BX]
    
    ; Success
    CLC
    JMP PopStack_Exit
    
PopStack_Empty:
    STC
    
PopStack_Exit:
    POP BX
    RET
PopStack ENDP

; ----------------------------------------------------------------------------
; IsStackEmpty - Check if the DFS stack is empty
; Input:  None
; Output: ZF = 1 if stack is empty, ZF = 0 if not empty
; Destroys: None
; ----------------------------------------------------------------------------
IsStackEmpty PROC
    CMP StackPtr, 0
    RET
IsStackEmpty ENDP

; ----------------------------------------------------------------------------
; ClearStack - Clear the DFS stack
; Input:  None
; Output: StackPtr reset to 0
; Destroys: None
; ----------------------------------------------------------------------------
ClearStack PROC
    MOV StackPtr, 0
    RET
ClearStack ENDP

; ============================================================================
; AI PATHFINDING - BFS QUEUE OPERATIONS
; ============================================================================

; ----------------------------------------------------------------------------
; Enqueue - Add a cell position to the BFS queue (circular buffer)
; Input:  AL = X coordinate, AH = Y coordinate
; Output: CF = 0 on success, CF = 1 on queue full
; Destroys: BX, CX
; ----------------------------------------------------------------------------
Enqueue PROC
    PUSH AX
    PUSH BX
    PUSH CX
    
    ; Calculate next tail position
    MOV BX, QueueTail
    MOV CX, BX
    ADD CX, 2                   ; Each entry is 2 bytes (X, Y)
    CMP CX, BFS_QUEUE_SIZE
    JB Enqueue_NoWrap
    XOR CX, CX                  ; Wrap around to 0
    
Enqueue_NoWrap:
    ; Check if queue is full (next tail == head)
    CMP CX, QueueHead
    JE Enqueue_Full
    
    ; Store X coordinate
    LEA BX, BFSQueue
    ADD BX, QueueTail
    MOV [BX], AL
    
    ; Store Y coordinate
    INC BX
    MOV [BX], AH
    
    ; Update tail pointer
    MOV QueueTail, CX
    
    ; Success
    CLC
    JMP Enqueue_Exit
    
Enqueue_Full:
    MOV LastError, ERR_STACK_OVERFLOW  ; Reuse error code for queue overflow
    STC
    
Enqueue_Exit:
    POP CX
    POP BX
    POP AX
    RET
Enqueue ENDP

; ----------------------------------------------------------------------------
; Dequeue - Remove a cell position from the BFS queue
; Input:  None
; Output: AL = X coordinate, AH = Y coordinate
;         CF = 0 on success, CF = 1 if queue is empty
; Destroys: BX, CX
; ----------------------------------------------------------------------------
Dequeue PROC
    PUSH BX
    PUSH CX
    
    ; Check if queue is empty (head == tail)
    MOV BX, QueueHead
    CMP BX, QueueTail
    JE Dequeue_Empty
    
    ; Get X coordinate
    LEA BX, BFSQueue
    ADD BX, QueueHead
    MOV AL, [BX]
    
    ; Get Y coordinate
    INC BX
    MOV AH, [BX]
    
    ; Calculate next head position
    MOV CX, QueueHead
    ADD CX, 2                   ; Each entry is 2 bytes
    CMP CX, BFS_QUEUE_SIZE
    JB Dequeue_NoWrap
    XOR CX, CX                  ; Wrap around to 0
    
Dequeue_NoWrap:
    ; Update head pointer
    MOV QueueHead, CX
    
    ; Success
    CLC
    JMP Dequeue_Exit
    
Dequeue_Empty:
    STC
    
Dequeue_Exit:
    POP CX
    POP BX
    RET
Dequeue ENDP

; ----------------------------------------------------------------------------
; IsQueueEmpty - Check if the BFS queue is empty
; Input:  None
; Output: ZF = 1 if queue is empty, ZF = 0 if not empty
; Destroys: None
; ----------------------------------------------------------------------------
IsQueueEmpty PROC
    PUSH AX
    MOV AX, QueueHead
    CMP AX, QueueTail
    POP AX
    RET
IsQueueEmpty ENDP

; ----------------------------------------------------------------------------
; IsQueueFull - Check if the BFS queue is full
; Input:  None
; Output: ZF = 1 if queue is full, ZF = 0 if not full
; Destroys: None
; ----------------------------------------------------------------------------
IsQueueFull PROC
    PUSH AX
    PUSH BX
    
    ; Calculate next tail position
    MOV AX, QueueTail
    ADD AX, 2                   ; Each entry is 2 bytes
    CMP AX, BFS_QUEUE_SIZE
    JB IsQFull_NoWrap
    XOR AX, AX                  ; Wrap around to 0
    
IsQFull_NoWrap:
    ; Check if next tail == head
    MOV BX, QueueHead
    CMP AX, BX
    
    POP BX
    POP AX
    RET
IsQueueFull ENDP

; ----------------------------------------------------------------------------
; ClearQueue - Clear the BFS queue
; Input:  None
; Output: QueueHead and QueueTail reset to 0
; Destroys: None
; ----------------------------------------------------------------------------
ClearQueue PROC
    MOV QueueHead, 0
    MOV QueueTail, 0
    RET
ClearQueue ENDP

; ============================================================================
; AI PATHFINDING - DFS ALGORITHM
; ============================================================================

; ----------------------------------------------------------------------------
; Maximum iterations to prevent infinite loops
; ----------------------------------------------------------------------------
MAX_DFS_ITERATIONS  EQU 10000

; ----------------------------------------------------------------------------
; GetNeighbors - Find valid adjacent cells (no wall blocking)
; Input:  AL = X coordinate, AH = Y coordinate
; Output: BX = count of valid neighbors (0-4)
;         NeighborList filled with neighbor coordinates
; Destroys: CX, DX, SI
; ----------------------------------------------------------------------------
GetNeighbors PROC
    PUSH AX
    PUSH DI
    
    MOV BX, 0                   ; Neighbor count
    LEA DI, NeighborList
    
    ; Save current position
    MOV CL, AL                  ; CL = X
    MOV CH, AH                  ; CH = Y
    
    ; Check North neighbor (X, Y-1)
    CMP CH, 0                   ; Check if Y > 0
    JE GetNeigh_CheckSouth
    ; Check if there's a wall blocking North
    MOV AL, CL
    MOV AH, CH
    PUSH CX
    MOV CL, 0                   ; North direction
    CALL HasWall
    POP CX
    JNZ GetNeigh_CheckSouth     ; Wall exists, skip
    ; Add to neighbor list
    MOV AL, CL
    MOV AH, CH
    DEC AH                      ; Y-1
    MOV [DI], AL                ; Store X
    INC DI
    MOV [DI], AH                ; Store Y
    INC DI
    INC BX                      ; Increment count
    
GetNeigh_CheckSouth:
    ; Check South neighbor (X, Y+1)
    MOV AL, CL
    MOV AH, CH
    INC AH                      ; Y+1
    CMP AH, CurrentMaze.Height
    JAE GetNeigh_CheckEast      ; Skip if out of bounds
    ; Check if there's a wall blocking South
    MOV AL, CL
    MOV AH, CH
    PUSH CX
    MOV CL, 1                   ; South direction
    CALL HasWall
    POP CX
    JNZ GetNeigh_CheckEast      ; Wall exists, skip
    ; Add to neighbor list
    MOV AL, CL
    MOV AH, CH
    INC AH                      ; Y+1
    MOV [DI], AL                ; Store X
    INC DI
    MOV [DI], AH                ; Store Y
    INC DI
    INC BX                      ; Increment count
    
GetNeigh_CheckEast:
    ; Check East neighbor (X+1, Y)
    MOV AL, CL
    INC AL                      ; X+1
    CMP AL, CurrentMaze.Width
    JAE GetNeigh_CheckWest      ; Skip if out of bounds
    ; Check if there's a wall blocking East
    MOV AL, CL
    MOV AH, CH
    PUSH CX
    MOV CL, 2                   ; East direction
    CALL HasWall
    POP CX
    JNZ GetNeigh_CheckWest      ; Wall exists, skip
    ; Add to neighbor list
    MOV AL, CL
    INC AL                      ; X+1
    MOV AH, CH
    MOV [DI], AL                ; Store X
    INC DI
    MOV [DI], AH                ; Store Y
    INC DI
    INC BX                      ; Increment count
    
GetNeigh_CheckWest:
    ; Check West neighbor (X-1, Y)
    CMP CL, 0                   ; Check if X > 0
    JE GetNeigh_Done
    ; Check if there's a wall blocking West
    MOV AL, CL
    MOV AH, CH
    PUSH CX
    MOV CL, 3                   ; West direction
    CALL HasWall
    POP CX
    JNZ GetNeigh_Done           ; Wall exists, skip
    ; Add to neighbor list
    MOV AL, CL
    DEC AL                      ; X-1
    MOV AH, CH
    MOV [DI], AL                ; Store X
    INC DI
    MOV [DI], AH                ; Store Y
    INC DI
    INC BX                      ; Increment count
    
GetNeigh_Done:
    POP DI
    POP AX
    RET
GetNeighbors ENDP

; ----------------------------------------------------------------------------
; DFS_Solve - Solve maze using Depth-First Search algorithm
; Input:  AL = start X, AH = start Y, DL = goal X, DH = goal Y
; Output: CF = 0 if solution found, CF = 1 if no solution
;         PathBuffer filled with solution path
;         Logger.NodesExplored updated
; Destroys: BX, CX, SI, DI
; ----------------------------------------------------------------------------
DFS_Solve PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI
    
    ; Save goal position
    MOV BYTE PTR [BP-2], DL     ; Goal X
    MOV BYTE PTR [BP-1], DH     ; Goal Y
    
    ; Initialize
    CALL ClearAllVisited
    CALL ClearStack
    
    ; Reset nodes explored counter
    MOV Logger.NodesExplored, 0
    
    ; Initialize PathBuffer - set all parent indices to -1 (0FFFFh)
    LEA DI, PathBuffer
    MOV CX, PATH_BUFFER_SIZE
DFS_InitPath:
    MOV WORD PTR [DI + PathNode.ParentIdx], 0FFFFh
    ADD DI, SIZE PathNode
    LOOP DFS_InitPath
    
    ; Push start position onto stack
    CALL PushStack
    JC DFS_Error
    
    ; Mark start as visited
    CALL MarkVisited
    
    ; Store start in PathBuffer at index 0
    LEA DI, PathBuffer
    MOV [DI + PathNode.X], AL
    MOV [DI + PathNode.Y], AH
    MOV WORD PTR [DI + PathNode.ParentIdx], 0FFFFh  ; No parent
    
    ; Iteration counter to prevent infinite loops
    MOV SI, 0                   ; SI = iteration counter
    
DFS_Loop:
    ; Check iteration limit
    INC SI
    CMP SI, MAX_DFS_ITERATIONS
    JAE DFS_NoSolution
    
    ; Check if stack is empty
    CALL IsStackEmpty
    JZ DFS_NoSolution           ; Stack empty, no solution
    
    ; Pop current position
    CALL PopStack
    JC DFS_NoSolution
    
    ; Increment nodes explored
    INC Logger.NodesExplored
    
    ; Save current position
    MOV CL, AL                  ; CL = current X
    MOV CH, AH                  ; CH = current Y
    
    ; Check if we reached the goal
    CMP AL, BYTE PTR [BP-2]     ; Compare with goal X
    JNE DFS_NotGoal
    CMP AH, BYTE PTR [BP-1]     ; Compare with goal Y
    JNE DFS_NotGoal
    
    ; Goal reached! Success
    CLC
    JMP DFS_Exit
    
DFS_NotGoal:
    ; Get valid neighbors
    MOV AL, CL
    MOV AH, CH
    CALL GetNeighbors           ; BX = neighbor count
    
    ; Process each neighbor
    CMP BX, 0
    JE DFS_Loop                 ; No neighbors, continue
    
    ; Iterate through neighbors
    LEA DI, NeighborList
    MOV DX, BX                  ; DX = neighbor count
    
DFS_ProcessNeighbors:
    CMP DX, 0
    JE DFS_Loop
    
    ; Get neighbor coordinates
    MOV AL, [DI]                ; AL = neighbor X
    INC DI
    MOV AH, [DI]                ; AH = neighbor Y
    INC DI
    
    ; Check if already visited
    PUSH AX
    PUSH DX
    PUSH DI
    CALL IsVisited
    POP DI
    POP DX
    POP AX
    JZ DFS_NextNeighbor         ; Already visited, skip
    
    ; Mark as visited
    PUSH AX
    PUSH DX
    PUSH DI
    CALL MarkVisited
    POP DI
    POP DX
    POP AX
    
    ; Calculate current cell index for parent pointer
    PUSH AX
    PUSH DX
    MOV AL, CL
    MOV AH, CH
    CALL GetCellIndex           ; AX = current cell index
    MOV BX, AX                  ; BX = parent index
    POP DX
    POP AX
    
    ; Calculate neighbor cell index
    PUSH AX
    PUSH BX
    PUSH DX
    CALL GetCellIndex           ; AX = neighbor cell index
    MOV SI, AX                  ; SI = neighbor index
    POP DX
    POP BX
    POP AX
    
    ; Store neighbor in PathBuffer with parent pointer
    PUSH AX
    PUSH BX
    PUSH DX
    MOV AX, SI                  ; AX = neighbor index
    MOV CX, SIZE PathNode
    MUL CX                      ; AX = offset in PathBuffer
    LEA DI, PathBuffer
    ADD DI, AX
    POP DX
    POP BX
    POP AX
    
    ; Store neighbor data
    MOV [DI + PathNode.X], AL
    MOV [DI + PathNode.Y], AH
    MOV [DI + PathNode.ParentIdx], BX
    
    ; Push neighbor onto stack
    PUSH AX
    PUSH DX
    PUSH DI
    CALL PushStack
    POP DI
    POP DX
    POP AX
    JC DFS_Error
    
DFS_NextNeighbor:
    DEC DX
    JMP DFS_ProcessNeighbors
    
DFS_NoSolution:
    MOV LastError, ERR_NO_SOLUTION
    STC
    JMP DFS_Exit
    
DFS_Error:
    STC
    
DFS_Exit:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
DFS_Solve ENDP

; ============================================================================
; AI PATHFINDING - BFS ALGORITHM
; ============================================================================

; ----------------------------------------------------------------------------
; Maximum iterations for BFS to prevent infinite loops
; ----------------------------------------------------------------------------
MAX_BFS_ITERATIONS  EQU 10000

; ----------------------------------------------------------------------------
; BFS_Solve - Solve maze using Breadth-First Search algorithm
; Input:  AL = start X, AH = start Y, DL = goal X, DH = goal Y
; Output: CF = 0 if solution found, CF = 1 if no solution
;         PathBuffer filled with solution path (guaranteed shortest path)
;         Logger.NodesExplored updated
; Destroys: BX, CX, SI, DI
; ----------------------------------------------------------------------------
BFS_Solve PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI
    
    ; Save goal position on stack
    PUSH DX                     ; Save goal X and Y
    
    ; Initialize
    CALL ClearAllVisited
    CALL ClearQueue
    
    ; Reset nodes explored counter
    MOV Logger.NodesExplored, 0
    
    ; Initialize PathBuffer - set all parent indices to -1 (0FFFFh)
    LEA DI, PathBuffer
    MOV CX, PATH_BUFFER_SIZE
BFS_InitPath:
    MOV WORD PTR [DI + PathNode.ParentIdx], 0FFFFh
    ADD DI, SIZE PathNode
    LOOP BFS_InitPath
    
    ; Enqueue start position
    CALL Enqueue
    JC BFS_Error
    
    ; Mark start as visited
    CALL MarkVisited
    
    ; Store start in PathBuffer at index 0
    LEA DI, PathBuffer
    MOV [DI + PathNode.X], AL
    MOV [DI + PathNode.Y], AH
    MOV WORD PTR [DI + PathNode.ParentIdx], 0FFFFh  ; No parent
    
    ; Iteration counter to prevent infinite loops
    MOV SI, 0                   ; SI = iteration counter
    
BFS_Loop:
    ; Check iteration limit
    INC SI
    CMP SI, MAX_BFS_ITERATIONS
    JAE BFS_NoSolution
    
    ; Check if queue is empty
    CALL IsQueueEmpty
    JZ BFS_NoSolution           ; Queue empty, no solution
    
    ; Dequeue current position
    CALL Dequeue
    JC BFS_NoSolution
    
    ; Increment nodes explored
    INC Logger.NodesExplored
    
    ; Save current position
    MOV CL, AL                  ; CL = current X
    MOV CH, AH                  ; CH = current Y
    
    ; Get goal position from stack
    MOV BX, SP
    ADD BX, 12                  ; Adjust for pushed registers (6 words = 12 bytes)
    MOV DL, [BX]                ; Goal X
    MOV DH, [BX+1]              ; Goal Y
    
    ; Check if we reached the goal
    CMP CL, DL                  ; Compare with goal X
    JNE BFS_NotGoal
    CMP CH, DH                  ; Compare with goal Y
    JNE BFS_NotGoal
    
    ; Goal reached! Success
    POP DX                      ; Clean up stack
    CLC
    JMP BFS_Exit
    
BFS_NotGoal:
    ; Get valid neighbors
    MOV AL, CL
    MOV AH, CH
    CALL GetNeighbors           ; BX = neighbor count
    
    ; Process each neighbor
    CMP BX, 0
    JE BFS_Loop                 ; No neighbors, continue
    
    ; Iterate through neighbors
    LEA DI, NeighborList
    PUSH BX                     ; Save neighbor count
    
BFS_ProcessNeighbors:
    POP DX                      ; DX = remaining neighbor count
    CMP DX, 0
    JE BFS_Loop
    PUSH DX                     ; Save it back
    
    ; Get neighbor coordinates
    MOV AL, [DI]                ; AL = neighbor X
    INC DI
    MOV AH, [DI]                ; AH = neighbor Y
    INC DI
    
    ; Check if already visited
    PUSH AX
    PUSH DI
    CALL IsVisited
    POP DI
    POP AX
    JZ BFS_NextNeighbor         ; Already visited, skip
    
    ; Mark as visited
    PUSH AX
    PUSH DI
    CALL MarkVisited
    POP DI
    POP AX
    
    ; Calculate current cell index for parent pointer
    PUSH AX
    PUSH DI
    MOV AL, CL
    MOV AH, CH
    CALL GetCellIndex           ; AX = current cell index
    MOV BX, AX                  ; BX = parent index
    POP DI
    POP AX
    
    ; Calculate neighbor cell index
    PUSH AX
    PUSH BX
    PUSH DI
    CALL GetCellIndex           ; AX = neighbor cell index
    PUSH AX                     ; Save neighbor index
    POP SI                      ; SI = neighbor index
    POP DI
    POP BX
    POP AX
    
    ; Store neighbor in PathBuffer with parent pointer
    PUSH AX
    PUSH BX
    PUSH DI
    MOV AX, SI                  ; AX = neighbor index
    PUSH DX
    MOV DX, SIZE PathNode
    PUSH CX
    MOV CX, DX
    MUL CX                      ; AX = offset in PathBuffer
    POP CX
    POP DX
    LEA SI, PathBuffer
    ADD SI, AX
    POP DI
    POP BX
    POP AX
    
    ; Store neighbor data
    MOV [SI + PathNode.X], AL
    MOV [SI + PathNode.Y], AH
    MOV [SI + PathNode.ParentIdx], BX
    
    ; Enqueue neighbor
    PUSH AX
    PUSH DI
    CALL Enqueue
    POP DI
    POP AX
    JC BFS_Error_Pop
    
BFS_NextNeighbor:
    JMP BFS_ProcessNeighbors
    
BFS_NoSolution:
    POP DX                      ; Clean up stack (goal position)
    MOV LastError, ERR_NO_SOLUTION
    STC
    JMP BFS_Exit
    
BFS_Error_Pop:
    POP DX                      ; Clean up neighbor count
BFS_Error:
    POP DX                      ; Clean up goal position
    STC
    
BFS_Exit:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
BFS_Solve ENDP

; ============================================================================
; AI PATHFINDING - A* ALGORITHM
; ============================================================================

; ----------------------------------------------------------------------------
; A* Priority Queue Data Structure
; Priority queue for A* open set, sorted by f-score
; ----------------------------------------------------------------------------
AStarQueue      DB 800 DUP(?)   ; Priority queue (same size as BFS queue)
AStarQueueSize  DW 0             ; Current number of elements in queue

; ----------------------------------------------------------------------------
; Maximum iterations for A* to prevent infinite loops
; ----------------------------------------------------------------------------
MAX_ASTAR_ITERATIONS  EQU 10000

; ----------------------------------------------------------------------------
; InsertPriorityQueue - Insert a node into priority queue maintaining f-score order
; Input:  AL = X coordinate, AH = Y coordinate
;         BX = f-score for this node
; Output: CF = 0 on success, CF = 1 on queue full
; Destroys: CX, DX, SI, DI
; ----------------------------------------------------------------------------
InsertPriorityQueue PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI
    
    ; Check if queue is full (max 400 entries, each 4 bytes: X, Y, f-score_low, f-score_high)
    MOV CX, AStarQueueSize
    CMP CX, 200                 ; Max 200 entries (800 bytes / 4 bytes per entry)
    JAE InsertPQ_Full
    
    ; Find insertion position (sorted by f-score, ascending)
    LEA SI, AStarQueue
    MOV DI, 0                   ; DI = current index
    
InsertPQ_FindPos:
    CMP DI, CX                  ; Compare with queue size
    JAE InsertPQ_InsertHere     ; Reached end, insert here
    
    ; Get f-score of current element
    PUSH AX
    PUSH BX
    MOV AX, DI
    MOV BX, 4                   ; Each entry is 4 bytes
    MUL BX                      ; AX = offset
    LEA SI, AStarQueue
    ADD SI, AX
    MOV DX, [SI+2]              ; DX = f-score of current element
    POP BX
    POP AX
    
    ; Compare with our f-score
    CMP BX, DX
    JB InsertPQ_InsertHere      ; Our f-score is lower, insert here
    
    INC DI
    JMP InsertPQ_FindPos
    
InsertPQ_InsertHere:
    ; Shift elements from DI to end, one position right
    MOV CX, AStarQueueSize
    CMP CX, DI
    JE InsertPQ_NoShift         ; Inserting at end, no shift needed
    
    ; Calculate number of bytes to shift
    SUB CX, DI                  ; CX = number of elements to shift
    PUSH AX
    MOV AX, CX
    MOV CX, 4
    MUL CX                      ; AX = number of bytes to shift
    MOV CX, AX
    POP AX
    
    ; Calculate source and destination pointers
    PUSH AX
    PUSH BX
    MOV AX, AStarQueueSize
    MOV BX, 4
    MUL BX                      ; AX = offset to end
    LEA SI, AStarQueue
    ADD SI, AX                  ; SI = source (end)
    MOV DI, SI
    ADD DI, 4                   ; DI = destination (end + 1 entry)
    POP BX
    POP AX
    
    ; Shift backwards (from end to insertion point)
    STD                         ; Set direction flag for backward copy
    
InsertPQ_ShiftLoop:
    CMP CX, 0
    JE InsertPQ_ShiftDone
    DEC SI
    DEC DI
    MOV DL, [SI]
    MOV [DI], DL
    DEC CX
    JMP InsertPQ_ShiftLoop
    
InsertPQ_ShiftDone:
    CLD                         ; Clear direction flag
    
InsertPQ_NoShift:
    ; Insert new element at position DI
    PUSH AX
    PUSH BX
    MOV AX, DI
    MOV BX, 4
    MUL BX                      ; AX = offset
    LEA SI, AStarQueue
    ADD SI, AX
    POP BX
    POP AX
    
    ; Store X, Y, f-score
    MOV [SI], AL                ; X coordinate
    MOV [SI+1], AH              ; Y coordinate
    MOV [SI+2], BX              ; f-score (16-bit)
    
    ; Increment queue size
    INC AStarQueueSize
    
    ; Success
    CLC
    JMP InsertPQ_Exit
    
InsertPQ_Full:
    MOV LastError, ERR_STACK_OVERFLOW
    STC
    
InsertPQ_Exit:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
InsertPriorityQueue ENDP

; ----------------------------------------------------------------------------
; ExtractMin - Extract node with minimum f-score from priority queue
; Input:  None
; Output: AL = X coordinate, AH = Y coordinate
;         CF = 0 on success, CF = 1 if queue is empty
; Destroys: BX, SI
; ----------------------------------------------------------------------------
ExtractMin PROC
    PUSH BX
    PUSH SI
    
    ; Check if queue is empty
    CMP AStarQueueSize, 0
    JE ExtractMin_Empty
    
    ; Get first element (minimum f-score)
    LEA SI, AStarQueue
    MOV AL, [SI]                ; X coordinate
    MOV AH, [SI+1]              ; Y coordinate
    
    ; Shift all elements one position left
    DEC AStarQueueSize
    MOV CX, AStarQueueSize
    CMP CX, 0
    JE ExtractMin_Success       ; Was last element, no shift needed
    
    ; Calculate number of bytes to shift
    PUSH AX
    MOV AX, CX
    MOV BX, 4
    MUL BX                      ; AX = bytes to shift
    MOV CX, AX
    POP AX
    
    ; Shift elements
    LEA SI, AStarQueue
    MOV DI, SI
    ADD SI, 4                   ; SI = source (second element)
    ; DI = destination (first element)
    
ExtractMin_ShiftLoop:
    CMP CX, 0
    JE ExtractMin_Success
    MOV BL, [SI]
    MOV [DI], BL
    INC SI
    INC DI
    DEC CX
    JMP ExtractMin_ShiftLoop
    
ExtractMin_Success:
    CLC
    JMP ExtractMin_Exit
    
ExtractMin_Empty:
    STC
    
ExtractMin_Exit:
    POP SI
    POP BX
    RET
ExtractMin ENDP

; ----------------------------------------------------------------------------
; UpdatePriority - Update f-score for existing node in priority queue
; Input:  AL = X coordinate, AH = Y coordinate
;         BX = new f-score
; Output: CF = 0 if found and updated, CF = 1 if not found
; Destroys: CX, DX, SI, DI
; Note: This removes the old entry and re-inserts with new f-score
; ----------------------------------------------------------------------------
UpdatePriority PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI
    
    ; Search for node in queue
    LEA SI, AStarQueue
    MOV CX, AStarQueueSize
    MOV DI, 0                   ; DI = current index
    
UpdatePQ_Search:
    CMP DI, CX
    JAE UpdatePQ_NotFound       ; Not found
    
    ; Calculate offset
    PUSH AX
    PUSH BX
    MOV AX, DI
    MOV BX, 4
    MUL BX
    LEA SI, AStarQueue
    ADD SI, AX
    POP BX
    POP AX
    
    ; Check if coordinates match
    CMP AL, [SI]
    JNE UpdatePQ_Next
    CMP AH, [SI+1]
    JNE UpdatePQ_Next
    
    ; Found! Remove this entry
    ; Shift elements after this one, one position left
    PUSH AX
    PUSH BX
    MOV AX, CX
    SUB AX, DI
    DEC AX                      ; AX = elements after this one
    MOV BX, 4
    MUL BX                      ; AX = bytes to shift
    MOV CX, AX
    POP BX
    POP AX
    
    CMP CX, 0
    JE UpdatePQ_Removed         ; Was last element
    
    ; Shift
    MOV DI, SI                  ; DI = destination
    ADD SI, 4                   ; SI = source
    
UpdatePQ_ShiftLoop:
    CMP CX, 0
    JE UpdatePQ_Removed
    MOV DL, [SI]
    MOV [DI], DL
    INC SI
    INC DI
    DEC CX
    JMP UpdatePQ_ShiftLoop
    
UpdatePQ_Removed:
    ; Decrement queue size
    DEC AStarQueueSize
    
    ; Re-insert with new f-score
    CALL InsertPriorityQueue
    JMP UpdatePQ_Exit
    
UpdatePQ_Next:
    INC DI
    JMP UpdatePQ_Search
    
UpdatePQ_NotFound:
    STC
    
UpdatePQ_Exit:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
UpdatePriority ENDP

; ----------------------------------------------------------------------------
; ClearPriorityQueue - Clear the A* priority queue
; Input:  None
; Output: AStarQueueSize reset to 0
; Destroys: None
; ----------------------------------------------------------------------------
ClearPriorityQueue PROC
    MOV AStarQueueSize, 0
    RET
ClearPriorityQueue ENDP

; ----------------------------------------------------------------------------
; ManhattanDistance - Calculate Manhattan distance heuristic
; Input:  AL = x1, AH = y1, DL = x2, DH = y2
; Output: AX = Manhattan distance (|x1-x2| + |y1-y2|)
; Destroys: BX, CX
; ----------------------------------------------------------------------------
ManhattanDistance PROC
    PUSH BX
    PUSH CX
    
    ; Calculate |x1 - x2|
    MOV BL, AL                  ; BL = x1
    MOV CL, DL                  ; CL = x2
    SUB BL, CL                  ; BL = x1 - x2
    JNS ManhDist_XPositive      ; Jump if positive
    NEG BL                      ; Make positive
ManhDist_XPositive:
    MOV CH, BL                  ; CH = |x1 - x2|
    
    ; Calculate |y1 - y2|
    MOV BL, AH                  ; BL = y1
    MOV CL, DH                  ; CL = y2
    SUB BL, CL                  ; BL = y1 - y2
    JNS ManhDist_YPositive      ; Jump if positive
    NEG BL                      ; Make positive
ManhDist_YPositive:
    
    ; Sum the distances
    MOV AL, CH                  ; AL = |x1 - x2|
    ADD AL, BL                  ; AL = |x1 - x2| + |y1 - y2|
    MOV AH, 0                   ; AX = distance
    
    POP CX
    POP BX
    RET
ManhattanDistance ENDP

; ----------------------------------------------------------------------------
; AStar_Solve - Solve maze using A* algorithm with Manhattan distance heuristic
; Input:  AL = start X, AH = start Y, DL = goal X, DH = goal Y
; Output: CF = 0 if solution found, CF = 1 if no solution
;         PathBuffer filled with solution path (optimal path)
;         Logger.NodesExplored updated
; Destroys: BX, CX, SI, DI
; ----------------------------------------------------------------------------
AStar_Solve PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI
    
    ; Save goal position on stack
    PUSH DX                     ; Save goal X and Y
    
    ; Initialize
    CALL ClearAllVisited
    CALL ClearPriorityQueue
    
    ; Reset nodes explored counter
    MOV Logger.NodesExplored, 0
    
    ; Initialize PathBuffer - set all parent indices and scores to -1/max
    LEA DI, PathBuffer
    MOV CX, PATH_BUFFER_SIZE
AStar_InitPath:
    MOV WORD PTR [DI + PathNode.ParentIdx], 0FFFFh
    MOV WORD PTR [DI + PathNode.GScore], 0FFFFh
    MOV WORD PTR [DI + PathNode.FScore], 0FFFFh
    ADD DI, SIZE PathNode
    LOOP AStar_InitPath
    
    ; Calculate h-score for start node (heuristic to goal)
    POP DX                      ; Get goal position
    PUSH DX                     ; Save it back
    PUSH AX
    CALL ManhattanDistance      ; AX = h-score
    MOV BX, AX                  ; BX = h-score
    POP AX
    
    ; Store start node in PathBuffer with g=0, h=heuristic, f=g+h
    PUSH AX
    CALL GetCellIndex           ; AX = start index
    MOV SI, AX                  ; SI = start index
    MOV CX, SIZE PathNode
    MUL CX                      ; AX = offset
    LEA DI, PathBuffer
    ADD DI, AX
    POP AX
    
    MOV [DI + PathNode.X], AL
    MOV [DI + PathNode.Y], AH
    MOV WORD PTR [DI + PathNode.ParentIdx], 0FFFFh  ; No parent
    MOV WORD PTR [DI + PathNode.GScore], 0          ; g = 0 for start
    MOV [DI + PathNode.FScore], BX                  ; f = 0 + h
    
    ; Insert start node into priority queue with f-score
    CALL InsertPriorityQueue
    JC AStar_Error
    
    ; Iteration counter to prevent infinite loops
    MOV SI, 0                   ; SI = iteration counter
    
AStar_Loop:
    ; Check iteration limit
    INC SI
    CMP SI, MAX_ASTAR_ITERATIONS
    JAE AStar_NoSolution
    
    ; Check if priority queue is empty
    CMP AStarQueueSize, 0
    JE AStar_NoSolution         ; Queue empty, no solution
    
    ; Extract node with minimum f-score
    CALL ExtractMin
    JC AStar_NoSolution
    
    ; Increment nodes explored
    INC Logger.NodesExplored
    
    ; Save current position
    MOV CL, AL                  ; CL = current X
    MOV CH, AH                  ; CH = current Y
    
    ; Mark as visited (closed set)
    PUSH AX
    CALL MarkVisited
    POP AX
    
    ; Get goal position from stack
    MOV BX, SP
    ADD BX, 12                  ; Adjust for pushed registers
    MOV DL, [BX]                ; Goal X
    MOV DH, [BX+1]              ; Goal Y
    
    ; Check if we reached the goal
    CMP CL, DL                  ; Compare with goal X
    JNE AStar_NotGoal
    CMP CH, DH                  ; Compare with goal Y
    JNE AStar_NotGoal
    
    ; Goal reached! Success
    POP DX                      ; Clean up stack
    CLC
    JMP AStar_Exit
    
AStar_NotGoal:
    ; Get current node's g-score
    PUSH AX
    MOV AL, CL
    MOV AH, CH
    CALL GetCellIndex           ; AX = current index
    MOV SI, AX
    MOV CX, SIZE PathNode
    MUL CX                      ; AX = offset
    LEA DI, PathBuffer
    ADD DI, AX
    MOV BX, [DI + PathNode.GScore]  ; BX = current g-score
    POP AX
    
    ; Get valid neighbors
    MOV AL, CL
    MOV AH, CH
    PUSH BX                     ; Save current g-score
    CALL GetNeighbors           ; BX = neighbor count
    MOV DX, BX                  ; DX = neighbor count
    POP BX                      ; Restore current g-score
    
    ; Process each neighbor
    CMP DX, 0
    JE AStar_Loop               ; No neighbors, continue
    
    ; Iterate through neighbors
    LEA DI, NeighborList
    
AStar_ProcessNeighbors:
    CMP DX, 0
    JE AStar_Loop
    
    ; Get neighbor coordinates
    MOV AL, [DI]                ; AL = neighbor X
    INC DI
    MOV AH, [DI]                ; AH = neighbor Y
    INC DI
    
    ; Check if already in closed set (visited)
    PUSH AX
    PUSH BX
    PUSH DX
    PUSH DI
    CALL IsVisited
    POP DI
    POP DX
    POP BX
    POP AX
    JZ AStar_NextNeighbor       ; Already visited, skip
    
    ; Calculate tentative g-score = current g-score + 1
    MOV SI, BX                  ; SI = current g-score
    INC SI                      ; SI = tentative g-score (current + 1)
    
    ; Get neighbor's current g-score
    PUSH AX
    PUSH BX
    PUSH DX
    PUSH DI
    CALL GetCellIndex           ; AX = neighbor index
    PUSH AX                     ; Save neighbor index
    MOV CX, SIZE PathNode
    MUL CX                      ; AX = offset
    LEA DI, PathBuffer
    ADD DI, AX
    MOV BX, [DI + PathNode.GScore]  ; BX = neighbor's current g-score
    POP AX                      ; AX = neighbor index
    POP DI
    POP DX
    
    ; Compare tentative g-score with current g-score
    CMP SI, BX
    JAE AStar_NotBetter         ; Tentative is not better, skip
    
    ; This path is better! Update neighbor
    ; Calculate current cell index for parent pointer
    PUSH AX
    PUSH SI
    MOV AL, CL
    MOV AH, CH
    CALL GetCellIndex           ; AX = current (parent) index
    MOV BX, AX                  ; BX = parent index
    POP SI
    POP AX                      ; AX = neighbor index
    
    ; Get neighbor coordinates back
    PUSH AX
    PUSH BX
    MOV CX, SIZE PathNode
    MUL CX
    LEA DI, PathBuffer
    ADD DI, AX
    MOV AL, [DI + PathNode.X]
    MOV AH, [DI + PathNode.Y]
    POP BX
    
    ; Calculate h-score (Manhattan distance to goal)
    PUSH AX
    PUSH BX
    PUSH SI
    MOV BX, SP
    ADD BX, 18                  ; Get goal from stack
    MOV DL, [BX]
    MOV DH, [BX+1]
    CALL ManhattanDistance      ; AX = h-score
    MOV CX, AX                  ; CX = h-score
    POP SI
    POP BX
    POP AX
    
    ; Calculate f-score = g + h
    MOV DX, SI                  ; DX = g-score
    ADD DX, CX                  ; DX = f-score
    
    ; Update PathBuffer entry
    POP AX                      ; AX = neighbor index
    PUSH AX
    PUSH BX
    PUSH DX
    MOV CX, SIZE PathNode
    MUL CX
    LEA DI, PathBuffer
    ADD DI, AX
    POP DX
    POP BX
    POP AX
    
    MOV [DI + PathNode.ParentIdx], BX  ; Set parent
    MOV [DI + PathNode.GScore], SI     ; Set g-score
    MOV [DI + PathNode.FScore], DX     ; Set f-score
    
    ; Get neighbor coordinates for queue operations
    MOV AL, [DI + PathNode.X]
    MOV AH, [DI + PathNode.Y]
    MOV BX, DX                  ; BX = f-score
    
    ; Try to update priority in queue, or insert if not present
    PUSH AX
    PUSH BX
    PUSH DX
    PUSH DI
    CALL UpdatePriority
    JNC AStar_Updated           ; Successfully updated
    
    ; Not in queue, insert it
    CALL InsertPriorityQueue
    
AStar_Updated:
    POP DI
    POP DX
    POP BX
    POP AX
    
AStar_NotBetter:
    POP BX                      ; Restore current g-score
    POP AX                      ; Restore neighbor coords
    
AStar_NextNeighbor:
    DEC DX
    JMP AStar_ProcessNeighbors
    
AStar_NoSolution:
    POP DX                      ; Clean up stack (goal position)
    MOV LastError, ERR_NO_SOLUTION
    STC
    JMP AStar_Exit
    
AStar_Error:
    POP DX                      ; Clean up goal position
    STC
    
AStar_Exit:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
AStar_Solve ENDP

; ============================================================================
; AI PATHFINDING - PATH RECONSTRUCTION AND VISUALIZATION
; ============================================================================

; ----------------------------------------------------------------------------
; ReconstructPath - Reconstruct solution path using parent pointers
; Input:  AL = goal X, AH = goal Y
; Output: CF = 0 on success, path marked in maze grid with CELL_AI_PATH flag
;         Logger.PathLength updated
; Destroys: BX, CX, DX, SI, DI
; ----------------------------------------------------------------------------
ReconstructPath PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI
    
    ; Get goal cell index
    CALL GetCellIndex           ; AX = goal index
    MOV SI, AX                  ; SI = current index
    
    ; Initialize path length
    MOV Logger.PathLength, 0
    
ReconPath_Loop:
    ; Check if we've reached the start (parent = 0FFFFh)
    MOV AX, SI
    MOV CX, SIZE PathNode
    MUL CX                      ; AX = offset
    LEA DI, PathBuffer
    ADD DI, AX
    
    ; Get parent index
    MOV BX, [DI + PathNode.ParentIdx]
    CMP BX, 0FFFFh
    JE ReconPath_Done           ; Reached start
    
    ; Get cell coordinates
    MOV AL, [DI + PathNode.X]
    MOV AH, [DI + PathNode.Y]
    
    ; Mark cell with AI path flag
    PUSH AX
    PUSH BX
    CALL GetWallState           ; AL = current flags
    OR AL, CELL_AI_PATH         ; Set AI path flag
    MOV DL, AL                  ; DL = new flags
    POP BX
    POP AX
    PUSH BX
    CALL SetWallState
    POP BX
    
    ; Increment path length
    INC Logger.PathLength
    
    ; Move to parent
    MOV SI, BX
    JMP ReconPath_Loop
    
ReconPath_Done:
    CLC
    
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
ReconstructPath ENDP

; ----------------------------------------------------------------------------
; AnimateDFSPath - Animate the DFS solution path step by step
; Input:  None (uses PathBuffer and maze grid)
; Output: Path displayed with animation
; Destroys: AX, BX, CX, DX
; ----------------------------------------------------------------------------
AnimateDFSPath PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Get goal position
    MOV AL, CurrentMaze.GoalX
    MOV AH, CurrentMaze.GoalY
    
    ; Reconstruct path first
    CALL ReconstructPath
    JC AnimPath_Exit
    
    ; Animate by rendering frame with delay
    MOV CX, Logger.PathLength
    
AnimPath_Loop:
    CMP CX, 0
    JE AnimPath_ShowStats
    
    ; Render current frame
    PUSH CX
    CALL RenderFrame
    POP CX
    
    ; Delay for animation (simple loop delay)
    PUSH CX
    MOV CX, 5000                ; Delay count
AnimPath_Delay:
    LOOP AnimPath_Delay
    POP CX
    
    DEC CX
    JMP AnimPath_Loop
    
AnimPath_ShowStats:
    ; Display final statistics
    ; TODO: Add statistics display
    
AnimPath_Exit:
    POP DX
    POP CX
    POP BX
    POP AX
    RET
AnimateDFSPath ENDP

; ----------------------------------------------------------------------------
; DisplayDFSStats - Display DFS algorithm statistics
; Input:  None (reads from Logger structure)
; Output: Statistics displayed on screen
; Destroys: AX, BX, DX, SI
; ----------------------------------------------------------------------------
DisplayDFSStats PROC
    PUSH AX
    PUSH BX
    PUSH DX
    PUSH SI
    
    ; Display "DFS Solution Found!" message
    MOV DH, 1                   ; Row 1
    MOV DL, 50                  ; Column 50
    LEA SI, DFSFoundMsg
    MOV BL, 0Ah                 ; Green color
    CALL WriteString
    
    ; Display "Path Length: X"
    MOV DH, 2
    MOV DL, 50
    LEA SI, PathLengthMsg
    MOV BL, 07h                 ; Gray color
    CALL WriteString
    
    MOV AX, Logger.PathLength
    MOV DH, 2
    MOV DL, 64                  ; After "Path Length: "
    MOV BL, 0Eh                 ; Yellow color
    CALL DisplayNumber
    
    ; Display "Nodes Explored: X"
    MOV DH, 3
    MOV DL, 50
    LEA SI, NodesExploredMsg
    MOV BL, 07h                 ; Gray color
    CALL WriteString
    
    MOV AX, Logger.NodesExplored
    MOV DH, 3
    MOV DL, 67                  ; After "Nodes Explored: "
    MOV BL, 0Eh                 ; Yellow color
    CALL DisplayNumber
    
    POP SI
    POP DX
    POP BX
    POP AX
    RET
DisplayDFSStats ENDP

; ----------------------------------------------------------------------------
; DFS Statistics Messages
; ----------------------------------------------------------------------------
DFSFoundMsg         DB "DFS Solution Found!", 0
PathLengthMsg       DB "Path Length: ", 0
NodesExploredMsg    DB "Nodes Explored: ", 0

; ============================================================================
; AI PATHFINDING - BFS VISUALIZATION AND COMPARISON
; ============================================================================

; ----------------------------------------------------------------------------
; AnimateBFSPath - Animate the BFS solution path step by step
; Input:  None (uses PathBuffer and maze grid)
; Output: Path displayed with animation
; Destroys: AX, BX, CX, DX
; ----------------------------------------------------------------------------
AnimateBFSPath PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Get goal position
    MOV AL, CurrentMaze.GoalX
    MOV AH, CurrentMaze.GoalY
    
    ; Reconstruct path first (reuse from DFS)
    CALL ReconstructPath
    JC AnimBFSPath_Exit
    
    ; Animate by rendering frame with delay
    MOV CX, Logger.PathLength
    
AnimBFSPath_Loop:
    CMP CX, 0
    JE AnimBFSPath_ShowStats
    
    ; Render current frame
    PUSH CX
    CALL RenderFrame
    POP CX
    
    ; Delay for animation (simple loop delay)
    PUSH CX
    MOV CX, 5000                ; Delay count
AnimBFSPath_Delay:
    LOOP AnimBFSPath_Delay
    POP CX
    
    DEC CX
    JMP AnimBFSPath_Loop
    
AnimBFSPath_ShowStats:
    ; Display final statistics
    CALL DisplayBFSStats
    
AnimBFSPath_Exit:
    POP DX
    POP CX
    POP BX
    POP AX
    RET
AnimateBFSPath ENDP

; ----------------------------------------------------------------------------
; DisplayBFSStats - Display BFS algorithm statistics
; Input:  None (reads from Logger structure)
; Output: Statistics displayed on screen
; Destroys: AX, BX, DX, SI
; ----------------------------------------------------------------------------
DisplayBFSStats PROC
    PUSH AX
    PUSH BX
    PUSH DX
    PUSH SI
    
    ; Display "BFS Solution Found!" message
    MOV DH, 1                   ; Row 1
    MOV DL, 50                  ; Column 50
    LEA SI, BFSFoundMsg
    MOV BL, 0Ah                 ; Green color
    CALL WriteString
    
    ; Display "Path Length: X (Shortest)"
    MOV DH, 2
    MOV DL, 50
    LEA SI, PathLengthMsg
    MOV BL, 07h                 ; Gray color
    CALL WriteString
    
    MOV AX, Logger.PathLength
    MOV DH, 2
    MOV DL, 64                  ; After "Path Length: "
    MOV BL, 0Eh                 ; Yellow color
    CALL DisplayNumber
    
    ; Display " (Shortest)" label
    MOV DH, 2
    MOV DL, 67                  ; After number
    LEA SI, ShortestLabel
    MOV BL, 0Ah                 ; Green color
    CALL WriteString
    
    ; Display "Nodes Explored: X"
    MOV DH, 3
    MOV DL, 50
    LEA SI, NodesExploredMsg
    MOV BL, 07h                 ; Gray color
    CALL WriteString
    
    MOV AX, Logger.NodesExplored
    MOV DH, 3
    MOV DL, 67                  ; After "Nodes Explored: "
    MOV BL, 0Eh                 ; Yellow color
    CALL DisplayNumber
    
    POP SI
    POP DX
    POP BX
    POP AX
    RET
DisplayBFSStats ENDP

; ----------------------------------------------------------------------------
; BFS Statistics Messages
; ----------------------------------------------------------------------------
BFSFoundMsg         DB "BFS Solution Found!", 0
ShortestLabel       DB " (Shortest)", 0

; ============================================================================
; AI PATHFINDING - A* VISUALIZATION AND PERFORMANCE METRICS
; ============================================================================

; ----------------------------------------------------------------------------
; AnimateAStarPath - Animate the A* solution path step by step
; Input:  None (uses PathBuffer and maze grid)
; Output: Path displayed with animation
; Destroys: AX, BX, CX, DX
; ----------------------------------------------------------------------------
AnimateAStarPath PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Get goal position
    MOV AL, CurrentMaze.GoalX
    MOV AH, CurrentMaze.GoalY
    
    ; Reconstruct path first (reuse from DFS)
    CALL ReconstructPath
    JC AnimAStarPath_Exit
    
    ; Animate by rendering frame with delay
    MOV CX, Logger.PathLength
    
AnimAStarPath_Loop:
    CMP CX, 0
    JE AnimAStarPath_ShowStats
    
    ; Render current frame
    PUSH CX
    CALL RenderFrame
    POP CX
    
    ; Delay for animation (simple loop delay)
    PUSH CX
    MOV CX, 5000                ; Delay count
AnimAStarPath_Delay:
    LOOP AnimAStarPath_Delay
    POP CX
    
    DEC CX
    JMP AnimAStarPath_Loop
    
AnimAStarPath_ShowStats:
    ; Display final statistics
    CALL DisplayAStarStats
    
AnimAStarPath_Exit:
    POP DX
    POP CX
    POP BX
    POP AX
    RET
AnimateAStarPath ENDP

; ----------------------------------------------------------------------------
; DisplayAStarStats - Display A* algorithm statistics
; Input:  None (reads from Logger structure)
; Output: Statistics displayed on screen
; Destroys: AX, BX, DX, SI
; ----------------------------------------------------------------------------
DisplayAStarStats PROC
    PUSH AX
    PUSH BX
    PUSH DX
    PUSH SI
    
    ; Display "A* Solution Found!" message
    MOV DH, 1                   ; Row 1
    MOV DL, 50                  ; Column 50
    LEA SI, AStarFoundMsg
    MOV BL, 0Ah                 ; Green color
    CALL WriteString
    
    ; Display "Path Length: X (Optimal)"
    MOV DH, 2
    MOV DL, 50
    LEA SI, PathLengthMsg
    MOV BL, 07h                 ; Gray color
    CALL WriteString
    
    MOV AX, Logger.PathLength
    MOV DH, 2
    MOV DL, 64                  ; After "Path Length: "
    MOV BL, 0Eh                 ; Yellow color
    CALL DisplayNumber
    
    ; Display " (Optimal)" label
    MOV DH, 2
    MOV DL, 67                  ; After number
    LEA SI, OptimalLabel
    MOV BL, 0Ah                 ; Green color
    CALL WriteString
    
    ; Display "Nodes Explored: X"
    MOV DH, 3
    MOV DL, 50
    LEA SI, NodesExploredMsg
    MOV BL, 07h                 ; Gray color
    CALL WriteString
    
    MOV AX, Logger.NodesExplored
    MOV DH, 3
    MOV DL, 67                  ; After "Nodes Explored: "
    MOV BL, 0Eh                 ; Yellow color
    CALL DisplayNumber
    
    ; Display efficiency note
    MOV DH, 4
    MOV DL, 50
    LEA SI, EfficiencyMsg
    MOV BL, 0Bh                 ; Cyan color
    CALL WriteString
    
    POP SI
    POP DX
    POP BX
    POP AX
    RET
DisplayAStarStats ENDP

; ----------------------------------------------------------------------------
; DisplayAStarDebugInfo - Display A* debug information (f, g, h scores)
; Input:  AL = X coordinate, AH = Y coordinate
; Output: Debug info displayed on screen
; Destroys: BX, CX, DX, SI
; Note: This is called during A* execution to show current node scores
; ----------------------------------------------------------------------------
DisplayAStarDebugInfo PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    
    ; Get cell index
    PUSH AX
    CALL GetCellIndex           ; AX = cell index
    MOV SI, AX
    MOV CX, SIZE PathNode
    MUL CX                      ; AX = offset
    LEA SI, PathBuffer
    ADD SI, AX
    POP AX
    
    ; Display "Current Node:" label
    MOV DH, 5                   ; Row 5
    MOV DL, 50                  ; Column 50
    PUSH SI
    LEA SI, CurrentNodeMsg
    MOV BL, 0Fh                 ; White color
    CALL WriteString
    POP SI
    
    ; Display coordinates (X, Y)
    MOV DH, 5
    MOV DL, 65
    MOV AL, [SI + PathNode.X]
    MOV AH, 0
    MOV BL, 0Eh                 ; Yellow
    CALL DisplayNumber
    
    MOV DH, 5
    MOV DL, 67
    PUSH SI
    LEA SI, CommaStr
    MOV BL, 07h
    CALL WriteString
    POP SI
    
    MOV DH, 5
    MOV DL, 68
    MOV AL, [SI + PathNode.Y]
    MOV AH, 0
    MOV BL, 0Eh
    CALL DisplayNumber
    
    ; Display g-score
    MOV DH, 6
    MOV DL, 50
    PUSH SI
    LEA SI, GScoreMsg
    MOV BL, 07h
    CALL WriteString
    POP SI
    
    MOV AX, [SI + PathNode.GScore]
    MOV DH, 6
    MOV DL, 60
    MOV BL, 0Bh                 ; Cyan
    CALL DisplayNumber
    
    ; Display f-score
    MOV DH, 7
    MOV DL, 50
    PUSH SI
    LEA SI, FScoreMsg
    MOV BL, 07h
    CALL WriteString
    POP SI
    
    MOV AX, [SI + PathNode.FScore]
    MOV DH, 7
    MOV DL, 60
    MOV BL, 0Eh                 ; Yellow
    CALL DisplayNumber
    
    ; Calculate and display h-score (f - g)
    MOV AX, [SI + PathNode.FScore]
    SUB AX, [SI + PathNode.GScore]
    
    MOV DH, 8
    MOV DL, 50
    PUSH SI
    LEA SI, HScoreMsg
    MOV BL, 07h
    CALL WriteString
    POP SI
    
    MOV DH, 8
    MOV DL, 60
    MOV BL, 0Ah                 ; Green
    CALL DisplayNumber
    
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
DisplayAStarDebugInfo ENDP

; ----------------------------------------------------------------------------
; CompareAllAlgorithms - Display comparison of DFS, BFS, and A*
; Input:  None (requires all three algorithms to have been run)
; Output: Comparison statistics displayed on screen
; Destroys: AX, BX, DX, SI
; Note: In full implementation, would need separate storage for each algorithm's results
; ----------------------------------------------------------------------------
CompareAllAlgorithms PROC
    PUSH AX
    PUSH BX
    PUSH DX
    PUSH SI
    
    ; Display comparison header
    MOV DH, 5                   ; Row 5
    MOV DL, 20                  ; Column 20
    LEA SI, CompareAllHeader
    MOV BL, 0Fh                 ; Bright white
    CALL WriteString
    
    ; Display column headers
    MOV DH, 7
    MOV DL, 25
    LEA SI, AlgorithmLabel
    MOV BL, 0Bh                 ; Cyan
    CALL WriteString
    
    MOV DH, 7
    MOV DL, 40
    LEA SI, PathLenLabel
    MOV BL, 0Bh
    CALL WriteString
    
    MOV DH, 7
    MOV DL, 55
    LEA SI, NodesLabel
    MOV BL, 0Bh
    CALL WriteString
    
    MOV DH, 7
    MOV DL, 68
    LEA SI, GuaranteeLabel
    MOV BL, 0Bh
    CALL WriteString
    
    ; Display DFS row
    MOV DH, 9
    MOV DL, 25
    LEA SI, DFSLabel
    MOV BL, 07h                 ; Gray
    CALL WriteString
    
    MOV DH, 9
    MOV DL, 68
    LEA SI, NoGuaranteeStr
    MOV BL, 0Ch                 ; Red
    CALL WriteString
    
    ; Display BFS row
    MOV DH, 10
    MOV DL, 25
    LEA SI, BFSLabel
    MOV BL, 07h                 ; Gray
    CALL WriteString
    
    MOV DH, 10
    MOV DL, 68
    LEA SI, ShortestStr
    MOV BL, 0Ah                 ; Green
    CALL WriteString
    
    ; Display A* row
    MOV DH, 11
    MOV DL, 25
    LEA SI, AStarLabel
    MOV BL, 07h                 ; Gray
    CALL WriteString
    
    ; Display current algorithm's stats (A*)
    MOV DH, 11
    MOV DL, 40
    MOV AX, Logger.PathLength
    MOV BL, 0Eh                 ; Yellow
    CALL DisplayNumber
    
    MOV DH, 11
    MOV DL, 55
    MOV AX, Logger.NodesExplored
    MOV BL, 0Eh                 ; Yellow
    CALL DisplayNumber
    
    MOV DH, 11
    MOV DL, 68
    LEA SI, OptimalStr
    MOV BL, 0Ah                 ; Green
    CALL WriteString
    
    ; Display conclusion
    MOV DH, 13
    MOV DL, 20
    LEA SI, AStarConclusionMsg
    MOV BL, 0Ah                 ; Green
    CALL WriteString
    
    POP SI
    POP DX
    POP BX
    POP AX
    RET
CompareAllAlgorithms ENDP

; ----------------------------------------------------------------------------
; VerifyAStarOptimality - Verify that A* explored fewer nodes than BFS
; Input:  AX = BFS nodes explored, BX = A* nodes explored
; Output: Verification message displayed
; Destroys: CX, DX, SI
; ----------------------------------------------------------------------------
VerifyAStarOptimality PROC
    PUSH AX
    PUSH BX
    PUSH DX
    PUSH SI
    
    ; Compare nodes explored
    CMP BX, AX
    JAE VerifyAStar_NotBetter   ; A* explored same or more
    
    ; A* explored fewer nodes - display success message
    MOV DH, 15
    MOV DL, 20
    LEA SI, AStarBetterMsg
    MOV BL, 0Ah                 ; Green
    CALL WriteString
    
    ; Calculate and display difference
    SUB AX, BX                  ; AX = difference
    MOV DH, 15
    MOV DL, 55
    MOV BL, 0Eh                 ; Yellow
    CALL DisplayNumber
    
    MOV DH, 15
    MOV DL, 60
    LEA SI, FewerNodesStr
    MOV BL, 07h
    CALL WriteString
    
    JMP VerifyAStar_Exit
    
VerifyAStar_NotBetter:
    ; A* explored same or more nodes (unusual, but possible in some cases)
    MOV DH, 15
    MOV DL, 20
    LEA SI, AStarSameMsg
    MOV BL, 0Eh                 ; Yellow
    CALL WriteString
    
VerifyAStar_Exit:
    POP SI
    POP DX
    POP BX
    POP AX
    RET
VerifyAStarOptimality ENDP

; ----------------------------------------------------------------------------
; A* Statistics and Debug Messages
; ----------------------------------------------------------------------------
AStarFoundMsg       DB "A* Solution Found!", 0
OptimalLabel        DB " (Optimal)", 0
EfficiencyMsg       DB "Fewest nodes explored!", 0
CurrentNodeMsg      DB "Current Node: (", 0
GScoreMsg           DB "g-score: ", 0
FScoreMsg           DB "f-score: ", 0
HScoreMsg           DB "h-score: ", 0
CommaStr            DB ",", 0
CompareAllHeader    DB "Algorithm Performance Comparison", 0
GuaranteeLabel      DB "Guarantee", 0
NoGuaranteeStr      DB "None", 0
ShortestStr         DB "Shortest", 0
OptimalStr          DB "Optimal", 0
AStarLabel          DB "A*", 0
AStarConclusionMsg  DB "A* finds optimal path with fewest nodes explored!", 0
AStarBetterMsg      DB "A* explored ", 0
FewerNodesStr       DB " fewer nodes than BFS!", 0
AStarSameMsg        DB "A* explored same nodes as BFS (both optimal)", 0

; ----------------------------------------------------------------------------
; CompareAlgorithms - Display side-by-side comparison of DFS vs BFS
; Input:  None (requires both algorithms to have been run)
; Output: Comparison statistics displayed on screen
; Destroys: AX, BX, DX, SI
; Note: This function assumes DFS and BFS results are stored separately
;       In a full implementation, you would need separate storage for each
; ----------------------------------------------------------------------------
CompareAlgorithms PROC
    PUSH AX
    PUSH BX
    PUSH DX
    PUSH SI
    
    ; Display comparison header
    MOV DH, 5                   ; Row 5
    MOV DL, 25                  ; Column 25
    LEA SI, CompareHeader
    MOV BL, 0Fh                 ; Bright white
    CALL WriteString
    
    ; Display column headers
    MOV DH, 7
    MOV DL, 30
    LEA SI, AlgorithmLabel
    MOV BL, 0Bh                 ; Cyan
    CALL WriteString
    
    MOV DH, 7
    MOV DL, 45
    LEA SI, PathLenLabel
    MOV BL, 0Bh
    CALL WriteString
    
    MOV DH, 7
    MOV DL, 60
    LEA SI, NodesLabel
    MOV BL, 0Bh
    CALL WriteString
    
    ; Display DFS row (would need separate storage in real implementation)
    MOV DH, 9
    MOV DL, 30
    LEA SI, DFSLabel
    MOV BL, 07h                 ; Gray
    CALL WriteString
    
    ; Display BFS row
    MOV DH, 10
    MOV DL, 30
    LEA SI, BFSLabel
    MOV BL, 07h                 ; Gray
    CALL WriteString
    
    ; Display current algorithm's stats
    MOV DH, 10
    MOV DL, 45
    MOV AX, Logger.PathLength
    MOV BL, 0Eh                 ; Yellow
    CALL DisplayNumber
    
    MOV DH, 10
    MOV DL, 60
    MOV AX, Logger.NodesExplored
    MOV BL, 0Eh                 ; Yellow
    CALL DisplayNumber
    
    ; Display conclusion
    MOV DH, 12
    MOV DL, 25
    LEA SI, ConclusionMsg
    MOV BL, 0Ah                 ; Green
    CALL WriteString
    
    POP SI
    POP DX
    POP BX
    POP AX
    RET
CompareAlgorithms ENDP

; ----------------------------------------------------------------------------
; Algorithm Comparison Messages
; ----------------------------------------------------------------------------
CompareHeader       DB "Algorithm Performance Comparison", 0
AlgorithmLabel      DB "Algorithm", 0
PathLenLabel        DB "Path Length", 0
NodesLabel          DB "Nodes", 0
DFSLabel            DB "DFS", 0
BFSLabel            DB "BFS", 0
ConclusionMsg       DB "BFS guarantees shortest path!", 0

; ----------------------------------------------------------------------------
; DisplayAlgorithmDifference - Show the difference in nodes explored
; Input:  AX = DFS nodes explored, BX = BFS nodes explored
; Output: Difference displayed on screen
; Destroys: CX, DX, SI
; ----------------------------------------------------------------------------
DisplayAlgorithmDifference PROC
    PUSH AX
    PUSH BX
    PUSH DX
    PUSH SI
    
    ; Calculate difference
    CMP AX, BX
    JA DiffCalc_DFSMore
    
    ; BFS explored more (or equal)
    SUB BX, AX                  ; BX = difference
    MOV CX, BX                  ; CX = difference
    
    ; Display message
    MOV DH, 14
    MOV DL, 25
    LEA SI, BFSMoreMsg
    MOV BL, 07h
    CALL WriteString
    
    MOV DH, 14
    MOV DL, 50
    MOV AX, CX
    MOV BL, 0Eh
    CALL DisplayNumber
    
    JMP DiffCalc_Done
    
DiffCalc_DFSMore:
    ; DFS explored more
    SUB AX, BX                  ; AX = difference
    MOV CX, AX                  ; CX = difference
    
    ; Display message
    MOV DH, 14
    MOV DL, 25
    LEA SI, DFSMoreMsg
    MOV BL, 07h
    CALL WriteString
    
    MOV DH, 14
    MOV DL, 50
    MOV AX, CX
    MOV BL, 0Eh
    CALL DisplayNumber
    
DiffCalc_Done:
    POP SI
    POP DX
    POP BX
    POP AX
    RET
DisplayAlgorithmDifference ENDP

; ----------------------------------------------------------------------------
; Difference Messages
; ----------------------------------------------------------------------------
DFSMoreMsg          DB "DFS explored more nodes: ", 0
BFSMoreMsg          DB "BFS explored more nodes: ", 0

; ============================================================================
; GAME STATE MACHINE AND MODE MANAGEMENT
; ============================================================================

; ----------------------------------------------------------------------------
; ChangeGameState - Handle state transitions with validation
; Input:  AL = new state code (STATE_MENU, STATE_PLAYING, etc.)
; Output: GameState updated, state initialized, CF = 0 on success
; Destroys: BX
; ----------------------------------------------------------------------------
ChangeGameState PROC
    PUSH AX
    PUSH BX
    
    ; Validate state transition
    MOV BL, AL                  ; BL = new state
    MOV BH, GameState           ; BH = current state
    
    ; Check if new state is valid (0-6)
    CMP BL, STATE_EXIT
    JA ChangeState_Invalid
    
    ; Validate specific transitions
    ; From MENU: can go to PLAYING or EXIT
    CMP BH, STATE_MENU
    JNE ChangeState_CheckPlaying
    CMP BL, STATE_PLAYING
    JE ChangeState_Valid
    CMP BL, STATE_EXIT
    JE ChangeState_Valid
    JMP ChangeState_Invalid
    
ChangeState_CheckPlaying:
    ; From PLAYING: can go to AI_ASSIST, AI_SOLVE, PAUSED, COMPLETED, EXIT, or MENU
    CMP BH, STATE_PLAYING
    JNE ChangeState_CheckAIAssist
    CMP BL, STATE_AI_ASSIST
    JE ChangeState_Valid
    CMP BL, STATE_AI_SOLVE
    JE ChangeState_Valid
    CMP BL, STATE_PAUSED
    JE ChangeState_Valid
    CMP BL, STATE_COMPLETED
    JE ChangeState_Valid
    CMP BL, STATE_EXIT
    JE ChangeState_Valid
    CMP BL, STATE_MENU
    JE ChangeState_Valid
    JMP ChangeState_Invalid
    
ChangeState_CheckAIAssist:
    ; From AI_ASSIST: can go to PLAYING, AI_SOLVE, PAUSED, COMPLETED, EXIT
    CMP BH, STATE_AI_ASSIST
    JNE ChangeState_CheckAISolve
    CMP BL, STATE_PLAYING
    JE ChangeState_Valid
    CMP BL, STATE_AI_SOLVE
    JE ChangeState_Valid
    CMP BL, STATE_PAUSED
    JE ChangeState_Valid
    CMP BL, STATE_COMPLETED
    JE ChangeState_Valid
    CMP BL, STATE_EXIT
    JE ChangeState_Valid
    JMP ChangeState_Invalid
    
ChangeState_CheckAISolve:
    ; From AI_SOLVE: can go to PLAYING, AI_ASSIST, PAUSED, COMPLETED, EXIT
    CMP BH, STATE_AI_SOLVE
    JNE ChangeState_CheckPaused
    CMP BL, STATE_PLAYING
    JE ChangeState_Valid
    CMP BL, STATE_AI_ASSIST
    JE ChangeState_Valid
    CMP BL, STATE_PAUSED
    JE ChangeState_Valid
    CMP BL, STATE_COMPLETED
    JE ChangeState_Valid
    CMP BL, STATE_EXIT
    JE ChangeState_Valid
    JMP ChangeState_Invalid
    
ChangeState_CheckPaused:
    ; From PAUSED: can go back to previous state or EXIT
    CMP BH, STATE_PAUSED
    JNE ChangeState_CheckCompleted
    ; Allow any state from paused
    JMP ChangeState_Valid
    
ChangeState_CheckCompleted:
    ; From COMPLETED: can go to MENU or EXIT
    CMP BH, STATE_COMPLETED
    JNE ChangeState_CheckExit
    CMP BL, STATE_MENU
    JE ChangeState_Valid
    CMP BL, STATE_PLAYING
    JE ChangeState_Valid
    CMP BL, STATE_EXIT
    JE ChangeState_Valid
    JMP ChangeState_Invalid
    
ChangeState_CheckExit:
    ; From EXIT: no transitions allowed
    CMP BH, STATE_EXIT
    JNE ChangeState_Valid
    JMP ChangeState_Invalid
    
ChangeState_Valid:
    ; Update game state
    MOV GameState, BL
    
    ; Initialize the new state
    MOV AL, BL
    CALL InitializeState
    
    ; Success
    CLC
    JMP ChangeState_Exit
    
ChangeState_Invalid:
    ; Invalid transition
    STC
    
ChangeState_Exit:
    POP BX
    POP AX
    RET
ChangeGameState ENDP

; ----------------------------------------------------------------------------
; InitializeState - Perform state-specific initialization
; Input:  AL = state code to initialize
; Output: State initialized
; Destroys: BX, CX, DX
; ----------------------------------------------------------------------------
InitializeState PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Jump to appropriate initialization based on state
    CMP AL, STATE_MENU
    JE InitState_Menu
    CMP AL, STATE_PLAYING
    JE InitState_Playing
    CMP AL, STATE_AI_ASSIST
    JE InitState_AIAssist
    CMP AL, STATE_AI_SOLVE
    JE InitState_AISolve
    CMP AL, STATE_PAUSED
    JE InitState_Paused
    CMP AL, STATE_COMPLETED
    JE InitState_Completed
    CMP AL, STATE_EXIT
    JE InitState_Exit
    JMP InitState_Done
    
InitState_Menu:
    ; Initialize menu state
    CALL ClearScreen
    ; Menu will be displayed by DisplayMenu procedure
    JMP InitState_Done
    
InitState_Playing:
    ; Initialize playing state
    ; Reset player mode to manual
    MOV Player.Mode, 0
    ; Clear any AI visualization
    CALL ClearAllVisited
    ; Render initial frame
    CALL RenderFrame
    JMP InitState_Done
    
InitState_AIAssist:
    ; Initialize AI assist state
    MOV Player.Mode, 1
    ; Keep current game state, just change mode indicator
    CALL RenderFrame
    JMP InitState_Done
    
InitState_AISolve:
    ; Initialize AI auto-solve state
    MOV Player.Mode, 2
    ; AI will take over movement
    CALL RenderFrame
    JMP InitState_Done
    
InitState_Paused:
    ; Initialize paused state
    ; Display pause message
    MOV DH, 12
    MOV DL, 35
    LEA SI, PausedMsg
    MOV BL, 0Eh                 ; Yellow
    CALL WriteString
    JMP InitState_Done
    
InitState_Completed:
    ; Initialize completed state
    ; Display completion message (handled elsewhere)
    JMP InitState_Done
    
InitState_Exit:
    ; Initialize exit state
    CALL ShutdownRenderer
    JMP InitState_Done
    
InitState_Done:
    POP DX
    POP CX
    POP BX
    POP AX
    RET
InitializeState ENDP

; ----------------------------------------------------------------------------
; State Messages
; ----------------------------------------------------------------------------
PausedMsg           DB "PAUSED - Press P to resume", 0

; ============================================================================
; CONFIGURATION MENU SYSTEM
; ============================================================================

; ----------------------------------------------------------------------------
; Menu Selection Variables
; ----------------------------------------------------------------------------
MenuSelection       DB 0        ; Current menu selection (0-based)
MenuMaxOptions      DB 0        ; Maximum number of options in current menu

; ----------------------------------------------------------------------------
; DisplayMenu - Show main configuration menu
; Input:  None
; Output: Menu displayed on screen
; Destroys: AX, BX, DX, SI
; ----------------------------------------------------------------------------
DisplayMenu PROC
    PUSH AX
    PUSH BX
    PUSH DX
    PUSH SI
    
    ; Clear screen
    CALL ClearScreen
    
    ; Display title
    MOV DH, 2
    MOV DL, 25
    LEA SI, MenuTitle
    MOV BL, 0Fh                 ; Bright white
    CALL WriteString
    
    ; Display subtitle
    MOV DH, 3
    MOV DL, 20
    LEA SI, MenuSubtitle
    MOV BL, 07h                 ; Gray
    CALL WriteString
    
    ; Display maze size options
    MOV DH, 6
    MOV DL, 15
    LEA SI, MazeSizePrompt
    MOV BL, 0Eh                 ; Yellow
    CALL WriteString
    
    MOV DH, 8
    MOV DL, 20
    LEA SI, Size10x10
    MOV BL, 07h
    CALL WriteString
    
    MOV DH, 9
    MOV DL, 20
    LEA SI, Size15x15
    MOV BL, 07h
    CALL WriteString
    
    MOV DH, 10
    MOV DL, 20
    LEA SI, Size20x20
    MOV BL, 07h
    CALL WriteString
    
    ; Display algorithm selection
    MOV DH, 12
    MOV DL, 15
    LEA SI, AlgoPrompt
    MOV BL, 0Eh                 ; Yellow
    CALL WriteString
    
    MOV DH, 14
    MOV DL, 20
    LEA SI, AlgoDFS
    MOV BL, 07h
    CALL WriteString
    
    MOV DH, 15
    MOV DL, 20
    LEA SI, AlgoBFS
    MOV BL, 07h
    CALL WriteString
    
    MOV DH, 16
    MOV DL, 20
    LEA SI, AlgoAStar
    MOV BL, 07h
    CALL WriteString
    
    ; Display mode selection
    MOV DH, 18
    MOV DL, 15
    LEA SI, DisplayModePrompt
    MOV BL, 0Eh                 ; Yellow
    CALL WriteString
    
    MOV DH, 20
    MOV DL, 20
    LEA SI, ModeText
    MOV BL, 07h
    CALL WriteString
    
    ; Display instructions
    MOV DH, 23
    MOV DL, 15
    LEA SI, MenuInstructions
    MOV BL, 0Ah                 ; Green
    CALL WriteString
    
    POP SI
    POP DX
    POP BX
    POP AX
    RET
DisplayMenu ENDP

; ----------------------------------------------------------------------------
; Menu Strings
; ----------------------------------------------------------------------------
MenuTitle           DB "MAZE SOLVER GAME", 0
MenuSubtitle        DB "AI Pathfinding Demonstration", 0
MazeSizePrompt      DB "Select Maze Size:", 0
Size10x10           DB "1. Small (10x10)", 0
Size15x15           DB "2. Medium (15x15)", 0
Size20x20           DB "3. Large (20x20)", 0
AlgoPrompt          DB "Select AI Algorithm:", 0
AlgoDFS             DB "1. DFS (Depth-First Search)", 0
AlgoBFS             DB "2. BFS (Breadth-First Search)", 0
AlgoAStar           DB "3. A* (A-Star with heuristic)", 0
DisplayModePrompt   DB "Display Mode:", 0
ModeText            DB "1. Text Mode (ASCII)", 0
MenuInstructions    DB "Press 1-3 to select, then ENTER to start", 0

; ----------------------------------------------------------------------------
; GetMenuSelection - Get user input for menu selection
; Input:  None
; Output: User selections stored in ConfigWidth, ConfigHeight, SelectedAlgo
;         CF = 0 on success, CF = 1 if user wants to exit
; Destroys: AX, BX
; ----------------------------------------------------------------------------
GetMenuSelection PROC
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Get maze size selection
    MOV DH, 8
    MOV DL, 50
    LEA SI, SelectionPrompt
    MOV BL, 0Fh
    CALL WriteString
    
GetMenu_SizeLoop:
    ; Wait for key press
    MOV AH, 00h
    INT 16h                     ; AL = ASCII code, AH = scan code
    
    ; Check for ESC
    CMP AL, 1Bh
    JE GetMenu_Exit
    
    ; Check for valid size selection (1-3)
    CMP AL, '1'
    JB GetMenu_SizeLoop
    CMP AL, '3'
    JA GetMenu_SizeLoop
    
    ; Store size selection
    SUB AL, '1'                 ; Convert to 0-2
    MOV BL, AL
    
    ; Set maze dimensions based on selection
    CMP BL, 0
    JE GetMenu_Size10
    CMP BL, 1
    JE GetMenu_Size15
    CMP BL, 2
    JE GetMenu_Size20
    
GetMenu_Size10:
    MOV ConfigWidth, 10
    MOV ConfigHeight, 10
    JMP GetMenu_GetAlgo
    
GetMenu_Size15:
    MOV ConfigWidth, 15
    MOV ConfigHeight, 15
    JMP GetMenu_GetAlgo
    
GetMenu_Size20:
    MOV ConfigWidth, 20
    MOV ConfigHeight, 20
    
GetMenu_GetAlgo:
    ; Get algorithm selection
    MOV DH, 14
    MOV DL, 50
    LEA SI, SelectionPrompt
    MOV BL, 0Fh
    CALL WriteString
    
GetMenu_AlgoLoop:
    ; Wait for key press
    MOV AH, 00h
    INT 16h
    
    ; Check for ESC
    CMP AL, 1Bh
    JE GetMenu_Exit
    
    ; Check for valid algorithm selection (1-3)
    CMP AL, '1'
    JB GetMenu_AlgoLoop
    CMP AL, '3'
    JA GetMenu_AlgoLoop
    
    ; Store algorithm selection
    SUB AL, '1'                 ; Convert to 0-2
    MOV SelectedAlgo, AL
    
    ; Get display mode (for now, just text mode)
    MOV DisplayMode, DISPLAY_TEXT
    
    ; Success
    CLC
    JMP GetMenu_Done
    
GetMenu_Exit:
    ; User wants to exit
    STC
    
GetMenu_Done:
    POP DX
    POP CX
    POP BX
    RET
GetMenuSelection ENDP

; ----------------------------------------------------------------------------
; Menu Selection Strings
; ----------------------------------------------------------------------------
SelectionPrompt     DB "-> ", 0

; ============================================================================
; MODE SWITCHING DURING GAMEPLAY
; ============================================================================

; ----------------------------------------------------------------------------
; Saved Game State (for mode switching)
; ----------------------------------------------------------------------------
SavedPlayerPosX     DB 0
SavedPlayerPosY     DB 0
SavedPlayerSteps    DW 0
SavedGameState      DB 0

; ----------------------------------------------------------------------------
; ToggleAIMode - Cycle through player modes (manual → AI assist → auto-solve)
; Input:  None
; Output: Player.Mode updated, game state changed if needed
; Destroys: AL, BL
; ----------------------------------------------------------------------------
ToggleAIMode PROC
    PUSH AX
    PUSH BX
    
    ; Save current game state
    CALL PreserveGameState
    
    ; Get current mode
    MOV AL, Player.Mode
    
    ; Cycle through modes: 0 (manual) → 1 (AI assist) → 2 (auto-solve) → 0
    INC AL
    CMP AL, 3
    JB ToggleMode_SetMode
    MOV AL, 0                   ; Wrap around to manual
    
ToggleMode_SetMode:
    ; Update player mode
    MOV Player.Mode, AL
    
    ; Update game state based on mode
    CMP AL, 0
    JE ToggleMode_Manual
    CMP AL, 1
    JE ToggleMode_Assist
    CMP AL, 2
    JE ToggleMode_AutoSolve
    
ToggleMode_Manual:
    ; Switch to manual playing state
    MOV AL, STATE_PLAYING
    CALL ChangeGameState
    JMP ToggleMode_Done
    
ToggleMode_Assist:
    ; Switch to AI assist state
    MOV AL, STATE_AI_ASSIST
    CALL ChangeGameState
    JMP ToggleMode_Done
    
ToggleMode_AutoSolve:
    ; Switch to AI auto-solve state
    MOV AL, STATE_AI_SOLVE
    CALL ChangeGameState
    
ToggleMode_Done:
    ; Display mode indicator
    CALL DisplayModeIndicator
    
    POP BX
    POP AX
    RET
ToggleAIMode ENDP

; ----------------------------------------------------------------------------
; PreserveGameState - Save current maze and player position for mode switching
; Input:  None
; Output: Game state saved to temporary variables
; Destroys: AL
; ----------------------------------------------------------------------------
PreserveGameState PROC
    PUSH AX
    
    ; Save player position
    MOV AL, Player.PosX
    MOV SavedPlayerPosX, AL
    MOV AL, Player.PosY
    MOV SavedPlayerPosY, AL
    
    ; Save player steps
    MOV AX, Player.Steps
    MOV SavedPlayerSteps, AX
    
    ; Save game state
    MOV AL, GameState
    MOV SavedGameState, AL
    
    POP AX
    RET
PreserveGameState ENDP

; ----------------------------------------------------------------------------
; RestoreGameState - Restore saved game state after mode switching
; Input:  None
; Output: Game state restored from temporary variables
; Destroys: AL
; ----------------------------------------------------------------------------
RestoreGameState PROC
    PUSH AX
    
    ; Restore player position
    MOV AL, SavedPlayerPosX
    MOV Player.PosX, AL
    MOV AL, SavedPlayerPosY
    MOV Player.PosY, AL
    
    ; Restore player steps
    MOV AX, SavedPlayerSteps
    MOV Player.Steps, AX
    
    ; Restore game state
    MOV AL, SavedGameState
    MOV GameState, AL
    
    POP AX
    RET
RestoreGameState ENDP

; ----------------------------------------------------------------------------
; DisplayModeIndicator - Show current mode on screen
; Input:  None (reads from Player.Mode)
; Output: Mode indicator displayed
; Destroys: AX, BX, DX, SI
; ----------------------------------------------------------------------------
DisplayModeIndicator PROC
    PUSH AX
    PUSH BX
    PUSH DX
    PUSH SI
    
    ; Display at top right of screen
    MOV DH, 1
    MOV DL, 60
    LEA SI, ModeLabel
    MOV BL, 07h
    CALL WriteString
    
    ; Display mode name based on current mode
    MOV DH, 1
    MOV DL, 67
    MOV AL, Player.Mode
    
    CMP AL, 0
    JE DispMode_Manual
    CMP AL, 1
    JE DispMode_Assist
    CMP AL, 2
    JE DispMode_AutoSolve
    
DispMode_Manual:
    LEA SI, ModeManual
    MOV BL, 0Ah                 ; Green
    CALL WriteString
    JMP DispMode_Done
    
DispMode_Assist:
    LEA SI, ModeAssist
    MOV BL, 0Eh                 ; Yellow
    CALL WriteString
    JMP DispMode_Done
    
DispMode_AutoSolve:
    LEA SI, ModeAutoSolve
    MOV BL, 0Ch                 ; Red
    CALL WriteString
    
DispMode_Done:
    POP SI
    POP DX
    POP BX
    POP AX
    RET
DisplayModeIndicator ENDP

; ----------------------------------------------------------------------------
; Mode Indicator Strings
; ----------------------------------------------------------------------------
ModeLabel           DB "Mode:", 0
ModeManual          DB "Manual  ", 0
ModeAssist          DB "AI Hint ", 0
ModeAutoSolve       DB "AI Solve", 0

; ============================================================================
; VOICE ASSISTANT SYSTEM
; ============================================================================

; ----------------------------------------------------------------------------
; Message IDs
; ----------------------------------------------------------------------------
MSG_DEAD_END        EQU 0
MSG_ALMOST_RIGHT    EQU 1
MSG_ALMOST_LEFT     EQU 2
MSG_ALMOST_UP       EQU 3
MSG_ALMOST_DOWN     EQU 4
MSG_ANALYZING       EQU 5
MSG_GO_RIGHT        EQU 6
MSG_GO_LEFT         EQU 7
MSG_GO_UP           EQU 8
MSG_GO_DOWN         EQU 9
MSG_TRY_ANOTHER     EQU 10
MSG_PATH_FOUND      EQU 11
MSG_MAZE_SOLVED     EQU 12
MSG_BACKTRACKING    EQU 13
MSG_EXPLORING_BFS   EQU 14
MSG_OPTIMAL_PATH    EQU 15
MSG_LOOP_DETECTED   EQU 16
MSG_GOOD_PROGRESS   EQU 17
MSG_SPEED_INCREASED EQU 18
MSG_SPEED_DECREASED EQU 19
MSG_RESTART         EQU 20

; ----------------------------------------------------------------------------
; Voice Message Database
; ----------------------------------------------------------------------------
VoiceMessages:
    DB "Warning: Dead end ahead!", 0
    DB "Almost there! Move right.", 0
    DB "Almost there! Move left.", 0
    DB "Almost there! Move up.", 0
    DB "Almost there! Move down.", 0
    DB "Analyzing shortest path...", 0
    DB "Go right", 0
    DB "Go left", 0
    DB "Go up", 0
    DB "Go down", 0
    DB "Try another direction", 0
    DB "Path found!", 0
    DB "Maze solved! Congratulations!", 0
    DB "Backtracking to explore other paths", 0
    DB "Exploring level by level (BFS)", 0
    DB "Found optimal path with A*", 0
    DB "Loop detected! Try a different route", 0
    DB "Good progress! Keep going", 0
    DB "AI speed increased", 0
    DB "AI speed decreased", 0
    DB "Game restarted!", 0

; ----------------------------------------------------------------------------
; Message Offsets Lookup Table
; ----------------------------------------------------------------------------
MessageOffsets  DW OFFSET VoiceMessages
                DW OFFSET Msg1
                DW OFFSET Msg2
                DW OFFSET Msg3
                DW OFFSET Msg4
                DW OFFSET Msg5
                DW OFFSET Msg6
                DW OFFSET Msg7
                DW OFFSET Msg8
                DW OFFSET Msg9
                DW OFFSET Msg10
                DW OFFSET Msg11
                DW OFFSET Msg12
                DW OFFSET Msg13
                DW OFFSET Msg14
                DW OFFSET Msg15
                DW OFFSET Msg16
                DW OFFSET Msg17

; Calculate actual message offsets
Msg1    EQU VoiceMessages + 26      ; After "Warning: Dead end ahead!" + null
Msg2    EQU Msg1 + 27               ; After "Almost there! Move right." + null
Msg3    EQU Msg2 + 26               ; After "Almost there! Move left." + null
Msg4    EQU Msg3 + 24               ; After "Almost there! Move up." + null
Msg5    EQU Msg4 + 26               ; After "Almost there! Move down." + null
Msg6    EQU Msg5 + 28               ; After "Analyzing shortest path..." + null
Msg7    EQU Msg6 + 9                ; After "Go right" + null
Msg8    EQU Msg7 + 8                ; After "Go left" + null
Msg9    EQU Msg8 + 6                ; After "Go up" + null
Msg10   EQU Msg9 + 8                ; After "Go down" + null
Msg11   EQU Msg10 + 22              ; After "Try another direction" + null
Msg12   EQU Msg11 + 12              ; After "Path found!" + null
Msg13   EQU Msg12 + 31              ; After "Maze solved! Congratulations!" + null
Msg14   EQU Msg13 + 36              ; After "Backtracking to explore other paths" + null
Msg15   EQU Msg14 + 30              ; After "Exploring level by level (BFS)" + null
Msg16   EQU Msg15 + 28              ; After "Found optimal path with A*" + null
Msg17   EQU Msg16 + 35              ; After "Loop detected! Try a different route" + null

; ----------------------------------------------------------------------------
; Voice Assistant State
; ----------------------------------------------------------------------------
CurrentMessage      DB 0            ; Current message ID being displayed
MessageTimeout      DW 0            ; Frames remaining to display message
MessageRow          EQU 23          ; Row to display messages (near bottom)
MessageCol          EQU 2           ; Column to start messages

; ----------------------------------------------------------------------------
; VoiceOutput - Display a voice message on screen
; Input:  AL = message ID (0-17)
; Output: Message displayed at fixed position
; Destroys: BX, DX, SI
; ----------------------------------------------------------------------------
VoiceOutput PROC
    PUSH AX
    PUSH BX
    PUSH DX
    PUSH SI
    
    ; Validate message ID
    CMP AL, 17
    JA VoiceOut_Invalid
    
    ; Store current message
    MOV CurrentMessage, AL
    
    ; Set timeout (60 frames = ~1 second at 60 FPS, or ~3 seconds at 18.2 FPS)
    MOV MessageTimeout, 90
    
    ; Get message string pointer
    MOV BL, AL
    MOV BH, 0
    SHL BX, 1                   ; Multiply by 2 (word size)
    LEA SI, MessageOffsets
    ADD SI, BX
    MOV SI, [SI]                ; SI = pointer to message string
    
    ; Display message
    MOV DH, MessageRow
    MOV DL, MessageCol
    MOV AH, 0Eh                 ; Yellow on black (bright)
    CALL WriteStringToBuffer
    
VoiceOut_Invalid:
    POP SI
    POP DX
    POP BX
    POP AX
    RET
VoiceOutput ENDP

; ----------------------------------------------------------------------------
; DisplayMessage - Show text message at fixed screen position
; Input:  SI = pointer to null-terminated string
; Output: Message displayed
; Destroys: AX, DX
; ----------------------------------------------------------------------------
DisplayMessage PROC
    PUSH AX
    PUSH DX
    PUSH SI
    
    ; Display at message position
    MOV DH, MessageRow
    MOV DL, MessageCol
    MOV AH, 0Eh                 ; Yellow on black
    CALL WriteStringToBuffer
    
    POP SI
    POP DX
    POP AX
    RET
DisplayMessage ENDP

; ----------------------------------------------------------------------------
; ClearMessage - Clear the message display area
; Input:  None
; Output: Message area cleared
; Destroys: AX, DX
; ----------------------------------------------------------------------------
ClearMessage PROC
    PUSH AX
    PUSH CX
    PUSH DX
    
    ; Clear message row by writing spaces
    MOV DH, MessageRow
    MOV DL, MessageCol
    MOV CX, 76                  ; Clear 76 characters (80 - 4 margin)
    
ClearMsg_Loop:
    MOV AL, ' '                 ; Space character
    MOV AH, 07h                 ; Normal attribute
    CALL WriteCharToBuffer
    INC DL
    LOOP ClearMsg_Loop
    
    ; Reset message state
    MOV MessageTimeout, 0
    MOV CurrentMessage, 0FFh    ; Invalid message ID
    
    POP DX
    POP CX
    POP AX
    RET
ClearMessage ENDP

; ----------------------------------------------------------------------------
; UpdateMessageTimeout - Decrement message timeout and clear if expired
; Input:  None
; Output: Message cleared if timeout expired
; Destroys: AX
; ----------------------------------------------------------------------------
UpdateMessageTimeout PROC
    PUSH AX
    
    ; Check if message is active
    CMP MessageTimeout, 0
    JE UpdateMsg_Done
    
    ; Decrement timeout
    DEC MessageTimeout
    
    ; Check if expired
    CMP MessageTimeout, 0
    JNE UpdateMsg_Done
    
    ; Clear message
    CALL ClearMessage
    
UpdateMsg_Done:
    POP AX
    RET
UpdateMessageTimeout ENDP

; ============================================================================
; CONTEXT ANALYSIS FOR SMART HINTS
; ============================================================================

; ----------------------------------------------------------------------------
; Position History for Loop Detection
; ----------------------------------------------------------------------------
PositionHistory     DB 20 DUP(0)   ; Store last 10 positions (X,Y pairs)
HistoryIndex        DB 0            ; Current index in history buffer
HistoryCount        DB 0            ; Number of positions stored

; ----------------------------------------------------------------------------
; AnalyzePlayerContext - Analyze player's situation and suggest appropriate message
; Input:  None (reads from Player position and CurrentMaze)
; Output: AL = appropriate message ID
; Destroys: BX, CX, DX
; ----------------------------------------------------------------------------
AnalyzePlayerContext PROC
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    
    ; Get player position
    MOV AL, Player.PosX
    MOV AH, Player.PosY
    
    ; First, check if player reached goal
    CMP AL, CurrentMaze.GoalX
    JNE AnalyzeCtx_NotGoal
    CMP AH, CurrentMaze.GoalY
    JNE AnalyzeCtx_NotGoal
    MOV AL, MSG_MAZE_SOLVED
    JMP AnalyzeCtx_Done
    
AnalyzeCtx_NotGoal:
    ; Check for dead end (3 or 4 walls around player)
    MOV AL, Player.PosX
    MOV AH, Player.PosY
    CALL CountWallsAroundPlayer ; Returns wall count in BL
    CMP BL, 3
    JAE AnalyzeCtx_DeadEnd
    
    ; Check distance to goal
    MOV AL, Player.PosX
    MOV AH, Player.PosY
    MOV CL, CurrentMaze.GoalX
    MOV CH, CurrentMaze.GoalY
    CALL CalculateManhattanDist ; Returns distance in AX
    
    ; If very close to goal (distance <= 3), give directional hint
    CMP AX, 3
    JBE AnalyzeCtx_NearGoal
    
    ; Check for loop (visited same area recently)
    CALL DetectLoop             ; Returns 1 in AL if loop detected
    CMP AL, 1
    JE AnalyzeCtx_Loop
    
    ; Default: good progress message
    MOV AL, MSG_GOOD_PROGRESS
    JMP AnalyzeCtx_Done
    
AnalyzeCtx_DeadEnd:
    MOV AL, MSG_DEAD_END
    JMP AnalyzeCtx_Done
    
AnalyzeCtx_NearGoal:
    ; Determine direction to goal
    MOV AL, Player.PosX
    MOV CL, CurrentMaze.GoalX
    MOV AH, Player.PosY
    MOV CH, CurrentMaze.GoalY
    
    ; Check horizontal distance
    CMP AL, CL
    JE AnalyzeCtx_CheckVertical
    JA AnalyzeCtx_GoalLeft
    
AnalyzeCtx_GoalRight:
    MOV AL, MSG_ALMOST_RIGHT
    JMP AnalyzeCtx_Done
    
AnalyzeCtx_GoalLeft:
    MOV AL, MSG_ALMOST_LEFT
    JMP AnalyzeCtx_Done
    
AnalyzeCtx_CheckVertical:
    ; Check vertical distance
    CMP AH, CH
    JE AnalyzeCtx_Done          ; Already at goal (shouldn't happen)
    JA AnalyzeCtx_GoalUp
    
AnalyzeCtx_GoalDown:
    MOV AL, MSG_ALMOST_DOWN
    JMP AnalyzeCtx_Done
    
AnalyzeCtx_GoalUp:
    MOV AL, MSG_ALMOST_UP
    JMP AnalyzeCtx_Done
    
AnalyzeCtx_Loop:
    MOV AL, MSG_LOOP_DETECTED
    
AnalyzeCtx_Done:
    POP SI
    POP DX
    POP CX
    POP BX
    RET
AnalyzePlayerContext ENDP

; ----------------------------------------------------------------------------
; CountWallsAroundPlayer - Count how many walls surround the player
; Input:  AL = X coordinate, AH = Y coordinate
; Output: BL = number of walls (0-4)
; Destroys: CX
; ----------------------------------------------------------------------------
CountWallsAroundPlayer PROC
    PUSH AX
    PUSH CX
    
    MOV BL, 0                   ; Wall counter
    
    ; Check North wall
    MOV CL, 0                   ; North direction
    CALL HasWall
    JZ CountWalls_CheckSouth
    INC BL
    
CountWalls_CheckSouth:
    ; Check South wall
    MOV CL, 1                   ; South direction
    CALL HasWall
    JZ CountWalls_CheckEast
    INC BL
    
CountWalls_CheckEast:
    ; Check East wall
    MOV CL, 2                   ; East direction
    CALL HasWall
    JZ CountWalls_CheckWest
    INC BL
    
CountWalls_CheckWest:
    ; Check West wall
    MOV CL, 3                   ; West direction
    CALL HasWall
    JZ CountWalls_Done
    INC BL
    
CountWalls_Done:
    POP CX
    POP AX
    RET
CountWallsAroundPlayer ENDP

; ----------------------------------------------------------------------------
; CalculateManhattanDist - Calculate Manhattan distance between two points
; Input:  AL = X1, AH = Y1, CL = X2, CH = Y2
; Output: AX = Manhattan distance (|X1-X2| + |Y1-Y2|)
; Destroys: BX, DX
; ----------------------------------------------------------------------------
CalculateManhattanDist PROC
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Calculate |X1 - X2|
    MOV BL, AL                  ; BL = X1
    MOV BH, 0
    MOV DL, CL                  ; DL = X2
    MOV DH, 0
    
    CMP BL, DL
    JAE CalcDist_X_NoNeg
    ; X1 < X2, so distance = X2 - X1
    MOV AL, DL
    SUB AL, BL
    JMP CalcDist_Y
    
CalcDist_X_NoNeg:
    ; X1 >= X2, so distance = X1 - X2
    MOV AL, BL
    SUB AL, DL
    
CalcDist_Y:
    ; Save X distance
    MOV BL, AL                  ; BL = |X1 - X2|
    
    ; Calculate |Y1 - Y2|
    POP DX
    PUSH DX
    MOV AL, AH                  ; AL = Y1 (from original AH)
    MOV DL, CH                  ; DL = Y2
    
    CMP AL, DL
    JAE CalcDist_Y_NoNeg
    ; Y1 < Y2, so distance = Y2 - Y1
    MOV AL, DL
    SUB AL, AH
    JMP CalcDist_Sum
    
CalcDist_Y_NoNeg:
    ; Y1 >= Y2, so distance = Y1 - Y2
    SUB AL, DL
    
CalcDist_Sum:
    ; Sum distances
    MOV AH, 0
    ADD AL, BL                  ; AX = |X1-X2| + |Y1-Y2|
    
    POP DX
    POP CX
    POP BX
    RET
CalculateManhattanDist ENDP

; ----------------------------------------------------------------------------
; AddToPositionHistory - Add current position to history for loop detection
; Input:  AL = X coordinate, AH = Y coordinate
; Output: Position added to history
; Destroys: BX, SI
; ----------------------------------------------------------------------------
AddToPositionHistory PROC
    PUSH AX
    PUSH BX
    PUSH SI
    
    ; Get current history index
    MOV BL, HistoryIndex
    MOV BH, 0
    SHL BX, 1                   ; Multiply by 2 (X,Y pair)
    
    ; Store position
    LEA SI, PositionHistory
    ADD SI, BX
    MOV [SI], AL                ; Store X
    INC SI
    MOV [SI], AH                ; Store Y
    
    ; Update index (circular buffer)
    INC HistoryIndex
    CMP HistoryIndex, 10        ; Max 10 positions
    JB AddHist_UpdateCount
    MOV HistoryIndex, 0         ; Wrap around
    
AddHist_UpdateCount:
    ; Update count (max 10)
    CMP HistoryCount, 10
    JAE AddHist_Done
    INC HistoryCount
    
AddHist_Done:
    POP SI
    POP BX
    POP AX
    RET
AddToPositionHistory ENDP

; ----------------------------------------------------------------------------
; DetectLoop - Check if player is revisiting recent positions
; Input:  None (reads from Player position and PositionHistory)
; Output: AL = 1 if loop detected, 0 otherwise
; Destroys: BX, CX, SI
; ----------------------------------------------------------------------------
DetectLoop PROC
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    
    ; Need at least 5 positions to detect a loop
    CMP HistoryCount, 5
    JB DetectLoop_NoLoop
    
    ; Get current player position
    MOV CL, Player.PosX
    MOV CH, Player.PosY
    
    ; Check last 5 positions (excluding most recent)
    MOV BL, 0                   ; Counter
    MOV SI, 0                   ; History index
    
DetectLoop_CheckPos:
    CMP BL, 5
    JAE DetectLoop_NoLoop
    
    ; Get position from history
    LEA DX, PositionHistory
    ADD DX, SI
    PUSH SI
    MOV SI, DX
    MOV AL, [SI]                ; X coordinate
    INC SI
    MOV AH, [SI]                ; Y coordinate
    POP SI
    
    ; Compare with current position
    CMP AL, CL
    JNE DetectLoop_NextPos
    CMP AH, CH
    JNE DetectLoop_NextPos
    
    ; Found a match - loop detected!
    MOV AL, 1
    JMP DetectLoop_Done
    
DetectLoop_NextPos:
    ADD SI, 2                   ; Move to next position (X,Y pair)
    INC BL
    JMP DetectLoop_CheckPos
    
DetectLoop_NoLoop:
    MOV AL, 0
    
DetectLoop_Done:
    POP SI
    POP DX
    POP CX
    POP BX
    RET
DetectLoop ENDP

; ============================================================================
; AI DECISION EXPLANATION SYSTEM
; ============================================================================

; ----------------------------------------------------------------------------
; AI Decision State Variables
; ----------------------------------------------------------------------------
AICurrentDirection  DB 0            ; Current direction AI is exploring
AIBacktracking      DB 0            ; 1 if AI is backtracking, 0 otherwise
BFSCurrentLevel     DB 0            ; Current BFS exploration level
AStarFScore         DW 0            ; Current A* f-score for display
AStarGScore         DW 0            ; Current A* g-score for display
AStarHScore         DW 0            ; Current A* h-score for display

; ----------------------------------------------------------------------------
; ExplainAIDecision - Generate explanation message for AI's current action
; Input:  AL = direction (0=North, 1=South, 2=East, 3=West)
;         AH = algorithm type (0=DFS, 1=BFS, 2=A*)
; Output: Appropriate explanation message displayed
; Destroys: BX, CX, DX, SI
; ----------------------------------------------------------------------------
ExplainAIDecision PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    
    ; Store current direction
    MOV AICurrentDirection, AL
    
    ; Check algorithm type
    CMP AH, ALGO_DFS
    JE ExplainAI_DFS
    CMP AH, ALGO_BFS
    JE ExplainAI_BFS
    CMP AH, ALGO_ASTAR
    JE ExplainAI_AStar
    JMP ExplainAI_Done
    
ExplainAI_DFS:
    ; Check if backtracking
    CMP AIBacktracking, 1
    JE ExplainAI_DFS_Backtrack
    
    ; Normal DFS exploration - show direction
    CALL GetDirectionMessage    ; Returns message ID in AL
    CALL VoiceOutput
    JMP ExplainAI_Done
    
ExplainAI_DFS_Backtrack:
    ; Explain backtracking
    MOV AL, MSG_BACKTRACKING
    CALL VoiceOutput
    JMP ExplainAI_Done
    
ExplainAI_BFS:
    ; Explain BFS level-by-level exploration
    MOV AL, MSG_EXPLORING_BFS
    CALL VoiceOutput
    
    ; Could also display current level number
    ; (Implementation would require converting BFSCurrentLevel to string)
    JMP ExplainAI_Done
    
ExplainAI_AStar:
    ; Explain A* optimal pathfinding
    MOV AL, MSG_OPTIMAL_PATH
    CALL VoiceOutput
    
    ; Display heuristic values (for advanced users)
    CALL DisplayAStarScores
    JMP ExplainAI_Done
    
ExplainAI_Done:
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
ExplainAIDecision ENDP

; ----------------------------------------------------------------------------
; GetDirectionMessage - Convert direction to appropriate message ID
; Input:  AL = direction (0=North, 1=South, 2=East, 3=West)
; Output: AL = message ID
; Destroys: None
; ----------------------------------------------------------------------------
GetDirectionMessage PROC
    PUSH BX
    
    ; Map direction to message
    CMP AL, 0
    JE GetDir_North
    CMP AL, 1
    JE GetDir_South
    CMP AL, 2
    JE GetDir_East
    CMP AL, 3
    JE GetDir_West
    
    ; Default
    MOV AL, MSG_TRY_ANOTHER
    JMP GetDir_Done
    
GetDir_North:
    MOV AL, MSG_GO_UP
    JMP GetDir_Done
    
GetDir_South:
    MOV AL, MSG_GO_DOWN
    JMP GetDir_Done
    
GetDir_East:
    MOV AL, MSG_GO_RIGHT
    JMP GetDir_Done
    
GetDir_West:
    MOV AL, MSG_GO_LEFT
    
GetDir_Done:
    POP BX
    RET
GetDirectionMessage ENDP

; ----------------------------------------------------------------------------
; DisplayAStarScores - Display A* heuristic scores for debugging
; Input:  None (reads from AStarFScore, AStarGScore, AStarHScore)
; Output: Scores displayed on screen
; Destroys: AX, BX, DX, SI
; ----------------------------------------------------------------------------
DisplayAStarScores PROC
    PUSH AX
    PUSH BX
    PUSH DX
    PUSH SI
    
    ; Only display if debug mode is enabled
    CMP DebugMode, 1
    JNE DispAStar_Done
    
    ; Display at a fixed position (e.g., row 22)
    MOV DH, 22
    MOV DL, 2
    LEA SI, AStarScoreLabel
    MOV AH, 0Bh                 ; Cyan
    CALL WriteStringToBuffer
    
    ; Display f-score (would need number-to-string conversion)
    ; For now, just show the label
    ; In a full implementation, convert AStarFScore to string and display
    
DispAStar_Done:
    POP SI
    POP DX
    POP BX
    POP AX
    RET
DisplayAStarScores ENDP

; ----------------------------------------------------------------------------
; SetAIBacktracking - Set backtracking flag for DFS explanation
; Input:  AL = 1 to enable backtracking, 0 to disable
; Output: AIBacktracking flag updated
; Destroys: None
; ----------------------------------------------------------------------------
SetAIBacktracking PROC
    MOV AIBacktracking, AL
    RET
SetAIBacktracking ENDP

; ----------------------------------------------------------------------------
; SetBFSLevel - Set current BFS exploration level
; Input:  AL = current level
; Output: BFSCurrentLevel updated
; Destroys: None
; ----------------------------------------------------------------------------
SetBFSLevel PROC
    MOV BFSCurrentLevel, AL
    RET
SetBFSLevel ENDP

; ----------------------------------------------------------------------------
; SetAStarScores - Set A* scores for display
; Input:  AX = f-score, BX = g-score, CX = h-score
; Output: Score variables updated
; Destroys: None
; ----------------------------------------------------------------------------
SetAStarScores PROC
    MOV AStarFScore, AX
    MOV AStarGScore, BX
    MOV AStarHScore, CX
    RET
SetAStarScores ENDP

; ----------------------------------------------------------------------------
; AI Explanation Strings
; ----------------------------------------------------------------------------
AStarScoreLabel     DB "A* Scores: f=", 0

; ============================================================================
; HINT SYSTEM FOR MANUAL MODE
; ============================================================================

; ----------------------------------------------------------------------------
; Hint System State
; ----------------------------------------------------------------------------
LastHintTime        DW 0            ; Timer tick of last hint request
HintCooldown        EQU 30          ; Minimum frames between hints
HintPathBuffer      DB 40 DUP(?)   ; Buffer for hint path (X,Y pairs)
HintPathLength      DB 0            ; Length of hint path

; ----------------------------------------------------------------------------
; GetHint - Provide next best move hint without revealing full solution
; Input:  None (uses Player position and CurrentMaze)
; Output: Hint message displayed, Player.Hints incremented
; Destroys: AX, BX, CX, DX, SI, DI
; ----------------------------------------------------------------------------
GetHint PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI
    
    ; Check cooldown to prevent hint spam
    CALL CheckHintCooldown
    JC GetHint_Cooldown
    
    ; Run A* algorithm partially to find next best move
    ; We'll use a simplified version that just finds the first step
    CALL FindNextBestMove       ; Returns direction in AL
    
    ; Check if a valid move was found
    CMP AL, 0FFh
    JE GetHint_NoPath
    
    ; Convert direction to message
    CALL GetDirectionMessage    ; Returns message ID in AL
    
    ; Display hint message
    CALL VoiceOutput
    
    ; Play hint sound effect
    CALL PlayHintSound
    
    ; Increment hint counter
    INC Player.Hints
    
    ; Update last hint time
    CALL UpdateHintTime
    
    JMP GetHint_Done
    
GetHint_Cooldown:
    ; Display cooldown message
    MOV AL, MSG_TRY_ANOTHER
    CALL VoiceOutput
    JMP GetHint_Done
    
GetHint_NoPath:
    ; No path found (shouldn't happen in valid maze)
    MOV AL, MSG_TRY_ANOTHER
    CALL VoiceOutput
    
GetHint_Done:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
GetHint ENDP

; ----------------------------------------------------------------------------
; FindNextBestMove - Use BFS to find next best move toward goal
; Input:  None (uses Player position and CurrentMaze)
; Output: AL = direction (0=North, 1=South, 2=East, 3=West), 0FFh if no path
; Destroys: BX, CX, DX, SI, DI
; ----------------------------------------------------------------------------
FindNextBestMove PROC
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI
    
    ; Clear visited flags for pathfinding
    CALL ClearAllVisited
    
    ; Initialize BFS queue
    MOV QueueHead, 0
    MOV QueueTail, 0
    
    ; Enqueue starting position (player position)
    MOV AL, Player.PosX
    MOV AH, Player.PosY
    CALL EnqueuePosition
    JC FindNext_NoPath
    
    ; Mark start as visited
    MOV AL, Player.PosX
    MOV AH, Player.PosY
    CALL MarkVisited
    
    ; Store parent as -1 for start position
    MOV BX, 0
    LEA SI, HintPathBuffer
    MOV BYTE PTR [SI], 0FFh     ; No parent
    MOV BYTE PTR [SI+1], 0FFh
    
FindNext_BFSLoop:
    ; Check if queue is empty
    MOV AX, QueueHead
    CMP AX, QueueTail
    JE FindNext_NoPath
    
    ; Dequeue current position
    CALL DequeuePosition        ; Returns X in AL, Y in AH
    JC FindNext_NoPath
    
    ; Save current position
    MOV CL, AL                  ; CL = current X
    MOV CH, AH                  ; CH = current Y
    
    ; Check if we reached the goal
    CMP CL, CurrentMaze.GoalX
    JNE FindNext_NotGoal
    CMP CH, CurrentMaze.GoalY
    JNE FindNext_NotGoal
    
    ; Found goal! Reconstruct first step
    CALL ReconstructFirstStep   ; Returns direction in AL
    JMP FindNext_Done
    
FindNext_NotGoal:
    ; Explore all 4 neighbors
    CALL ExploreNeighborsForHint
    JMP FindNext_BFSLoop
    
FindNext_NoPath:
    MOV AL, 0FFh                ; No path found
    
FindNext_Done:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    RET
FindNextBestMove ENDP

; ----------------------------------------------------------------------------
; EnqueuePosition - Add position to BFS queue
; Input:  AL = X coordinate, AH = Y coordinate
; Output: CF = 0 on success, CF = 1 on queue full
; Destroys: BX, SI
; ----------------------------------------------------------------------------
EnqueuePosition PROC
    PUSH AX
    PUSH BX
    PUSH SI
    
    ; Check if queue is full
    MOV BX, QueueTail
    INC BX
    INC BX                      ; Each entry is 2 bytes
    CMP BX, BFS_QUEUE_SIZE
    JAE Enqueue_Full
    
    ; Add to queue
    LEA SI, BFSQueue
    MOV BX, QueueTail
    ADD SI, BX
    MOV [SI], AL                ; Store X
    INC SI
    MOV [SI], AH                ; Store Y
    
    ; Update tail
    ADD QueueTail, 2
    
    ; Success
    CLC
    JMP Enqueue_Done
    
Enqueue_Full:
    STC
    
Enqueue_Done:
    POP SI
    POP BX
    POP AX
    RET
EnqueuePosition ENDP

; ----------------------------------------------------------------------------
; DequeuePosition - Remove position from BFS queue
; Input:  None
; Output: AL = X coordinate, AH = Y coordinate, CF = 0 on success, CF = 1 if empty
; Destroys: BX, SI
; ----------------------------------------------------------------------------
DequeuePosition PROC
    PUSH BX
    PUSH SI
    
    ; Check if queue is empty
    MOV BX, QueueHead
    CMP BX, QueueTail
    JAE Dequeue_Empty
    
    ; Get from queue
    LEA SI, BFSQueue
    ADD SI, BX
    MOV AL, [SI]                ; Get X
    INC SI
    MOV AH, [SI]                ; Get Y
    
    ; Update head
    ADD QueueHead, 2
    
    ; Success
    CLC
    JMP Dequeue_Done
    
Dequeue_Empty:
    STC
    
Dequeue_Done:
    POP SI
    POP BX
    RET
DequeuePosition ENDP

; ----------------------------------------------------------------------------
; ExploreNeighborsForHint - Explore neighbors during hint BFS
; Input:  CL = current X, CH = current Y
; Output: Neighbors enqueued if valid
; Destroys: AX, BX, DX
; ----------------------------------------------------------------------------
ExploreNeighborsForHint PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Try North (X, Y-1)
    CMP CH, 0
    JE ExploreHint_South
    MOV AL, CL
    MOV AH, CH
    DEC AH
    ; Check wall
    PUSH AX
    MOV AL, CL
    MOV AH, CH
    PUSH CX
    MOV CL, 0                   ; North
    CALL HasWall
    POP CX
    POP AX
    JNZ ExploreHint_South
    ; Check visited
    CALL IsVisited
    JZ ExploreHint_South
    ; Enqueue and mark visited
    CALL MarkVisited
    CALL EnqueuePosition
    
ExploreHint_South:
    ; Try South (X, Y+1)
    MOV AL, CL
    MOV AH, CH
    INC AH
    CMP AH, CurrentMaze.Height
    JAE ExploreHint_East
    ; Check wall
    PUSH AX
    MOV AL, CL
    MOV AH, CH
    PUSH CX
    MOV CL, 1                   ; South
    CALL HasWall
    POP CX
    POP AX
    JNZ ExploreHint_East
    ; Check visited
    CALL IsVisited
    JZ ExploreHint_East
    ; Enqueue and mark visited
    CALL MarkVisited
    CALL EnqueuePosition
    
ExploreHint_East:
    ; Try East (X+1, Y)
    MOV AL, CL
    INC AL
    MOV AH, CH
    CMP AL, CurrentMaze.Width
    JAE ExploreHint_West
    ; Check wall
    PUSH AX
    MOV AL, CL
    MOV AH, CH
    PUSH CX
    MOV CL, 2                   ; East
    CALL HasWall
    POP CX
    POP AX
    JNZ ExploreHint_West
    ; Check visited
    CALL IsVisited
    JZ ExploreHint_West
    ; Enqueue and mark visited
    CALL MarkVisited
    CALL EnqueuePosition
    
ExploreHint_West:
    ; Try West (X-1, Y)
    CMP CL, 0
    JE ExploreHint_Done
    MOV AL, CL
    DEC AL
    MOV AH, CH
    ; Check wall
    PUSH AX
    MOV AL, CL
    MOV AH, CH
    PUSH CX
    MOV CL, 3                   ; West
    CALL HasWall
    POP CX
    POP AX
    JNZ ExploreHint_Done
    ; Check visited
    CALL IsVisited
    JZ ExploreHint_Done
    ; Enqueue and mark visited
    CALL MarkVisited
    CALL EnqueuePosition
    
ExploreHint_Done:
    POP DX
    POP CX
    POP BX
    POP AX
    RET
ExploreNeighborsForHint ENDP

; ----------------------------------------------------------------------------
; ReconstructFirstStep - Determine first step from player to goal
; Input:  None (uses BFS path data)
; Output: AL = direction of first step
; Destroys: BX, CX
; ----------------------------------------------------------------------------
ReconstructFirstStep PROC
    PUSH BX
    PUSH CX
    
    ; For simplicity, determine direction from player position to next cell
    ; In a full implementation, would trace back through parent pointers
    
    ; Get player position
    MOV BL, Player.PosX
    MOV BH, Player.PosY
    
    ; Check which direction has no wall and is toward goal
    ; Try each direction and pick the first valid one
    
    ; Try North
    CMP BH, 0
    JE ReconFirst_South
    MOV AL, BL
    MOV AH, BH
    PUSH BX
    MOV CL, 0
    CALL HasWall
    POP BX
    JNZ ReconFirst_South
    MOV AL, 0                   ; North
    JMP ReconFirst_Done
    
ReconFirst_South:
    ; Try South
    MOV AL, BL
    MOV AH, BH
    INC AH
    CMP AH, CurrentMaze.Height
    JAE ReconFirst_East
    MOV AL, BL
    MOV AH, BH
    PUSH BX
    MOV CL, 1
    CALL HasWall
    POP BX
    JNZ ReconFirst_East
    MOV AL, 1                   ; South
    JMP ReconFirst_Done
    
ReconFirst_East:
    ; Try East
    MOV AL, BL
    INC AL
    CMP AL, CurrentMaze.Width
    JAE ReconFirst_West
    MOV AL, BL
    MOV AH, BH
    PUSH BX
    MOV CL, 2
    CALL HasWall
    POP BX
    JNZ ReconFirst_West
    MOV AL, 2                   ; East
    JMP ReconFirst_Done
    
ReconFirst_West:
    ; Try West
    CMP BL, 0
    JE ReconFirst_None
    MOV AL, BL
    MOV AH, BH
    PUSH BX
    MOV CL, 3
    CALL HasWall
    POP BX
    JNZ ReconFirst_None
    MOV AL, 3                   ; West
    JMP ReconFirst_Done
    
ReconFirst_None:
    MOV AL, 0FFh                ; No valid direction
    
ReconFirst_Done:
    POP CX
    POP BX
    RET
ReconstructFirstStep ENDP

; ----------------------------------------------------------------------------
; CheckHintCooldown - Check if enough time has passed since last hint
; Input:  None
; Output: CF = 0 if cooldown expired, CF = 1 if still in cooldown
; Destroys: AX, BX
; ----------------------------------------------------------------------------
CheckHintCooldown PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Get current time (using BIOS timer)
    MOV AH, 00h
    INT 1Ah                     ; CX:DX = tick count
    
    ; Calculate elapsed time since last hint
    MOV AX, DX
    SUB AX, LastHintTime
    
    ; Check if cooldown period has passed
    CMP AX, HintCooldown
    JAE CheckCool_Expired
    
    ; Still in cooldown
    STC
    JMP CheckCool_Done
    
CheckCool_Expired:
    ; Cooldown expired
    CLC
    
CheckCool_Done:
    POP DX
    POP CX
    POP BX
    POP AX
    RET
CheckHintCooldown ENDP

; ----------------------------------------------------------------------------
; UpdateHintTime - Update last hint time to current time
; Input:  None
; Output: LastHintTime updated
; Destroys: AX, CX, DX
; ----------------------------------------------------------------------------
UpdateHintTime PROC
    PUSH AX
    PUSH CX
    PUSH DX
    
    ; Get current time
    MOV AH, 00h
    INT 1Ah                     ; CX:DX = tick count
    
    ; Store current time
    MOV LastHintTime, DX
    
    POP DX
    POP CX
    POP AX
    RET
UpdateHintTime ENDP

; ============================================================================
; PC SPEAKER AUDIO FEEDBACK
; ============================================================================

; ----------------------------------------------------------------------------
; Sound Effect Constants (Frequencies in Hz)
; ----------------------------------------------------------------------------
FREQ_MOVE           EQU 800     ; Short beep for movement
FREQ_COLLISION      EQU 200     ; Low tone for collision
FREQ_WIN_1          EQU 523     ; C note (Do)
FREQ_WIN_2          EQU 659     ; E note (Mi)
FREQ_WIN_3          EQU 784     ; G note (Sol)
FREQ_HINT           EQU 1000    ; High tone for hint

; Duration Constants (in milliseconds)
DUR_SHORT           EQU 50      ; Short beep
DUR_MEDIUM          EQU 100     ; Medium beep
DUR_LONG            EQU 200     ; Long beep



; ----------------------------------------------------------------------------
; PlayBeep - Generate a tone using PC Speaker
; Input:  AX = frequency in Hz
;         BX = duration in milliseconds
; Output: None
; Destroys: AX, BX, CX, DX
; ----------------------------------------------------------------------------
PlayBeep PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Check if sound is enabled
    CMP ConfigSound, 0
    JE PlayBeep_Exit
    
    ; Check for zero frequency (silence)
    CMP AX, 0
    JE PlayBeep_Exit
    
    ; Calculate timer divisor: 1193180 / frequency
    ; Timer frequency = 1193180 Hz (PIT frequency)
    PUSH BX                     ; Save duration
    
    MOV DX, 12h                 ; DX:AX = 1193180 (0x1234DC)
    MOV BX, 34h
    MOV CX, AX                  ; CX = frequency
    MOV AX, BX
    MOV BX, DX
    ; Now BX:AX = 1193180
    
    ; Divide by frequency
    ; For simplicity, we'll use a simpler calculation
    ; Divisor = 1193180 / frequency
    MOV AX, 1193180 / 1000      ; Approximate for common frequencies
    MOV BX, CX                  ; BX = frequency
    XOR DX, DX
    DIV BX                      ; AX = divisor
    MOV CX, AX                  ; CX = divisor
    
    ; Program the PIT (Programmable Interval Timer)
    ; Set command byte: Channel 2, LSB/MSB, Square wave
    MOV AL, 0B6h                ; 10110110b
    OUT 43h, AL                 ; Send to command register
    
    ; Send divisor to channel 2
    MOV AX, CX                  ; AX = divisor
    OUT 42h, AL                 ; Send low byte
    MOV AL, AH
    OUT 42h, AL                 ; Send high byte
    
    ; Enable speaker (turn on bits 0 and 1 of port 61h)
    IN AL, 61h                  ; Read current port value
    OR AL, 03h                  ; Set bits 0 and 1
    OUT 61h, AL                 ; Enable speaker
    
    ; Delay for duration
    POP BX                      ; Restore duration
    CALL DelayMS
    
    ; Disable speaker (turn off bits 0 and 1 of port 61h)
    IN AL, 61h                  ; Read current port value
    AND AL, 0FCh                ; Clear bits 0 and 1
    OUT 61h, AL                 ; Disable speaker
    
PlayBeep_Exit:
    POP DX
    POP CX
    POP BX
    POP AX
    RET
PlayBeep ENDP

; ----------------------------------------------------------------------------
; DelayMS - Delay for specified milliseconds
; Input:  BX = delay in milliseconds
; Output: None
; Destroys: CX, DX
; ----------------------------------------------------------------------------
DelayMS PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Get starting time
    MOV AH, 00h
    INT 1Ah                     ; CX:DX = tick count
    MOV DI, DX                  ; Save start time in DI
    
    ; Calculate target ticks (18.2 ticks per second)
    ; ticks = (milliseconds * 18.2) / 1000
    ; Approximate: ticks = milliseconds / 55
    MOV AX, BX                  ; AX = milliseconds
    MOV BX, 55
    XOR DX, DX
    DIV BX                      ; AX = ticks needed
    MOV SI, AX                  ; SI = target ticks
    
    ; If less than 1 tick, use busy loop
    CMP SI, 0
    JE DelayMS_BusyLoop
    
DelayMS_WaitLoop:
    ; Get current time
    MOV AH, 00h
    INT 1Ah                     ; CX:DX = tick count
    
    ; Calculate elapsed ticks
    MOV AX, DX
    SUB AX, DI                  ; AX = elapsed ticks
    
    ; Check if we've waited long enough
    CMP AX, SI
    JB DelayMS_WaitLoop
    JMP DelayMS_Done
    
DelayMS_BusyLoop:
    ; For very short delays, use a busy loop
    MOV CX, BX                  ; CX = milliseconds
    SHL CX, 4                   ; Multiply by 16 for loop count
DelayMS_BusyInner:
    LOOP DelayMS_BusyInner
    
DelayMS_Done:
    POP DX
    POP CX
    POP BX
    POP AX
    RET
DelayMS ENDP

; ----------------------------------------------------------------------------
; PlayMoveSound - Play sound effect for successful movement
; Input:  None
; Output: None
; Destroys: AX, BX
; ----------------------------------------------------------------------------
PlayMoveSound PROC
    PUSH AX
    PUSH BX
    
    MOV AX, FREQ_MOVE           ; 800 Hz
    MOV BX, DUR_SHORT           ; 50 ms
    CALL PlayBeep
    
    POP BX
    POP AX
    RET
PlayMoveSound ENDP

; ----------------------------------------------------------------------------
; PlayCollisionSound - Play sound effect for wall collision
; Input:  None
; Output: None
; Destroys: AX, BX
; ----------------------------------------------------------------------------
PlayCollisionSound PROC
    PUSH AX
    PUSH BX
    
    MOV AX, FREQ_COLLISION      ; 200 Hz (low tone)
    MOV BX, DUR_MEDIUM          ; 100 ms
    CALL PlayBeep
    
    POP BX
    POP AX
    RET
PlayCollisionSound ENDP

; ----------------------------------------------------------------------------
; PlayWinMelody - Play victory melody when goal is reached
; Input:  None
; Output: None
; Destroys: AX, BX
; ----------------------------------------------------------------------------
PlayWinMelody PROC
    PUSH AX
    PUSH BX
    
    ; Play three ascending notes (C-E-G chord)
    
    ; First note: C (523 Hz)
    MOV AX, FREQ_WIN_1
    MOV BX, DUR_MEDIUM
    CALL PlayBeep
    
    ; Short pause
    MOV BX, 50
    CALL DelayMS
    
    ; Second note: E (659 Hz)
    MOV AX, FREQ_WIN_2
    MOV BX, DUR_MEDIUM
    CALL PlayBeep
    
    ; Short pause
    MOV BX, 50
    CALL DelayMS
    
    ; Third note: G (784 Hz)
    MOV AX, FREQ_WIN_3
    MOV BX, DUR_LONG
    CALL PlayBeep
    
    POP BX
    POP AX
    RET
PlayWinMelody ENDP

; ----------------------------------------------------------------------------
; PlayHintSound - Play notification sound when hint is displayed
; Input:  None
; Output: None
; Destroys: AX, BX
; ----------------------------------------------------------------------------
PlayHintSound PROC
    PUSH AX
    PUSH BX
    
    ; Play two quick beeps
    MOV AX, FREQ_HINT           ; 1000 Hz
    MOV BX, DUR_SHORT           ; 50 ms
    CALL PlayBeep
    
    ; Short pause
    MOV BX, 30
    CALL DelayMS
    
    ; Second beep
    MOV AX, FREQ_HINT
    MOV BX, DUR_SHORT
    CALL PlayBeep
    
    POP BX
    POP AX
    RET
PlayHintSound ENDP

; ----------------------------------------------------------------------------
; ToggleSound - Toggle sound on/off
; Input:  None
; Output: ConfigSound toggled
; Destroys: AL
; ----------------------------------------------------------------------------
ToggleSound PROC
    PUSH AX
    
    ; Toggle sound enabled flag
    MOV AL, ConfigSound
    XOR AL, 1                   ; Flip bit 0
    MOV ConfigSound, AL
    
    POP AX
    RET
ToggleSound ENDP

; ----------------------------------------------------------------------------
; EnableSound - Enable sound effects
; Input:  None
; Output: ConfigSound set to 1
; Destroys: None
; ----------------------------------------------------------------------------
EnableSound PROC
    PUSH AX
    
    MOV ConfigSound, 1
    
    POP AX
    RET
EnableSound ENDP

; ----------------------------------------------------------------------------
; DisableSound - Disable sound effects (mute)
; Input:  None
; Output: ConfigSound set to 0
; Destroys: None
; ----------------------------------------------------------------------------
DisableSound PROC
    PUSH AX
    
    MOV ConfigSound, 0
    
    POP AX
    RET
DisableSound ENDP

; ============================================================================
; LOGGING AND DEBUG SYSTEM
; ============================================================================

; ----------------------------------------------------------------------------
; InitializeLog - Initialize/clear the debug log data structure
; Input:  None
; Output: Logger structure cleared
; Destroys: None
; ----------------------------------------------------------------------------
InitializeLog PROC
    PUSH AX
    
    ; Clear all fields in Logger structure
    MOV Logger.AlgorithmUsed, 0
    MOV Logger.NodesExplored, 0
    MOV Logger.PathLength, 0
    MOV WORD PTR Logger.TimeElapsed, 0
    MOV WORD PTR Logger.TimeElapsed+2, 0
    MOV Logger.PlayerSteps, 0
    MOV Logger.HintsUsed, 0
    
    POP AX
    RET
InitializeLog ENDP

; ----------------------------------------------------------------------------
; LogEvent - Record an event to the debug log
; Input:  AL = event type
;         0 = Algorithm started
;         1 = Node explored
;         2 = Path found
;         3 = Player moved
;         4 = Hint requested
; Output: Logger updated based on event type
; Destroys: None
; ----------------------------------------------------------------------------
LogEvent PROC
    PUSH AX
    PUSH BX
    
    ; Check event type
    CMP AL, 0
    JE LogEvent_AlgoStart
    CMP AL, 1
    JE LogEvent_NodeExplored
    CMP AL, 2
    JE LogEvent_PathFound
    CMP AL, 3
    JE LogEvent_PlayerMove
    CMP AL, 4
    JE LogEvent_HintRequest
    JMP LogEvent_Done
    
LogEvent_AlgoStart:
    ; Algorithm started - store algorithm type from SelectedAlgo
    MOV AL, SelectedAlgo
    MOV Logger.AlgorithmUsed, AL
    ; Reset nodes explored counter
    MOV Logger.NodesExplored, 0
    JMP LogEvent_Done
    
LogEvent_NodeExplored:
    ; Increment nodes explored counter
    INC Logger.NodesExplored
    JMP LogEvent_Done
    
LogEvent_PathFound:
    ; Path found - path length should be set separately via UpdateMetrics
    JMP LogEvent_Done
    
LogEvent_PlayerMove:
    ; Increment player steps counter
    INC Logger.PlayerSteps
    JMP LogEvent_Done
    
LogEvent_HintRequest:
    ; Increment hints used counter
    INC Logger.HintsUsed
    JMP LogEvent_Done
    
LogEvent_Done:
    POP BX
    POP AX
    RET
LogEvent ENDP

; ----------------------------------------------------------------------------
; UpdateMetrics - Update real-time statistics in the debug log
; Input:  AL = metric type
;         0 = Update nodes explored (BX = count)
;         1 = Update path length (BX = length)
;         2 = Update player steps (BX = steps)
;         3 = Update hints used (BL = hints)
;         4 = Update time elapsed (CX:DX = ticks)
; Output: Logger updated with specified metric
; Destroys: None
; ----------------------------------------------------------------------------
UpdateMetrics PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Check metric type
    CMP AL, 0
    JE UpdateMetrics_Nodes
    CMP AL, 1
    JE UpdateMetrics_PathLen
    CMP AL, 2
    JE UpdateMetrics_Steps
    CMP AL, 3
    JE UpdateMetrics_Hints
    CMP AL, 4
    JE UpdateMetrics_Time
    JMP UpdateMetrics_Done
    
UpdateMetrics_Nodes:
    ; Update nodes explored
    MOV Logger.NodesExplored, BX
    JMP UpdateMetrics_Done
    
UpdateMetrics_PathLen:
    ; Update path length
    MOV Logger.PathLength, BX
    JMP UpdateMetrics_Done
    
UpdateMetrics_Steps:
    ; Update player steps
    MOV Logger.PlayerSteps, BX
    JMP UpdateMetrics_Done
    
UpdateMetrics_Hints:
    ; Update hints used
    MOV Logger.HintsUsed, BL
    JMP UpdateMetrics_Done
    
UpdateMetrics_Time:
    ; Update time elapsed (CX:DX = ticks)
    MOV WORD PTR Logger.TimeElapsed, DX
    MOV WORD PTR Logger.TimeElapsed+2, CX
    JMP UpdateMetrics_Done
    
UpdateMetrics_Done:
    POP DX
    POP CX
    POP BX
    POP AX
    RET
UpdateMetrics ENDP

; ----------------------------------------------------------------------------
; StartTimer - Start the game timer
; Input:  None
; Output: StartTime updated with current time
; Destroys: AX, CX, DX
; ----------------------------------------------------------------------------
StartTimer PROC
    PUSH AX
    PUSH CX
    PUSH DX
    
    ; Get current time from BIOS
    MOV AH, 00h
    INT 1Ah                     ; CX:DX = tick count
    
    ; Store start time
    MOV WORD PTR StartTime, DX
    MOV WORD PTR StartTime+2, CX
    
    POP DX
    POP CX
    POP AX
    RET
StartTimer ENDP

; ----------------------------------------------------------------------------
; CalculateElapsedTicks - Calculate elapsed ticks for logging
; Input:  None (uses StartTime and EndTime)
; Output: CX:DX = elapsed ticks
; Destroys: AX
; ----------------------------------------------------------------------------
CalculateElapsedTicks PROC
    PUSH AX
    
    ; Calculate elapsed ticks
    ; Ticks = EndTime - StartTime
    MOV DX, WORD PTR EndTime
    MOV CX, WORD PTR EndTime+2
    SUB DX, WORD PTR StartTime
    SBB CX, WORD PTR StartTime+2
    
    POP AX
    RET
CalculateElapsedTicks ENDP

; ----------------------------------------------------------------------------
; DisplayDebugInfo - Display debug information on screen
; Input:  None (reads from Logger structure)
; Output: Debug info displayed on screen
; Destroys: AX, BX, CX, DX, SI
; ----------------------------------------------------------------------------
DisplayDebugInfo PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    
    ; Only display if debug mode is enabled
    CMP DebugMode, 0
    JE DisplayDebug_Done
    
    ; Display debug panel at bottom of screen (row 22-24)
    ; Clear debug area first
    MOV DH, 22                  ; Row 22
    MOV DL, 0                   ; Column 0
    LEA SI, DebugHeader
    MOV BL, 0Fh                 ; White on black
    CALL WriteString
    
    ; Display algorithm used
    MOV DH, 23                  ; Row 23
    MOV DL, 0                   ; Column 0
    LEA SI, DebugAlgoLabel
    MOV BL, 0Eh                 ; Yellow
    CALL WriteString
    
    ; Display algorithm name
    MOV AL, Logger.AlgorithmUsed
    CMP AL, ALGO_DFS
    JE DisplayDebug_DFS
    CMP AL, ALGO_BFS
    JE DisplayDebug_BFS
    CMP AL, ALGO_ASTAR
    JE DisplayDebug_AStar
    LEA SI, DebugAlgoNone
    JMP DisplayDebug_ShowAlgo
    
DisplayDebug_DFS:
    LEA SI, DebugAlgoDFS
    JMP DisplayDebug_ShowAlgo
    
DisplayDebug_BFS:
    LEA SI, DebugAlgoBFS
    JMP DisplayDebug_ShowAlgo
    
DisplayDebug_AStar:
    LEA SI, DebugAlgoAStar
    
DisplayDebug_ShowAlgo:
    MOV DL, 11                  ; Column after label
    CALL WriteString
    
    ; Display nodes explored
    MOV DL, 20                  ; Column 20
    LEA SI, DebugNodesLabel
    CALL WriteString
    
    MOV DL, 35                  ; Column after label
    MOV AX, Logger.NodesExplored
    CALL DisplayNumber
    
    ; Display path length
    MOV DL, 45                  ; Column 45
    LEA SI, DebugPathLabel
    CALL WriteString
    
    MOV DL, 57                  ; Column after label
    MOV AX, Logger.PathLength
    CALL DisplayNumber
    
    ; Display player stats (row 24)
    MOV DH, 24                  ; Row 24
    MOV DL, 0                   ; Column 0
    LEA SI, DebugStepsLabel
    CALL WriteString
    
    MOV DL, 13                  ; Column after label
    MOV AX, Logger.PlayerSteps
    CALL DisplayNumber
    
    ; Display hints used
    MOV DL, 20                  ; Column 20
    LEA SI, DebugHintsLabel
    CALL WriteString
    
    MOV DL, 28                  ; Column after label
    MOV AL, Logger.HintsUsed
    MOV AH, 0
    CALL DisplayNumber
    
    ; Display elapsed time
    MOV DL, 35                  ; Column 35
    LEA SI, DebugTimeLabel
    CALL WriteString
    
    MOV DL, 42                  ; Column after label
    ; Calculate elapsed time in seconds
    CALL CalculateElapsedTime   ; AX = seconds
    CALL DisplayNumber
    
    ; Display queue/stack size (if available)
    MOV DL, 50                  ; Column 50
    LEA SI, DebugQueueLabel
    CALL WriteString
    
    MOV DL, 62                  ; Column after label
    ; Display stack pointer or queue size based on algorithm
    MOV AL, Logger.AlgorithmUsed
    CMP AL, ALGO_DFS
    JE DisplayDebug_ShowStack
    CMP AL, ALGO_BFS
    JE DisplayDebug_ShowQueue
    MOV AX, 0
    JMP DisplayDebug_ShowQueueSize
    
DisplayDebug_ShowStack:
    MOV AX, StackPtr
    SHR AX, 1                   ; Divide by 2 (each entry is 2 bytes)
    JMP DisplayDebug_ShowQueueSize
    
DisplayDebug_ShowQueue:
    ; Calculate queue size
    MOV AX, QueueTail
    SUB AX, QueueHead
    CMP AX, 0
    JGE DisplayDebug_ShowQueueSize
    ADD AX, BFS_QUEUE_SIZE      ; Handle wrap-around
    
DisplayDebug_ShowQueueSize:
    CALL DisplayNumber
    
DisplayDebug_Done:
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
DisplayDebugInfo ENDP

; ----------------------------------------------------------------------------
; ToggleDebugMode - Toggle debug display mode on/off
; Input:  None
; Output: DebugMode toggled
; Destroys: AL
; ----------------------------------------------------------------------------
ToggleDebugMode PROC
    PUSH AX
    
    ; Toggle debug mode flag
    MOV AL, DebugMode
    XOR AL, 1                   ; Flip bit 0
    MOV DebugMode, AL
    
    POP AX
    RET
ToggleDebugMode ENDP

; ----------------------------------------------------------------------------
; Debug Display Strings
; ----------------------------------------------------------------------------
DebugHeader     DB "=== DEBUG INFO ===", 0
DebugAlgoLabel  DB "Algorithm:", 0
DebugAlgoDFS    DB "DFS", 0
DebugAlgoBFS    DB "BFS", 0
DebugAlgoAStar  DB "A*", 0
DebugAlgoNone   DB "None", 0
DebugNodesLabel DB "Nodes:", 0
DebugPathLabel  DB "Path:", 0
DebugStepsLabel DB "Player Steps:", 0
DebugHintsLabel DB "Hints:", 0
DebugTimeLabel  DB "Time:", 0
DebugQueueLabel DB "Queue/Stack:", 0

; ============================================================================
; ERROR HANDLING FRAMEWORK
; ============================================================================

; ----------------------------------------------------------------------------
; Error Message Strings
; ----------------------------------------------------------------------------
ErrMsgNone          DB "No error", 0
ErrMsgMemory        DB "ERROR: Memory allocation failed", 0
ErrMsgInvalidSize   DB "ERROR: Invalid maze size (must be 10-20)", 0
ErrMsgNoSolution    DB "ERROR: No solution found", 0
ErrMsgStackOverflow DB "ERROR: Stack overflow detected", 0
ErrMsgKeyboard      DB "ERROR: Keyboard input failed", 0
ErrMsgQueueFull     DB "ERROR: Queue is full", 0
ErrMsgQueueEmpty    DB "ERROR: Queue is empty", 0
ErrMsgInvalidInput  DB "ERROR: Invalid input", 0
ErrMsgBounds        DB "ERROR: Array bounds exceeded", 0
ErrMsgIterLimit     DB "ERROR: Iteration limit exceeded", 0

; Error message lookup table
ErrorMessages DW OFFSET ErrMsgNone
              DW OFFSET ErrMsgMemory
              DW OFFSET ErrMsgInvalidSize
              DW OFFSET ErrMsgNoSolution
              DW OFFSET ErrMsgStackOverflow
              DW OFFSET ErrMsgKeyboard
              DW OFFSET ErrMsgQueueFull
              DW OFFSET ErrMsgQueueEmpty
              DW OFFSET ErrMsgInvalidInput
              DW OFFSET ErrMsgBounds
              DW OFFSET ErrMsgIterLimit

; Additional error codes
ERR_QUEUE_FULL      EQU 6
ERR_QUEUE_EMPTY     EQU 7
ERR_INVALID_INPUT   EQU 8
ERR_BOUNDS          EQU 9
ERR_ITER_LIMIT      EQU 10

; ----------------------------------------------------------------------------
; DisplayErrorMessage - Display user-friendly error message
; Input:  AL = error code
; Output: Error message displayed on screen
; Destroys: AX, BX, DX, SI
; ----------------------------------------------------------------------------
DisplayErrorMessage PROC
    PUSH AX
    PUSH BX
    PUSH DX
    PUSH SI
    
    ; Validate error code range
    CMP AL, 10
    JA DispErr_Invalid
    
    ; Calculate offset in error message table
    MOV BL, AL
    MOV BH, 0
    SHL BX, 1                   ; Multiply by 2 (word size)
    LEA SI, ErrorMessages
    ADD SI, BX
    MOV SI, [SI]                ; SI = pointer to error message string
    
    ; Display error message at row 23 (near bottom of screen)
    MOV DH, 23                  ; Row 23
    MOV DL, 2                   ; Column 2
    MOV BL, 0Ch                 ; Red text on black background
    CALL WriteString
    
    ; Wait for keypress
    MOV AH, 00h
    INT 16h
    
    JMP DispErr_Exit
    
DispErr_Invalid:
    ; Display generic error message
    LEA SI, ErrMsgNone
    MOV DH, 23
    MOV DL, 2
    MOV BL, 0Ch
    CALL WriteString
    
DispErr_Exit:
    POP SI
    POP DX
    POP BX
    POP AX
    RET
DisplayErrorMessage ENDP

; ----------------------------------------------------------------------------
; LogError - Log error details to debug log
; Input:  AL = error code
; Output: Error logged to debug system
; Destroys: None
; ----------------------------------------------------------------------------
LogError PROC
    PUSH AX
    
    ; Store error code in LastError
    MOV LastError, AL
    
    ; TODO: Could extend this to write to a log file or buffer
    ; For now, just store in LastError variable
    
    POP AX
    RET
LogError ENDP

; ----------------------------------------------------------------------------
; CleanupResources - Cleanup resources before exit
; Input:  None
; Output: All resources cleaned up
; Destroys: AX, CX, DI, ES
; ----------------------------------------------------------------------------
CleanupResources PROC
    PUSH AX
    PUSH CX
    PUSH DI
    PUSH ES
    
    ; Clear all buffers
    MOV AX, DS
    MOV ES, AX
    
    ; Clear video buffer
    LEA DI, VideoBuffer
    MOV CX, VIDEO_BUFFER_SIZE
    XOR AL, AL
    REP STOSB
    
    ; Clear DFS stack
    LEA DI, DFSStack
    MOV CX, DFS_STACK_SIZE
    XOR AL, AL
    REP STOSB
    
    ; Clear BFS queue
    LEA DI, BFSQueue
    MOV CX, BFS_QUEUE_SIZE
    XOR AL, AL
    REP STOSB
    
    ; Clear visited bits
    LEA DI, VisitedBits
    MOV CX, VISITED_BITS_SIZE
    XOR AL, AL
    REP STOSB
    
    ; Reset stack and queue pointers
    MOV StackPtr, 0
    MOV QueueHead, 0
    MOV QueueTail, 0
    MOV GenStackPtr, 0
    
    ; Clear screen
    CALL ClearScreen
    
    POP ES
    POP DI
    POP CX
    POP AX
    RET
CleanupResources ENDP

; ----------------------------------------------------------------------------
; HandleError - Main error handling procedure
; Input:  AL = error code
; Output: Error handled, program exits gracefully
; Destroys: All registers (program exits)
; ----------------------------------------------------------------------------
HandleError PROC
    ; Log the error
    CALL LogError
    
    ; Display error message to user
    CALL DisplayErrorMessage
    
    ; Cleanup resources
    CALL CleanupResources
    
    ; Exit to DOS with error code
    MOV AH, 4Ch
    MOV AL, LastError           ; Return error code to DOS
    INT 21h
    
    ; Should never reach here
    RET
HandleError ENDP

; ============================================================================
; INPUT VALIDATION
; ============================================================================

; ----------------------------------------------------------------------------
; ValidateInput - Validate menu selection input
; Input:  AL = input value to validate
;         AH = minimum valid value
;         BL = maximum valid value
; Output: CF = 0 if valid, CF = 1 if invalid (LastError set)
; Destroys: None
; ----------------------------------------------------------------------------
ValidateInput PROC
    PUSH AX
    PUSH BX
    
    ; Check if input >= minimum
    CMP AL, AH
    JB ValidInput_Invalid
    
    ; Check if input <= maximum
    CMP AL, BL
    JA ValidInput_Invalid
    
    ; Valid input
    MOV LastError, ERR_NONE
    CLC
    JMP ValidInput_Exit
    
ValidInput_Invalid:
    MOV LastError, ERR_INVALID_INPUT
    STC
    
ValidInput_Exit:
    POP BX
    POP AX
    RET
ValidateInput ENDP

; ----------------------------------------------------------------------------
; ValidateAlgorithmSelection - Validate algorithm selection (0-2)
; Input:  AL = algorithm selection
; Output: CF = 0 if valid, CF = 1 if invalid
; Destroys: None
; ----------------------------------------------------------------------------
ValidateAlgorithmSelection PROC
    PUSH AX
    PUSH BX
    
    ; Check range 0-2
    MOV AH, 0                   ; Minimum = 0
    MOV BL, 2                   ; Maximum = 2
    CALL ValidateInput
    
    POP BX
    POP AX
    RET
ValidateAlgorithmSelection ENDP

; ----------------------------------------------------------------------------
; ValidateKeyPress - Check if key press is valid for current game state
; Input:  AL = key code
;         AH = game state
; Output: CF = 0 if valid, CF = 1 if invalid (key should be ignored)
; Destroys: None
; ----------------------------------------------------------------------------
ValidateKeyPress PROC
    PUSH AX
    PUSH BX
    
    ; Check for universal keys (always valid)
    CMP AL, KEY_ESC
    JE ValidKey_Valid
    CMP AL, KEY_DEBUG
    JE ValidKey_Valid
    CMP AL, KEY_M
    JE ValidKey_Valid
    
    ; Check state-specific keys
    CMP AH, STATE_MENU
    JE ValidKey_Menu
    CMP AH, STATE_PLAYING
    JE ValidKey_Playing
    CMP AH, STATE_AI_SOLVE
    JE ValidKey_AISolve
    
    ; Unknown state - reject
    JMP ValidKey_Invalid
    
ValidKey_Menu:
    ; In menu, accept number keys and enter
    CMP AL, '0'
    JB ValidKey_Invalid
    CMP AL, '9'
    JA ValidKey_Invalid
    JMP ValidKey_Valid
    
ValidKey_Playing:
    ; In playing mode, accept movement keys, hint, space, restart
    CMP AL, KEY_UP
    JE ValidKey_Valid
    CMP AL, KEY_DOWN
    JE ValidKey_Valid
    CMP AL, KEY_LEFT
    JE ValidKey_Valid
    CMP AL, KEY_RIGHT
    JE ValidKey_Valid
    CMP AL, KEY_W
    JE ValidKey_Valid
    CMP AL, KEY_A
    JE ValidKey_Valid
    CMP AL, KEY_S
    JE ValidKey_Valid
    CMP AL, KEY_D
    JE ValidKey_Valid
    CMP AL, KEY_H
    JE ValidKey_Valid
    CMP AL, KEY_SPACE
    JE ValidKey_Valid
    CMP AL, KEY_R
    JE ValidKey_Valid
    JMP ValidKey_Invalid
    
ValidKey_AISolve:
    ; In AI solve mode, accept space (to stop), restart
    CMP AL, KEY_SPACE
    JE ValidKey_Valid
    CMP AL, KEY_R
    JE ValidKey_Valid
    JMP ValidKey_Invalid
    
ValidKey_Valid:
    CLC
    JMP ValidKey_Exit
    
ValidKey_Invalid:
    STC
    
ValidKey_Exit:
    POP BX
    POP AX
    RET
ValidateKeyPress ENDP

; ----------------------------------------------------------------------------
; ValidateMazeSizeBounds - Check maze size before generation
; Input:  AL = width, AH = height
; Output: CF = 0 if valid, CF = 1 if invalid
; Destroys: None
; Note: This is a wrapper around ValidateMazeSize for consistency
; ----------------------------------------------------------------------------
ValidateMazeSizeBounds PROC
    CALL ValidateMazeSize
    RET
ValidateMazeSizeBounds ENDP

; ============================================================================
; RUNTIME SAFETY CHECKS
; ============================================================================

; ----------------------------------------------------------------------------
; SafePushStack - Push to DFS stack with overflow detection
; Input:  AL = X coordinate, AH = Y coordinate
; Output: CF = 0 on success, CF = 1 on overflow
; Destroys: BX
; ----------------------------------------------------------------------------
SafePushStack PROC
    PUSH AX
    PUSH BX
    
    ; Check for overflow
    MOV BX, StackPtr
    CMP BX, DFS_STACK_SIZE - 2  ; Need room for 2 bytes
    JAE SafePush_Overflow
    
    ; Push X coordinate
    LEA BX, DFSStack
    ADD BX, StackPtr
    MOV [BX], AL
    INC StackPtr
    
    ; Push Y coordinate
    LEA BX, DFSStack
    ADD BX, StackPtr
    MOV [BX], AH
    INC StackPtr
    
    ; Success
    CLC
    JMP SafePush_Exit
    
SafePush_Overflow:
    MOV LastError, ERR_STACK_OVERFLOW
    STC
    
SafePush_Exit:
    POP BX
    POP AX
    RET
SafePushStack ENDP

; ----------------------------------------------------------------------------
; SafePopStack - Pop from DFS stack with empty detection
; Input:  None
; Output: AL = X coordinate, AH = Y coordinate, CF = 0 on success, CF = 1 if empty
; Destroys: BX
; ----------------------------------------------------------------------------
SafePopStack PROC
    PUSH BX
    
    ; Check if stack is empty
    CMP StackPtr, 0
    JE SafePop_Empty
    
    ; Pop Y coordinate
    DEC StackPtr
    LEA BX, DFSStack
    ADD BX, StackPtr
    MOV AH, [BX]
    
    ; Pop X coordinate
    DEC StackPtr
    LEA BX, DFSStack
    ADD BX, StackPtr
    MOV AL, [BX]
    
    ; Success
    CLC
    JMP SafePop_Exit
    
SafePop_Empty:
    MOV LastError, ERR_STACK_OVERFLOW  ; Reuse error code for underflow
    STC
    
SafePop_Exit:
    POP BX
    RET
SafePopStack ENDP

; ----------------------------------------------------------------------------
; SafeEnqueue - Add to BFS queue with full detection
; Input:  AL = X coordinate, AH = Y coordinate
; Output: CF = 0 on success, CF = 1 if full
; Destroys: BX, CX
; ----------------------------------------------------------------------------
SafeEnqueue PROC
    PUSH AX
    PUSH BX
    PUSH CX
    
    ; Calculate next tail position
    MOV BX, QueueTail
    ADD BX, 2                   ; Each entry is 2 bytes
    CMP BX, BFS_QUEUE_SIZE
    JB SafeEnq_NoWrap
    XOR BX, BX                  ; Wrap around to 0
    
SafeEnq_NoWrap:
    ; Check if queue is full (tail+1 == head)
    CMP BX, QueueHead
    JE SafeEnq_Full
    
    ; Add to queue at current tail
    LEA CX, BFSQueue
    ADD CX, QueueTail
    MOV [CX], AL                ; Store X
    INC CX
    MOV [CX], AH                ; Store Y
    
    ; Update tail pointer
    MOV QueueTail, BX
    
    ; Success
    CLC
    JMP SafeEnq_Exit
    
SafeEnq_Full:
    MOV LastError, ERR_QUEUE_FULL
    STC
    
SafeEnq_Exit:
    POP CX
    POP BX
    POP AX
    RET
SafeEnqueue ENDP

; ----------------------------------------------------------------------------
; SafeDequeue - Remove from BFS queue with empty detection
; Input:  None
; Output: AL = X coordinate, AH = Y coordinate, CF = 0 on success, CF = 1 if empty
; Destroys: BX, CX
; ----------------------------------------------------------------------------
SafeDequeue PROC
    PUSH BX
    PUSH CX
    
    ; Check if queue is empty (head == tail)
    MOV BX, QueueHead
    CMP BX, QueueTail
    JE SafeDeq_Empty
    
    ; Get item from queue at head
    LEA CX, BFSQueue
    ADD CX, QueueHead
    MOV AL, [CX]                ; Get X
    INC CX
    MOV AH, [CX]                ; Get Y
    
    ; Update head pointer
    ADD BX, 2                   ; Each entry is 2 bytes
    CMP BX, BFS_QUEUE_SIZE
    JB SafeDeq_NoWrap
    XOR BX, BX                  ; Wrap around to 0
    
SafeDeq_NoWrap:
    MOV QueueHead, BX
    
    ; Success
    CLC
    JMP SafeDeq_Exit
    
SafeDeq_Empty:
    MOV LastError, ERR_QUEUE_EMPTY
    STC
    
SafeDeq_Exit:
    POP CX
    POP BX
    RET
SafeDequeue ENDP

; ----------------------------------------------------------------------------
; CheckArrayBounds - Verify array access is within bounds
; Input:  AX = index to check
;         BX = array size (maximum valid index + 1)
; Output: CF = 0 if valid, CF = 1 if out of bounds
; Destroys: None
; ----------------------------------------------------------------------------
CheckArrayBounds PROC
    PUSH AX
    PUSH BX
    
    ; Check if index < array size
    CMP AX, BX
    JAE CheckBounds_Invalid
    
    ; Valid
    CLC
    JMP CheckBounds_Exit
    
CheckBounds_Invalid:
    MOV LastError, ERR_BOUNDS
    STC
    
CheckBounds_Exit:
    POP BX
    POP AX
    RET
CheckArrayBounds ENDP

; ----------------------------------------------------------------------------
; CheckIterationLimit - Prevent infinite loops by checking iteration count
; Input:  CX = current iteration count
;         DX = maximum allowed iterations
; Output: CF = 0 if within limit, CF = 1 if limit exceeded
; Destroys: None
; ----------------------------------------------------------------------------
CheckIterationLimit PROC
    PUSH CX
    PUSH DX
    
    ; Check if current < maximum
    CMP CX, DX
    JAE CheckIter_Exceeded
    
    ; Within limit
    CLC
    JMP CheckIter_Exit
    
CheckIter_Exceeded:
    MOV LastError, ERR_ITER_LIMIT
    STC
    
CheckIter_Exit:
    POP DX
    POP CX
    RET
CheckIterationLimit ENDP

; ----------------------------------------------------------------------------
; ValidateCoordinates - Check if coordinates are within maze bounds
; Input:  AL = X coordinate, AH = Y coordinate
; Output: CF = 0 if valid, CF = 1 if out of bounds
; Destroys: None
; ----------------------------------------------------------------------------
ValidateCoordinates PROC
    PUSH AX
    
    ; Check X coordinate
    CMP AL, CurrentMaze.Width
    JAE ValidCoord_Invalid
    
    ; Check Y coordinate
    CMP AH, CurrentMaze.Height
    JAE ValidCoord_Invalid
    
    ; Valid
    CLC
    JMP ValidCoord_Exit
    
ValidCoord_Invalid:
    MOV LastError, ERR_BOUNDS
    STC
    
ValidCoord_Exit:
    POP AX
    RET
ValidateCoordinates ENDP

; ----------------------------------------------------------------------------
; CheckMemoryAllocation - Verify memory allocation success (placeholder)
; Input:  BX = pointer to allocated memory (0 if failed)
; Output: CF = 0 if successful, CF = 1 if failed
; Destroys: None
; Note: In this static allocation model, this is mostly a placeholder
;       for future dynamic allocation scenarios
; ----------------------------------------------------------------------------
CheckMemoryAllocation PROC
    PUSH BX
    
    ; Check if pointer is null
    CMP BX, 0
    JE CheckMem_Failed
    
    ; Success
    CLC
    JMP CheckMem_Exit
    
CheckMem_Failed:
    MOV LastError, ERR_MEMORY
    STC
    
CheckMem_Exit:
    POP BX
    RET
CheckMemoryAllocation ENDP

; ============================================================================
; STUB PROCEDURES FOR MISSING MODULES
; ============================================================================
; Note: These are minimal stubs to allow the main game loop to function.
; Full implementations should be added from the respective implementation tasks.

; ----------------------------------------------------------------------------
; GetPlayerInput - Stub for keyboard input (Task 5.1)
; Input:  None
; Output: AL = key code, ZF = 1 if no key, ZF = 0 if key pressed
; Destroys: AH
; ----------------------------------------------------------------------------
GetPlayerInput PROC
    PUSH BX
    
    ; Check for keystroke (non-blocking)
    MOV AH, 01h
    INT 16h                     ; ZF = 1 if no key
    JNZ GetInput_KeyAvail
    
    ; No key available
    XOR AL, AL
    JMP GetInput_Exit
    
GetInput_KeyAvail:
    ; Read the keystroke
    MOV AH, 00h
    INT 16h                     ; AL = ASCII code
    
    ; Clear ZF to indicate key was pressed
    OR AL, AL
    
GetInput_Exit:
    POP BX
    RET
GetPlayerInput ENDP

; ----------------------------------------------------------------------------
; ProcessInput - Stub for input processing (Task 5.1)
; Input:  AL = key code
; Output: BL = action type, CL = direction (if move action)
; Destroys: AH
; ----------------------------------------------------------------------------
ProcessInput PROC
    PUSH AX
    
    ; Check for ESC
    CMP AL, KEY_ESC
    JE ProcInput_Exit
    
    ; Check for R (restart)
    CMP AL, KEY_R
    JE ProcInput_Restart
    CMP AL, 72h                 ; lowercase r
    JE ProcInput_Restart
    
    ; Check for H (hint)
    CMP AL, KEY_H
    JE ProcInput_Hint
    
    ; Check for Space (toggle AI)
    CMP AL, KEY_SPACE
    JE ProcInput_ToggleAI
    
    ; Check for M (mute)
    CMP AL, KEY_M
    JE ProcInput_Mute
    CMP AL, 6Dh                 ; lowercase m
    JE ProcInput_Mute
    
    ; Check for arrow keys and WASD
    CMP AL, KEY_UP
    JE ProcInput_Up
    CMP AL, KEY_DOWN
    JE ProcInput_Down
    CMP AL, KEY_LEFT
    JE ProcInput_Left
    CMP AL, KEY_RIGHT
    JE ProcInput_Right
    
    CMP AL, KEY_W
    JE ProcInput_Up
    CMP AL, 77h                 ; lowercase w
    JE ProcInput_Up
    
    CMP AL, KEY_S
    JE ProcInput_Down
    CMP AL, 73h                 ; lowercase s
    JE ProcInput_Down
    
    CMP AL, KEY_A
    JE ProcInput_Left
    CMP AL, 61h                 ; lowercase a
    JE ProcInput_Left
    
    CMP AL, KEY_D
    JE ProcInput_Right
    CMP AL, 64h                 ; lowercase d
    JE ProcInput_Right
    
    ; No recognized action
    MOV BL, 0
    JMP ProcInput_Done
    
ProcInput_Up:
    MOV BL, 1                   ; Move action
    MOV CL, DIR_UP
    JMP ProcInput_Done
    
ProcInput_Down:
    MOV BL, 1
    MOV CL, DIR_DOWN
    JMP ProcInput_Done
    
ProcInput_Left:
    MOV BL, 1
    MOV CL, DIR_LEFT
    JMP ProcInput_Done
    
ProcInput_Right:
    MOV BL, 1
    MOV CL, DIR_RIGHT
    JMP ProcInput_Done
    
ProcInput_Hint:
    MOV BL, 2
    JMP ProcInput_Done
    
ProcInput_ToggleAI:
    MOV BL, 3
    JMP ProcInput_Done
    
ProcInput_Exit:
    MOV BL, 4
    JMP ProcInput_Done
    
ProcInput_Restart:
    MOV BL, 5
    JMP ProcInput_Done
    
ProcInput_Mute:
    MOV BL, 7
    JMP ProcInput_Done
    
ProcInput_Done:
    POP AX
    RET
ProcessInput ENDP

; ----------------------------------------------------------------------------
; MovePlayer - Stub for player movement (Task 5.2)
; Input:  AL = direction (0=up, 1=down, 2=left, 3=right)
; Output: CF = 0 if moved, CF = 1 if blocked
; Destroys: BX, DX
; ----------------------------------------------------------------------------
MovePlayer PROC
    PUSH AX
    PUSH BX
    PUSH DX
    
    ; Get current player position
    MOV BL, Player.PosX
    MOV BH, Player.PosY
    
    ; Calculate new position based on direction
    CMP AL, DIR_UP
    JE MovePlayer_Up
    CMP AL, DIR_DOWN
    JE MovePlayer_Down
    CMP AL, DIR_LEFT
    JE MovePlayer_Left
    CMP AL, DIR_RIGHT
    JE MovePlayer_Right
    
    ; Invalid direction
    STC
    JMP MovePlayer_Exit
    
MovePlayer_Up:
    CMP BH, 0
    JE MovePlayer_Blocked
    DEC BH
    JMP MovePlayer_CheckWall
    
MovePlayer_Down:
    MOV AL, BH
    INC AL
    CMP AL, CurrentMaze.Height
    JAE MovePlayer_Blocked
    INC BH
    JMP MovePlayer_CheckWall
    
MovePlayer_Left:
    CMP BL, 0
    JE MovePlayer_Blocked
    DEC BL
    JMP MovePlayer_CheckWall
    
MovePlayer_Right:
    MOV AL, BL
    INC AL
    CMP AL, CurrentMaze.Width
    JAE MovePlayer_Blocked
    INC BL
    JMP MovePlayer_CheckWall
    
MovePlayer_CheckWall:
    ; Check if there's a wall (simplified - should check actual walls)
    ; For now, just update position
    MOV Player.PosX, BL
    MOV Player.PosY, BH
    INC Player.Steps
    
    ; Play move sound if available
    CMP ConfigSound, 0
    JE MovePlayer_Success
    CALL PlayMoveSound
    
MovePlayer_Success:
    CLC
    JMP MovePlayer_Exit
    
MovePlayer_Blocked:
    ; Play collision sound if available
    CMP ConfigSound, 0
    JE MovePlayer_BlockedNoSound
    CALL PlayCollisionSound
    
MovePlayer_BlockedNoSound:
    STC
    
MovePlayer_Exit:
    POP DX
    POP BX
    POP AX
    RET
MovePlayer ENDP

; ----------------------------------------------------------------------------
; CheckGoalReached - Stub for goal detection (Task 5.3)
; Input:  None
; Output: ZF = 1 if at goal, ZF = 0 if not at goal
; Destroys: AL, AH
; ----------------------------------------------------------------------------
CheckGoalReached PROC
    PUSH AX
    
    MOV AL, Player.PosX
    MOV AH, Player.PosY
    
    CMP AL, CurrentMaze.GoalX
    JNE CheckGoal_NotReached
    CMP AH, CurrentMaze.GoalY
    JNE CheckGoal_NotReached
    
    ; At goal - set ZF
    XOR AL, AL
    JMP CheckGoal_Exit
    
CheckGoal_NotReached:
    ; Not at goal - clear ZF
    OR AL, 1
    
CheckGoal_Exit:
    POP AX
    RET
CheckGoalReached ENDP

; ----------------------------------------------------------------------------
; DisplayWinMessage - Stub for win screen (Task 5.3)
; Input:  None
; Output: None
; Destroys: AX, BX, DX, SI
; ----------------------------------------------------------------------------
DisplayWinMessage PROC
    PUSH AX
    PUSH BX
    PUSH DX
    PUSH SI
    
    ; Play win melody if sound enabled
    CMP ConfigSound, 0
    JE DispWin_NoSound
    CALL PlayWinMelody
    
DispWin_NoSound:
    ; Display win message
    MOV DH, 10
    MOV DL, 20
    LEA SI, WinMessage
    MOV BL, 0Eh                 ; Yellow
    CALL WriteString
    
    ; Display steps
    MOV DH, 12
    MOV DL, 20
    LEA SI, StepsMessage
    MOV BL, 07h
    CALL WriteString
    
    POP SI
    POP DX
    POP BX
    POP AX
    RET
DisplayWinMessage ENDP

WinMessage      DB "CONGRATULATIONS! You solved the maze!", 0
StepsMessage    DB "Press R to restart or ESC to exit", 0

; ----------------------------------------------------------------------------
; GetHint - Stub for hint system (Task 10.4)
; Input:  None
; Output: None
; Destroys: AX
; ----------------------------------------------------------------------------
GetHint PROC
    PUSH AX
    
    ; Increment hint counter
    INC Player.Hints
    
    ; Play hint sound if enabled
    CMP ConfigSound, 0
    JE GetHint_NoSound
    CALL PlayHintSound
    
GetHint_NoSound:
    ; Display hint message (stub)
    MOV AL, 0                   ; Message ID 0
    CALL VoiceOutput
    
    POP AX
    RET
GetHint ENDP

; ----------------------------------------------------------------------------
; VoiceOutput - Stub for voice assistant (Task 10.1)
; Input:  AL = message ID
; Output: None
; Destroys: None
; ----------------------------------------------------------------------------
VoiceOutput PROC
    ; Stub - does nothing for now
    RET
VoiceOutput ENDP

; ----------------------------------------------------------------------------
; AnalyzePlayerContext - Stub for context analysis (Task 10.2)
; Input:  None
; Output: AL = message ID (0FFh = no message)
; Destroys: None
; ----------------------------------------------------------------------------
AnalyzePlayerContext PROC
    MOV AL, 0FFh                ; No message
    RET
AnalyzePlayerContext ENDP

; ----------------------------------------------------------------------------
; DFS_Solve - Stub for DFS algorithm (Task 6.2)
; Input:  AL = start X, AH = start Y, DL = goal X, DH = goal Y
; Output: CF = 0 if solution found, CF = 1 if no solution
; Destroys: BX, CX
; ----------------------------------------------------------------------------
DFS_Solve PROC
    ; Stub - always fails
    STC
    RET
DFS_Solve ENDP

; ----------------------------------------------------------------------------
; BFS_Solve - Stub for BFS algorithm (Task 7.2)
; Input:  AL = start X, AH = start Y, DL = goal X, DH = goal Y
; Output: CF = 0 if solution found, CF = 1 if no solution
; Destroys: BX, CX
; ----------------------------------------------------------------------------
BFS_Solve PROC
    ; Stub - always fails
    STC
    RET
BFS_Solve ENDP

; ----------------------------------------------------------------------------
; AStar_Solve - Stub for A* algorithm (Task 8.3)
; Input:  AL = start X, AH = start Y, DL = goal X, DH = goal Y
; Output: CF = 0 if solution found, CF = 1 if no solution
; Destroys: BX, CX
; ----------------------------------------------------------------------------
AStar_Solve PROC
    ; Stub - always fails
    STC
    RET
AStar_Solve ENDP

; ----------------------------------------------------------------------------
; AnimateDFSPath - Stub for DFS animation (Task 6.3)
; Input:  None
; Output: None
; Destroys: None
; ----------------------------------------------------------------------------
AnimateDFSPath PROC
    RET
AnimateDFSPath ENDP

; ----------------------------------------------------------------------------
; AnimateBFSPath - Stub for BFS animation (Task 7.3)
; Input:  None
; Output: None
; Destroys: None
; ----------------------------------------------------------------------------
AnimateBFSPath PROC
    RET
AnimateBFSPath ENDP

; ----------------------------------------------------------------------------
; AnimateAStarPath - Stub for A* animation (Task 8.4)
; Input:  None
; Output: None
; Destroys: None
; ----------------------------------------------------------------------------
AnimateAStarPath PROC
    RET
AnimateAStarPath ENDP

; ----------------------------------------------------------------------------
; UpdateMessageTimeout - Stub for message timeout (Task 10.1)
; Input:  None
; Output: None
; Destroys: None
; ----------------------------------------------------------------------------
UpdateMessageTimeout PROC
    RET
UpdateMessageTimeout ENDP

; ----------------------------------------------------------------------------
; SetPlayerPosition - Set player position
; Input:  AL = X coordinate, AH = Y coordinate
; Output: None
; Destroys: None
; ----------------------------------------------------------------------------
SetPlayerPosition PROC
    MOV Player.PosX, AL
    MOV Player.PosY, AH
    RET
SetPlayerPosition ENDP

; ----------------------------------------------------------------------------
; ResetPlayerStats - Reset player statistics
; Input:  None
; Output: None
; Destroys: None
; ----------------------------------------------------------------------------
ResetPlayerStats PROC
    MOV Player.Steps, 0
    MOV Player.Hints, 0
    RET
ResetPlayerStats ENDP

; ----------------------------------------------------------------------------
; PlayMoveSound - Stub for move sound (Task 11.1)
; Input:  None
; Output: None
; Destroys: AX, BX
; ----------------------------------------------------------------------------
PlayMoveSound PROC
    PUSH AX
    PUSH BX
    
    ; Simple beep at 800 Hz for 50ms
    MOV AX, 800
    MOV BX, 50
    CALL PlayBeep
    
    POP BX
    POP AX
    RET
PlayMoveSound ENDP

; ----------------------------------------------------------------------------
; PlayCollisionSound - Stub for collision sound (Task 11.1)
; Input:  None
; Output: None
; Destroys: AX, BX
; ----------------------------------------------------------------------------
PlayCollisionSound PROC
    PUSH AX
    PUSH BX
    
    ; Simple beep at 200 Hz for 100ms
    MOV AX, 200
    MOV BX, 100
    CALL PlayBeep
    
    POP BX
    POP AX
    RET
PlayCollisionSound ENDP

; ----------------------------------------------------------------------------
; PlayWinMelody - Stub for win melody (Task 11.1)
; Input:  None
; Output: None
; Destroys: AX, BX
; ----------------------------------------------------------------------------
PlayWinMelody PROC
    PUSH AX
    PUSH BX
    
    ; Three-note melody
    MOV AX, 523                 ; C note
    MOV BX, 100
    CALL PlayBeep
    
    MOV AX, 659                 ; E note
    MOV BX, 100
    CALL PlayBeep
    
    MOV AX, 784                 ; G note
    MOV BX, 200
    CALL PlayBeep
    
    POP BX
    POP AX
    RET
PlayWinMelody ENDP

; ----------------------------------------------------------------------------
; PlayHintSound - Stub for hint sound (Task 11.1)
; Input:  None
; Output: None
; Destroys: AX, BX
; ----------------------------------------------------------------------------
PlayHintSound PROC
    PUSH AX
    PUSH BX
    
    ; Two quick beeps
    MOV AX, 1000
    MOV BX, 50
    CALL PlayBeep
    
    MOV BX, 30
    CALL DelayMS
    
    MOV AX, 1000
    MOV BX, 50
    CALL PlayBeep
    
    POP BX
    POP AX
    RET
PlayHintSound ENDP

; ----------------------------------------------------------------------------
; PlayBeep - Generate a tone using PC Speaker
; Input:  AX = frequency (Hz), BX = duration (ms)
; Output: None
; Destroys: CX, DX
; ----------------------------------------------------------------------------
PlayBeep PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Check if sound is enabled
    CMP ConfigSound, 0
    JE PlayBeep_Exit
    
    ; Calculate timer divisor: 1193180 / frequency
    MOV DX, 12h                 ; High word of 1193180
    MOV AX, 34DCh               ; Low word of 1193180
    MOV CX, BX                  ; Save duration
    MOV BX, AX                  ; BX = frequency from input
    POP BX                      ; Get frequency back
    PUSH BX
    
    ; Simplified: just use a fixed divisor for now
    MOV AL, 0B6h                ; PIT command
    OUT 43h, AL
    
    MOV AX, 1000                ; Divisor
    OUT 42h, AL                 ; Low byte
    MOV AL, AH
    OUT 42h, AL                 ; High byte
    
    ; Enable speaker
    IN AL, 61h
    OR AL, 03h
    OUT 61h, AL
    
    ; Delay for duration
    MOV BX, CX                  ; Get duration back
    POP CX
    PUSH CX
    CALL DelayMS
    
    ; Disable speaker
    IN AL, 61h
    AND AL, 0FCh
    OUT 61h, AL
    
PlayBeep_Exit:
    POP DX
    POP CX
    POP BX
    POP AX
    RET
PlayBeep ENDP

; ----------------------------------------------------------------------------
; DelayMS - Delay for specified milliseconds
; Input:  BX = milliseconds
; Output: None
; Destroys: CX
; ----------------------------------------------------------------------------
DelayMS PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Simple busy loop delay
    ; Approximate: 1000 iterations ≈ 1ms on typical DOS system
    MOV CX, BX
DelayMS_Outer:
    PUSH CX
    MOV CX, 1000
DelayMS_Inner:
    LOOP DelayMS_Inner
    POP CX
    LOOP DelayMS_Outer
    
    POP DX
    POP CX
    POP BX
    POP AX
    RET
DelayMS ENDP

; ============================================================================
; MAIN GAME LOOP PROCEDURES
; ============================================================================

; ----------------------------------------------------------------------------
; InitializeGame - Initialize all game systems
; Input:  None
; Output: CF = 0 on success, CF = 1 on error
; Destroys: AX, BX, CX, DX
; ----------------------------------------------------------------------------
InitializeGame PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Initialize random number generator
    CALL InitRandom
    
    ; Initialize rendering system
    CALL InitializeRenderer
    
    ; Clear all state variables
    MOV GameState, STATE_MENU
    MOV SelectedAlgo, ALGO_DFS
    MOV DisplayMode, DISPLAY_TEXT
    MOV DebugMode, 0
    
    ; Initialize player state
    MOV Player.PosX, 0
    MOV Player.PosY, 0
    MOV Player.Steps, 0
    MOV Player.Hints, 0
    MOV Player.Mode, 0
    
    ; Initialize logger
    MOV Logger.AlgorithmUsed, 0
    MOV Logger.NodesExplored, 0
    MOV Logger.PathLength, 0
    MOV Logger.TimeElapsed, 0
    MOV Logger.PlayerSteps, 0
    MOV Logger.HintsUsed, 0
    
    ; Clear error state
    MOV LastError, ERR_NONE
    
    ; Success
    CLC
    
    POP DX
    POP CX
    POP BX
    POP AX
    RET
InitializeGame ENDP

; ----------------------------------------------------------------------------
; ShutdownGame - Cleanup before exit
; Input:  None
; Output: None
; Destroys: AX, CX
; ----------------------------------------------------------------------------
ShutdownGame PROC
    PUSH AX
    PUSH CX
    
    ; Shutdown renderer (restore cursor, clear screen)
    CALL ShutdownRenderer
    
    ; Stop timer if running
    CALL StopTimer
    
    POP CX
    POP AX
    RET
ShutdownGame ENDP

; ----------------------------------------------------------------------------
; HandleInput - Process player input based on current game state
; Input:  None (reads from keyboard)
; Output: None (updates game state)
; Destroys: AX, BX, CX, DX
; ----------------------------------------------------------------------------
HandleInput PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Get player input
    CALL GetPlayerInput
    JZ HandleInput_NoKey        ; ZF=1 means no key pressed
    
    ; Process the input
    CALL ProcessInput           ; Returns action type in BL
    
    ; Handle action based on type
    CMP BL, 0
    JE HandleInput_NoKey        ; No action
    
    CMP BL, 1
    JE HandleInput_Move         ; Move action
    
    CMP BL, 2
    JE HandleInput_Hint         ; Hint requested
    
    CMP BL, 3
    JE HandleInput_ToggleAI     ; Toggle AI mode
    
    CMP BL, 4
    JE HandleInput_Exit         ; Exit game
    
    CMP BL, 5
    JE HandleInput_Restart      ; Restart game
    
    CMP BL, 6
    JE HandleInput_Debug        ; Toggle debug mode
    
    CMP BL, 7
    JE HandleInput_Mute         ; Toggle sound
    
    CMP BL, 8
    JE HandleInput_IncSpeed     ; Increase AI speed
    
    CMP BL, 9
    JE HandleInput_DecSpeed     ; Decrease AI speed
    
    CMP BL, 10
    JE HandleInput_ShowStats    ; Show statistics
    
    JMP HandleInput_Done
    
HandleInput_Move:
    ; Only allow movement in PLAYING state
    CMP GameState, STATE_PLAYING
    JNE HandleInput_Done
    
    ; Move player (direction in CL)
    MOV AL, CL
    CALL MovePlayer
    JC HandleInput_Collision
    
    ; Check if goal reached
    CALL CheckGoalReached
    JNZ HandleInput_Done        ; ZF=0 means not at goal
    
    ; Goal reached!
    CALL StopTimer
    CALL DisplayWinMessage
    MOV GameState, STATE_COMPLETED
    JMP HandleInput_Done
    
HandleInput_Collision:
    ; Collision occurred - sound already played by MovePlayer
    JMP HandleInput_Done
    
HandleInput_Hint:
    ; Only allow hints in PLAYING state
    CMP GameState, STATE_PLAYING
    JNE HandleInput_Done
    
    CALL GetHint
    JMP HandleInput_Done
    
HandleInput_ToggleAI:
    ; Toggle between manual and AI modes
    CMP GameState, STATE_PLAYING
    JE HandleInput_ToAI
    CMP GameState, STATE_AI_SOLVE
    JE HandleInput_ToManual
    JMP HandleInput_Done
    
HandleInput_ToAI:
    MOV GameState, STATE_AI_SOLVE
    ; Voice message: "Analyzing shortest path..."
    MOV AL, MSG_ANALYZING
    CALL VoiceOutput
    JMP HandleInput_Done
    
HandleInput_ToManual:
    MOV GameState, STATE_PLAYING
    JMP HandleInput_Done
    
HandleInput_Exit:
    MOV GameState, STATE_EXIT
    JMP HandleInput_Done
    
HandleInput_Restart:
    CALL RestartGame
    JMP HandleInput_Done
    
HandleInput_Debug:
    ; Toggle debug mode
    XOR DebugMode, 1
    JMP HandleInput_Done
    
HandleInput_Mute:
    CALL ToggleSound
    JMP HandleInput_Done
    
HandleInput_IncSpeed:
    CALL IncreaseAISpeed
    JMP HandleInput_Done
    
HandleInput_DecSpeed:
    CALL DecreaseAISpeed
    JMP HandleInput_Done
    
HandleInput_ShowStats:
    ; Only show stats if game is completed
    CMP GameState, STATE_COMPLETED
    JNE HandleInput_Done
    CALL DisplayStatisticsSummary
    JMP HandleInput_Done
    
HandleInput_NoKey:
HandleInput_Done:
    POP DX
    POP CX
    POP BX
    POP AX
    RET
HandleInput ENDP

; ----------------------------------------------------------------------------
; UpdateGameLogic - Update game state logic
; Input:  None
; Output: None
; Destroys: AX, BX, CX, DX
; ----------------------------------------------------------------------------
UpdateGameLogic PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Update based on current state
    CMP GameState, STATE_MENU
    JE UpdateLogic_Menu
    
    CMP GameState, STATE_PLAYING
    JE UpdateLogic_Playing
    
    CMP GameState, STATE_AI_SOLVE
    JE UpdateLogic_AISolve
    
    CMP GameState, STATE_COMPLETED
    JE UpdateLogic_Completed
    
    JMP UpdateLogic_Done
    
UpdateLogic_Menu:
    ; Menu logic handled by HandleInput
    JMP UpdateLogic_Done
    
UpdateLogic_Playing:
    ; Check for context-based voice messages
    CALL AnalyzePlayerContext
    ; AL contains message ID, display if not MSG_NONE
    CMP AL, 0FFh                ; Check for no message
    JE UpdateLogic_Done
    CALL VoiceOutput
    JMP UpdateLogic_Done
    
UpdateLogic_AISolve:
    ; AI solving handled in UpdateAI
    JMP UpdateLogic_Done
    
UpdateLogic_Completed:
    ; Wait for restart or exit (handled in HandleInput)
    JMP UpdateLogic_Done
    
UpdateLogic_Done:
    POP DX
    POP CX
    POP BX
    POP AX
    RET
UpdateGameLogic ENDP

; ----------------------------------------------------------------------------
; UpdateAI - Run AI solver if in AI mode
; Input:  None
; Output: None
; Destroys: AX, BX, CX, DX
; ----------------------------------------------------------------------------
UpdateAI PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Only run AI in AI_SOLVE state
    CMP GameState, STATE_AI_SOLVE
    JNE UpdateAI_Done
    
    ; Run selected algorithm
    MOV AL, SelectedAlgo
    CMP AL, ALGO_DFS
    JE UpdateAI_DFS
    
    CMP AL, ALGO_BFS
    JE UpdateAI_BFS
    
    CMP AL, ALGO_ASTAR
    JE UpdateAI_AStar
    
    JMP UpdateAI_Done
    
UpdateAI_DFS:
    ; Run DFS solver
    MOV AL, CurrentMaze.StartX
    MOV AH, CurrentMaze.StartY
    MOV DL, CurrentMaze.GoalX
    MOV DH, CurrentMaze.GoalY
    CALL DFS_Solve
    JC UpdateAI_Failed
    
    ; Animate solution
    CALL AnimateDFSPath
    
    ; Return to playing mode
    MOV GameState, STATE_PLAYING
    JMP UpdateAI_Done
    
UpdateAI_BFS:
    ; Run BFS solver
    MOV AL, CurrentMaze.StartX
    MOV AH, CurrentMaze.StartY
    MOV DL, CurrentMaze.GoalX
    MOV DH, CurrentMaze.GoalY
    CALL BFS_Solve
    JC UpdateAI_Failed
    
    ; Animate solution
    CALL AnimateBFSPath
    
    ; Return to playing mode
    MOV GameState, STATE_PLAYING
    JMP UpdateAI_Done
    
UpdateAI_AStar:
    ; Run A* solver
    MOV AL, CurrentMaze.StartX
    MOV AH, CurrentMaze.StartY
    MOV DL, CurrentMaze.GoalX
    MOV DH, CurrentMaze.GoalY
    CALL AStar_Solve
    JC UpdateAI_Failed
    
    ; Animate solution
    CALL AnimateAStarPath
    
    ; Return to playing mode
    MOV GameState, STATE_PLAYING
    JMP UpdateAI_Done
    
UpdateAI_Failed:
    ; No solution found
    MOV AL, MSG_NO_PATH
    CALL VoiceOutput
    MOV GameState, STATE_PLAYING
    
UpdateAI_Done:
    POP DX
    POP CX
    POP BX
    POP AX
    RET
UpdateAI ENDP

; ----------------------------------------------------------------------------
; FrameDelay - Small delay for frame timing
; Input:  None
; Output: None
; Destroys: AX, CX, DX
; ----------------------------------------------------------------------------
FrameDelay PROC
    PUSH AX
    PUSH CX
    PUSH DX
    
    ; Delay approximately 16ms for ~60 FPS
    ; OPTIMIZED: Reduced loop count for better responsiveness
    ; Tuned for DOSBox environment
    
    MOV CX, 500                 ; Optimized loop counter
FrameDelay_Loop:
    NOP                         ; Single NOP for timing
    LOOP FrameDelay_Loop
    
    POP DX
    POP CX
    POP AX
    RET
FrameDelay ENDP

; ============================================================================
; USER EXPERIENCE ENHANCEMENTS (Task 18.2)
; ============================================================================

; ----------------------------------------------------------------------------
; AIAnimationDelay - Delay based on current AI speed setting
; Input:  None
; Output: None
; Destroys: AX, CX, DX
; ----------------------------------------------------------------------------
AIAnimationDelay PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    
    ; Get delay value based on AISpeed setting
    MOV AL, AISpeed
    MOV AH, 0
    SHL AX, 1                   ; Multiply by 2 (word size)
    LEA SI, AIDelayTable
    ADD SI, AX
    MOV CX, [SI]                ; CX = delay value
    
AIAnimDelay_Loop:
    NOP
    LOOP AIAnimDelay_Loop
    
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
AIAnimationDelay ENDP

; ----------------------------------------------------------------------------
; IncreaseAISpeed - Increase AI animation speed
; Input:  None
; Output: None
; Destroys: AL
; ----------------------------------------------------------------------------
IncreaseAISpeed PROC
    PUSH AX
    
    MOV AL, AISpeed
    CMP AL, 2                   ; Already at maximum (fast)?
    JAE IncSpeed_Max
    
    INC AISpeed
    
    ; Display speed message
    PUSH AX
    MOV AL, MSG_SPEED_INCREASED
    CALL VoiceOutput
    POP AX
    
IncSpeed_Max:
    POP AX
    RET
IncreaseAISpeed ENDP

; ----------------------------------------------------------------------------
; DecreaseAISpeed - Decrease AI animation speed
; Input:  None
; Output: None
; Destroys: AL
; ----------------------------------------------------------------------------
DecreaseAISpeed PROC
    PUSH AX
    
    MOV AL, AISpeed
    CMP AL, 0                   ; Already at minimum (slow)?
    JE DecSpeed_Min
    
    DEC AISpeed
    
    ; Display speed message
    PUSH AX
    MOV AL, MSG_SPEED_DECREASED
    CALL VoiceOutput
    POP AX
    
DecSpeed_Min:
    POP AX
    RET
DecreaseAISpeed ENDP

; ----------------------------------------------------------------------------
; DrawBorder - Draw a decorative border around a screen area
; Input:  DH = top row, DL = left column
;         CH = height, CL = width
;         BL = attribute (color)
; Output: Border drawn to VideoBuffer
; Destroys: AX, DX, SI
; ----------------------------------------------------------------------------
DrawBorder PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    
    ; Save parameters
    MOV SI, CX                  ; SI = height/width
    
    ; Draw top border
    MOV AL, 0C9h                ; ╔ character
    MOV AH, BL                  ; Attribute
    CALL WriteCharToBuffer
    
    ; Top horizontal line
    INC DL
    MOV CL, BYTE PTR SI         ; Width
    DEC CL
    DEC CL                      ; Exclude corners
DrawBorder_TopLoop:
    MOV AL, 0CDh                ; ═ character
    MOV AH, BL
    CALL WriteCharToBuffer
    INC DL
    DEC CL
    JNZ DrawBorder_TopLoop
    
    ; Top right corner
    MOV AL, 0BBh                ; ╗ character
    MOV AH, BL
    CALL WriteCharToBuffer
    
    ; Restore position for sides
    POP DX
    PUSH DX
    INC DH                      ; Next row
    
    ; Draw sides
    MOV CL, BYTE PTR SI + 1     ; Height
    DEC CL
    DEC CL                      ; Exclude top/bottom
DrawBorder_SideLoop:
    ; Left side
    PUSH DX
    MOV AL, 0BAh                ; ║ character
    MOV AH, BL
    CALL WriteCharToBuffer
    
    ; Right side
    POP DX
    PUSH DX
    ADD DL, BYTE PTR SI         ; Move to right edge
    DEC DL
    MOV AL, 0BAh                ; ║ character
    MOV AH, BL
    CALL WriteCharToBuffer
    
    POP DX
    INC DH                      ; Next row
    DEC CL
    JNZ DrawBorder_SideLoop
    
    ; Draw bottom border
    MOV AL, 0C8h                ; ╚ character
    MOV AH, BL
    CALL WriteCharToBuffer
    
    ; Bottom horizontal line
    INC DL
    MOV CL, BYTE PTR SI         ; Width
    DEC CL
    DEC CL
DrawBorder_BottomLoop:
    MOV AL, 0CDh                ; ═ character
    MOV AH, BL
    CALL WriteCharToBuffer
    INC DL
    DEC CL
    JNZ DrawBorder_BottomLoop
    
    ; Bottom right corner
    MOV AL, 0BCh                ; ╝ character
    MOV AH, BL
    CALL WriteCharToBuffer
    
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
DrawBorder ENDP

; ----------------------------------------------------------------------------
; DisplayStatisticsSummary - Show game statistics after completion
; Input:  None
; Output: Statistics screen displayed
; Destroys: AX, BX, CX, DX, SI
; ----------------------------------------------------------------------------
DisplayStatisticsSummary PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    
    ; Clear screen
    CALL ClearScreen
    
    ; Draw title border
    MOV DH, 2                   ; Row
    MOV DL, 20                  ; Column
    MOV CH, 10                  ; Height
    MOV CL, 40                  ; Width
    MOV BL, 0Fh                 ; Bright white
    CALL DrawBorder
    
    ; Display title
    MOV DH, 3
    MOV DL, 30
    LEA SI, StatsTitle
    MOV AH, 0Eh                 ; Yellow
    CALL WriteStringToBuffer
    
    ; Display algorithm used
    MOV DH, 5
    MOV DL, 22
    LEA SI, AlgoLabel
    MOV AH, 07h
    CALL WriteStringToBuffer
    
    ; Display nodes explored
    MOV DH, 6
    MOV DL, 22
    LEA SI, NodesLabel
    MOV AH, 07h
    CALL WriteStringToBuffer
    
    ; Display path length
    MOV DH, 7
    MOV DL, 22
    LEA SI, PathLenLabel
    MOV AH, 07h
    CALL WriteStringToBuffer
    
    ; Display player steps
    MOV DH, 8
    MOV DL, 22
    LEA SI, StepsLabel
    MOV AH, 07h
    CALL WriteStringToBuffer
    
    ; Display hints used
    MOV DH, 9
    MOV DL, 22
    LEA SI, HintsLabel
    MOV AH, 07h
    CALL WriteStringToBuffer
    
    ; Display prompt
    MOV DH, 11
    MOV DL, 25
    LEA SI, PressKeyMsg
    MOV AH, 0Fh
    CALL WriteStringToBuffer
    
    ; Update screen
    CALL UpdateScreen
    
    ; Wait for key press
    CALL WaitForKeyPress
    
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
DisplayStatisticsSummary ENDP

; ----------------------------------------------------------------------------
; WaitForKeyPress - Wait for any key to be pressed
; Input:  None
; Output: None
; Destroys: AX
; ----------------------------------------------------------------------------
WaitForKeyPress PROC
    PUSH AX
    
WaitKey_Loop:
    MOV AH, 01h                 ; Check for keystroke
    INT 16h
    JZ WaitKey_Loop             ; No key pressed, keep waiting
    
    ; Key pressed, read and discard it
    MOV AH, 00h
    INT 16h
    
    POP AX
    RET
WaitForKeyPress ENDP

; ----------------------------------------------------------------------------
; String Data for Statistics Screen
; ----------------------------------------------------------------------------
StatsTitle      DB "GAME STATISTICS", 0
AlgoLabel       DB "Algorithm: ", 0
NodesLabel      DB "Nodes Explored: ", 0
PathLenLabel    DB "Path Length: ", 0
HintsLabel      DB "Hints Used: ", 0
PressKeyMsg     DB "Press any key to continue...", 0

; ============================================================================
; RESTART AND NEW MAZE FUNCTIONALITY
; ============================================================================

; ----------------------------------------------------------------------------
; RestartGame - Reset player position to start
; Input:  None
; Output: None
; Destroys: AX
; ----------------------------------------------------------------------------
RestartGame PROC
    PUSH AX
    
    ; Reset player to start position
    MOV AL, CurrentMaze.StartX
    MOV AH, CurrentMaze.StartY
    CALL SetPlayerPosition
    
    ; Reset player stats
    CALL ResetPlayerStats
    
    ; Clear all visited flags
    CALL ClearAllVisited
    
    ; Clear AI path markers in maze
    CALL ClearAIMarkers
    
    ; Reset game state to playing
    MOV GameState, STATE_PLAYING
    
    ; Restart timer
    CALL StartTimer
    
    ; Display restart message
    MOV AL, MSG_RESTART
    CALL VoiceOutput
    
    POP AX
    RET
RestartGame ENDP

; ----------------------------------------------------------------------------
; NewMaze - Generate a fresh maze
; Input:  None
; Output: CF = 0 on success, CF = 1 on error
; Destroys: AX, BX, CX, DX
; ----------------------------------------------------------------------------
NewMaze PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Generate maze with configured size
    MOV AL, ConfigWidth
    MOV AH, ConfigHeight
    CALL GenerateMazeWithRetry
    JC NewMaze_Error
    
    ; Reset player to start position
    MOV AL, CurrentMaze.StartX
    MOV AH, CurrentMaze.StartY
    CALL SetPlayerPosition
    
    ; Reset player stats
    CALL ResetPlayerStats
    
    ; Clear all visited flags
    CALL ClearAllVisited
    
    ; Clear AI path markers
    CALL ClearAIMarkers
    
    ; Reset logger
    MOV Logger.AlgorithmUsed, 0
    MOV Logger.NodesExplored, 0
    MOV Logger.PathLength, 0
    MOV Logger.TimeElapsed, 0
    MOV Logger.PlayerSteps, 0
    MOV Logger.HintsUsed, 0
    
    ; Reset game state
    MOV GameState, STATE_PLAYING
    
    ; Start timer
    CALL StartTimer
    
    ; Success
    CLC
    JMP NewMaze_Exit
    
NewMaze_Error:
    STC
    
NewMaze_Exit:
    POP DX
    POP CX
    POP BX
    POP AX
    RET
NewMaze ENDP

; ----------------------------------------------------------------------------
; ClearAIMarkers - Clear AI path and explored markers from maze
; Input:  None
; Output: None
; Destroys: AX, BX, CX, DX
; ----------------------------------------------------------------------------
ClearAIMarkers PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Iterate through all cells in maze
    MOV CL, 0                   ; Y coordinate
ClearMarkers_RowLoop:
    CMP CL, CurrentMaze.Height
    JAE ClearMarkers_Done
    
    MOV CH, 0                   ; X coordinate
ClearMarkers_ColLoop:
    CMP CH, CurrentMaze.Width
    JAE ClearMarkers_NextRow
    
    ; Get cell at (CH, CL)
    MOV AL, CH
    MOV AH, CL
    CALL GetWallState           ; AL = wall flags
    
    ; Clear AI flags (bits 5-6)
    AND AL, 0CFh                ; Clear CELL_PATH and CELL_AI_EXPLORED
    
    ; Set wall state back
    MOV DL, AL
    MOV AL, CH
    MOV AH, CL
    CALL SetWallState
    
    INC CH
    JMP ClearMarkers_ColLoop
    
ClearMarkers_NextRow:
    INC CL
    JMP ClearMarkers_RowLoop
    
ClearMarkers_Done:
    POP DX
    POP CX
    POP BX
    POP AX
    RET
ClearAIMarkers ENDP

; ============================================================================
; MENU SYSTEM
; ============================================================================

; ----------------------------------------------------------------------------
; DisplayMenu - Display configuration menu and get user selections
; Input:  None
; Output: None (updates ConfigWidth, ConfigHeight, SelectedAlgo)
; Destroys: AX, BX, CX, DX, SI
; ----------------------------------------------------------------------------
DisplayMenu PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    
    ; Clear screen
    CALL ClearScreen
    
    ; Display menu title
    MOV DH, 2
    MOV DL, 20
    LEA SI, MenuTitle
    MOV BL, 0Fh                 ; Bright white
    CALL WriteString
    
    ; Display maze size options
    MOV DH, 5
    MOV DL, 20
    LEA SI, MenuSizePrompt
    MOV BL, 07h
    CALL WriteString
    
    MOV DH, 6
    MOV DL, 22
    LEA SI, MenuSize1
    MOV BL, 07h
    CALL WriteString
    
    MOV DH, 7
    MOV DL, 22
    LEA SI, MenuSize2
    MOV BL, 07h
    CALL WriteString
    
    MOV DH, 8
    MOV DL, 22
    LEA SI, MenuSize3
    MOV BL, 07h
    CALL WriteString
    
    ; Display algorithm options
    MOV DH, 10
    MOV DL, 20
    LEA SI, MenuAlgoPrompt
    MOV BL, 07h
    CALL WriteString
    
    MOV DH, 11
    MOV DL, 22
    LEA SI, MenuAlgo1
    MOV BL, 07h
    CALL WriteString
    
    MOV DH, 12
    MOV DL, 22
    LEA SI, MenuAlgo2
    MOV BL, 07h
    CALL WriteString
    
    MOV DH, 13
    MOV DL, 22
    LEA SI, MenuAlgo3
    MOV BL, 07h
    CALL WriteString
    
    ; Display instructions
    MOV DH, 16
    MOV DL, 20
    LEA SI, MenuInstructions
    MOV BL, 0Eh                 ; Yellow
    CALL WriteString
    
    ; Get maze size selection
    CALL GetMenuSelection       ; Returns selection in AL
    
    ; Set maze size based on selection
    CMP AL, '1'
    JE Menu_Size10
    CMP AL, '2'
    JE Menu_Size15
    CMP AL, '3'
    JE Menu_Size20
    
    ; Default to 15x15
Menu_Size15:
    MOV ConfigWidth, 15
    MOV ConfigHeight, 15
    JMP Menu_GetAlgo
    
Menu_Size10:
    MOV ConfigWidth, 10
    MOV ConfigHeight, 10
    JMP Menu_GetAlgo
    
Menu_Size20:
    MOV ConfigWidth, 20
    MOV ConfigHeight, 20
    
Menu_GetAlgo:
    ; Get algorithm selection
    CALL GetMenuSelection       ; Returns selection in AL
    
    ; Set algorithm based on selection
    CMP AL, '1'
    JE Menu_AlgoDFS
    CMP AL, '2'
    JE Menu_AlgoBFS
    CMP AL, '3'
    JE Menu_AlgoAStar
    
    ; Default to DFS
Menu_AlgoDFS:
    MOV SelectedAlgo, ALGO_DFS
    JMP Menu_Done
    
Menu_AlgoBFS:
    MOV SelectedAlgo, ALGO_BFS
    JMP Menu_Done
    
Menu_AlgoAStar:
    MOV SelectedAlgo, ALGO_ASTAR
    
Menu_Done:
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
DisplayMenu ENDP

; ----------------------------------------------------------------------------
; GetMenuSelection - Wait for user to press a number key
; Input:  None
; Output: AL = key pressed ('1', '2', or '3')
; Destroys: AH
; ----------------------------------------------------------------------------
GetMenuSelection PROC
    PUSH BX
    
GetMenu_Wait:
    ; Wait for keypress
    MOV AH, 00h
    INT 16h                     ; AL = ASCII code, AH = scan code
    
    ; Check if valid selection (1, 2, or 3)
    CMP AL, '1'
    JE GetMenu_Valid
    CMP AL, '2'
    JE GetMenu_Valid
    CMP AL, '3'
    JE GetMenu_Valid
    
    ; Invalid key, wait for another
    JMP GetMenu_Wait
    
GetMenu_Valid:
    POP BX
    RET
GetMenuSelection ENDP

; ----------------------------------------------------------------------------
; Menu Strings
; ----------------------------------------------------------------------------
MenuTitle           DB "MAZE SOLVER GAME - AI Pathfinding Demo", 0
MenuSizePrompt      DB "Select Maze Size:", 0
MenuSize1           DB "1. Small (10x10)", 0
MenuSize2           DB "2. Medium (15x15)", 0
MenuSize3           DB "3. Large (20x20)", 0
MenuAlgoPrompt      DB "Select AI Algorithm:", 0
MenuAlgo1           DB "1. Depth-First Search (DFS)", 0
MenuAlgo2           DB "2. Breadth-First Search (BFS)", 0
MenuAlgo3           DB "3. A* Algorithm (Optimal)", 0
MenuInstructions    DB "Press 1, 2, or 3 to select", 0
MSG_RESTART         DB "Game restarted!", 0
MSG_NO_PATH         DB "No solution found!", 0
MSG_ANALYZING       DB "Analyzing shortest path...", 0

; ============================================================================
; VGA GRAPHICS MODE IMPLEMENTATION (MODE 13h: 320x200, 256 colors)
; ============================================================================

; ----------------------------------------------------------------------------
; VGA Constants
; ----------------------------------------------------------------------------
VGA_MODE            EQU 13h     ; 320x200, 256 colors
VGA_SEGMENT         EQU 0A000h  ; VGA memory segment
VGA_WIDTH           EQU 320     ; Screen width in pixels
VGA_HEIGHT          EQU 200     ; Screen height in pixels
VGA_BUFFER_SIZE     EQU 64000   ; 320 * 200 bytes

; Cell rendering constants for VGA
CELL_WIDTH          EQU 16      ; Pixels per cell width
CELL_HEIGHT         EQU 10      ; Pixels per cell height

; VGA Color Palette
COLOR_BLACK         EQU 0       ; Black (background)
COLOR_DARK_GRAY     EQU 8       ; Dark gray (walls)
COLOR_WHITE         EQU 15      ; White (paths)
COLOR_YELLOW        EQU 14      ; Yellow (player)
COLOR_GREEN         EQU 10      ; Green (goal)
COLOR_BLUE          EQU 9       ; Blue (AI explored)
COLOR_CYAN          EQU 11      ; Cyan (AI path)
COLOR_RED           EQU 12      ; Red (for highlights)

; ----------------------------------------------------------------------------
; VGA Data Buffers
; ----------------------------------------------------------------------------
VGABuffer           DB VGA_BUFFER_SIZE DUP(0)  ; Off-screen buffer for double buffering

; ----------------------------------------------------------------------------
; SetVGAMode - Initialize VGA mode 13h (320x200, 256 colors)
; Input:  None
; Output: CF = 0 on success, CF = 1 on error
;         Video mode set to 13h
; Destroys: AX
; ----------------------------------------------------------------------------
SetVGAMode PROC
    PUSH AX
    PUSH BX
    
    ; Set video mode to 13h (320x200, 256 colors)
    MOV AH, 00h                 ; Set video mode function
    MOV AL, VGA_MODE            ; Mode 13h
    INT 10h
    
    ; Check if mode was set successfully
    ; Get current video mode
    MOV AH, 0Fh                 ; Get current video mode
    INT 10h                     ; AL = current mode
    
    CMP AL, VGA_MODE
    JNE SetVGA_Error
    
    ; Clear VGA buffer
    CALL ClearVGABuffer
    
    ; Success
    CLC
    JMP SetVGA_Exit
    
SetVGA_Error:
    STC
    
SetVGA_Exit:
    POP BX
    POP AX
    RET
SetVGAMode ENDP

; ----------------------------------------------------------------------------
; RestoreTextMode - Restore text mode (mode 03h)
; Input:  None
; Output: Video mode restored to 80x25 text
; Destroys: AX
; ----------------------------------------------------------------------------
RestoreTextMode PROC
    PUSH AX
    
    ; Set video mode to 03h (80x25 text)
    MOV AH, 00h
    MOV AL, 03h
    INT 10h
    
    POP AX
    RET
RestoreTextMode ENDP

; ----------------------------------------------------------------------------
; ClearVGABuffer - Clear the VGA off-screen buffer
; Input:  None
; Output: VGABuffer filled with black (color 0)
; Destroys: AX, CX, DI, ES
; ----------------------------------------------------------------------------
ClearVGABuffer PROC
    PUSH AX
    PUSH CX
    PUSH DI
    PUSH ES
    
    ; Set ES to DS
    MOV AX, DS
    MOV ES, AX
    
    ; Fill buffer with black
    LEA DI, VGABuffer
    MOV CX, VGA_BUFFER_SIZE     ; 64000 bytes
    MOV AL, COLOR_BLACK         ; Black color
    REP STOSB                   ; Fill buffer
    
    POP ES
    POP DI
    POP CX
    POP AX
    RET
ClearVGABuffer ENDP

; ----------------------------------------------------------------------------
; PlotPixel - Plot a single pixel in the VGA buffer
; Input:  AX = X coordinate (0-319)
;         BX = Y coordinate (0-199)
;         CL = color (0-255)
; Output: Pixel set in VGABuffer
; Destroys: DI, SI
; ----------------------------------------------------------------------------
PlotPixel PROC
    PUSH AX
    PUSH BX
    PUSH DX
    PUSH DI
    
    ; Validate coordinates
    CMP AX, VGA_WIDTH
    JAE PlotPixel_Exit          ; X out of bounds
    CMP BX, VGA_HEIGHT
    JAE PlotPixel_Exit          ; Y out of bounds
    
    ; Calculate offset: Y * 320 + X
    PUSH AX                     ; Save X
    MOV AX, BX                  ; AX = Y
    MOV DX, VGA_WIDTH           ; DX = 320
    MUL DX                      ; DX:AX = Y * 320
    MOV DI, AX                  ; DI = Y * 320
    POP AX                      ; Restore X
    ADD DI, AX                  ; DI = Y * 320 + X
    
    ; Write pixel to buffer
    LEA SI, VGABuffer
    ADD SI, DI
    MOV [SI], CL                ; Write color
    
PlotPixel_Exit:
    POP DI
    POP DX
    POP BX
    POP AX
    RET
PlotPixel ENDP

; ----------------------------------------------------------------------------
; FillRect - Fill a rectangle in the VGA buffer
; Input:  AX = X coordinate (top-left)
;         BX = Y coordinate (top-left)
;         CX = width in pixels
;         DX = height in pixels
;         SI = color
; Output: Rectangle filled in VGABuffer
; Destroys: AX, BX, CX, DX, DI
; ----------------------------------------------------------------------------
FillRect PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI
    PUSH BP
    
    ; Save parameters
    MOV BP, SP
    
    ; Save starting X and width
    PUSH AX                     ; Starting X
    PUSH CX                     ; Width
    
    ; Outer loop: iterate through rows
FillRect_RowLoop:
    CMP DX, 0
    JE FillRect_Done
    
    ; Restore X and width for this row
    MOV AX, [BP-2]              ; Starting X
    MOV CX, [BP-4]              ; Width
    
    ; Inner loop: iterate through columns
FillRect_ColLoop:
    CMP CX, 0
    JE FillRect_NextRow
    
    ; Plot pixel at (AX, BX) with color in SI
    PUSH CX
    MOV CL, BYTE PTR [BP-6]     ; Color from SI
    CALL PlotPixel
    POP CX
    
    ; Move to next column
    INC AX
    DEC CX
    JMP FillRect_ColLoop
    
FillRect_NextRow:
    ; Move to next row
    INC BX
    DEC DX
    JMP FillRect_RowLoop
    
FillRect_Done:
    ADD SP, 4                   ; Clean up local variables
    POP BP
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
FillRect ENDP

; ----------------------------------------------------------------------------
; CreateColorPalette - Set up custom color palette for VGA mode
; Input:  None
; Output: VGA palette configured with game colors
; Destroys: AX, BX, CX, DX
; ----------------------------------------------------------------------------
CreateColorPalette PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; VGA uses default palette which is sufficient for our needs
    ; Colors 0-15 are standard EGA colors:
    ; 0=Black, 1=Blue, 2=Green, 3=Cyan, 4=Red, 5=Magenta, 6=Brown, 7=Light Gray
    ; 8=Dark Gray, 9=Light Blue, 10=Light Green, 11=Light Cyan
    ; 12=Light Red, 13=Light Magenta, 14=Yellow, 15=White
    
    ; We can customize specific palette entries if needed using:
    ; OUT 3C8h (palette index), then OUT 3C9h (R), 3C9h (G), 3C9h (B)
    ; For now, we'll use the default palette
    
    POP DX
    POP CX
    POP BX
    POP AX
    RET
CreateColorPalette ENDP

; ============================================================================
; VGA MAZE RENDERING
; ============================================================================

; ----------------------------------------------------------------------------
; DrawMazeVGA - Render the entire maze in VGA graphics mode
; Input:  None (reads from CurrentMaze)
; Output: Maze drawn to VGABuffer
; Destroys: AX, BX, CX, DX, SI, DI
; ----------------------------------------------------------------------------
DrawMazeVGA PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI
    PUSH BP
    
    ; Calculate starting position to center maze on screen
    ; Screen is 320x200, each cell is 16x10
    ; For a 20x20 maze: 20*16 = 320 (perfect fit width)
    ; For a 20x20 maze: 20*10 = 200 (perfect fit height)
    
    MOV BP, 0                   ; Starting X offset
    MOV DI, 0                   ; Starting Y offset
    
    ; Iterate through each cell in the maze
    MOV BH, 0                   ; Y coordinate (row)
    
DrawMazeVGA_RowLoop:
    CMP BH, CurrentMaze.Height
    JAE DrawMazeVGA_Done
    
    MOV BL, 0                   ; X coordinate (column)
    
DrawMazeVGA_ColLoop:
    CMP BL, CurrentMaze.Width
    JAE DrawMazeVGA_NextRow
    
    ; Get cell at (BL, BH)
    MOV AL, BL                  ; X coordinate
    MOV AH, BH                  ; Y coordinate
    PUSH BX
    CALL GetWallState           ; AL = wall flags
    POP BX
    
    ; Calculate pixel position for this cell
    ; X_pixel = BL * CELL_WIDTH + BP
    ; Y_pixel = BH * CELL_HEIGHT + DI
    
    PUSH AX                     ; Save wall flags
    
    ; Calculate X pixel position
    MOV AL, BL
    MOV AH, 0
    MOV CL, CELL_WIDTH
    MUL CL                      ; AX = BL * CELL_WIDTH
    ADD AX, BP                  ; AX = X pixel position
    PUSH AX                     ; Save X pixel
    
    ; Calculate Y pixel position
    MOV AL, BH
    MOV AH, 0
    MOV CL, CELL_HEIGHT
    MUL CL                      ; AX = BH * CELL_HEIGHT
    ADD AX, DI                  ; AX = Y pixel position
    MOV DX, AX                  ; DX = Y pixel position
    
    POP AX                      ; Restore X pixel position
    POP CX                      ; Restore wall flags to CX
    
    ; Determine cell color based on flags
    PUSH BX
    MOV BX, CX                  ; BX = wall flags
    AND BX, 0Fh                 ; Mask to get only wall bits
    
    ; Check if this is a wall cell (all 4 walls present)
    CMP BX, 0Fh
    JE DrawMazeVGA_CellWall
    
    ; Check for special flags
    MOV BX, CX
    AND BX, 0F0h                ; Get flag bits
    TEST BX, CELL_AI_PATH
    JNZ DrawMazeVGA_CellAIPath
    TEST BX, CELL_AI_EXPLORED
    JNZ DrawMazeVGA_CellExplored
    
    ; Regular path cell
    MOV SI, COLOR_WHITE
    JMP DrawMazeVGA_DrawCell
    
DrawMazeVGA_CellWall:
    MOV SI, COLOR_DARK_GRAY
    JMP DrawMazeVGA_DrawCell
    
DrawMazeVGA_CellAIPath:
    MOV SI, COLOR_CYAN
    JMP DrawMazeVGA_DrawCell
    
DrawMazeVGA_CellExplored:
    MOV SI, COLOR_BLUE
    
DrawMazeVGA_DrawCell:
    ; Draw the cell as a filled rectangle
    ; AX = X pixel, DX = Y pixel, SI = color
    MOV BX, DX                  ; BX = Y pixel
    MOV CX, CELL_WIDTH          ; Width
    PUSH DX
    MOV DX, CELL_HEIGHT         ; Height
    CALL FillRect
    POP DX
    
    POP BX                      ; Restore BX (coordinates)
    
    ; Move to next column
    INC BL
    JMP DrawMazeVGA_ColLoop
    
DrawMazeVGA_NextRow:
    ; Move to next row
    INC BH
    JMP DrawMazeVGA_RowLoop
    
DrawMazeVGA_Done:
    POP BP
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
DrawMazeVGA ENDP

; ----------------------------------------------------------------------------
; DrawPlayerVGA - Draw the player as a colored circle/square in VGA mode
; Input:  None (reads from Player.PosX, Player.PosY)
; Output: Player drawn to VGABuffer
; Destroys: AX, BX, CX, DX, SI
; ----------------------------------------------------------------------------
DrawPlayerVGA PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    
    ; Calculate pixel position for player
    ; X_pixel = Player.PosX * CELL_WIDTH + (CELL_WIDTH / 2) - 2
    ; Y_pixel = Player.PosY * CELL_HEIGHT + (CELL_HEIGHT / 2) - 2
    
    MOV AL, Player.PosX
    MOV AH, 0
    MOV CL, CELL_WIDTH
    MUL CL                      ; AX = PosX * CELL_WIDTH
    ADD AX, CELL_WIDTH / 2      ; Center in cell
    SUB AX, 3                   ; Offset for sprite size
    PUSH AX                     ; Save X pixel
    
    MOV AL, Player.PosY
    MOV AH, 0
    MOV CL, CELL_HEIGHT
    MUL CL                      ; AX = PosY * CELL_HEIGHT
    ADD AX, CELL_HEIGHT / 2     ; Center in cell
    SUB AX, 3                   ; Offset for sprite size
    MOV BX, AX                  ; BX = Y pixel
    
    POP AX                      ; Restore X pixel
    
    ; Draw player as a 6x6 filled square (simple sprite)
    MOV CX, 6                   ; Width
    MOV DX, 6                   ; Height
    MOV SI, COLOR_YELLOW        ; Yellow color
    CALL FillRect
    
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
DrawPlayerVGA ENDP

; ----------------------------------------------------------------------------
; DrawGoalVGA - Draw the goal marker in VGA mode
; Input:  None (reads from CurrentMaze.GoalX, CurrentMaze.GoalY)
; Output: Goal drawn to VGABuffer
; Destroys: AX, BX, CX, DX, SI
; ----------------------------------------------------------------------------
DrawGoalVGA PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    
    ; Calculate pixel position for goal
    MOV AL, CurrentMaze.GoalX
    MOV AH, 0
    MOV CL, CELL_WIDTH
    MUL CL                      ; AX = GoalX * CELL_WIDTH
    ADD AX, CELL_WIDTH / 2      ; Center in cell
    SUB AX, 4                   ; Offset for sprite size
    PUSH AX                     ; Save X pixel
    
    MOV AL, CurrentMaze.GoalY
    MOV AH, 0
    MOV CL, CELL_HEIGHT
    MUL CL                      ; AX = GoalY * CELL_HEIGHT
    ADD AX, CELL_HEIGHT / 2     ; Center in cell
    SUB AX, 4                   ; Offset for sprite size
    MOV BX, AX                  ; BX = Y pixel
    
    POP AX                      ; Restore X pixel
    
    ; Draw goal as an 8x8 filled square
    MOV CX, 8                   ; Width
    MOV DX, 8                   ; Height
    MOV SI, COLOR_GREEN         ; Green color
    CALL FillRect
    
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
DrawGoalVGA ENDP

; ----------------------------------------------------------------------------
; DrawAIPathVGA - Draw the AI solution path as a colored line in VGA mode
; Input:  None (reads from PathBuffer)
; Output: AI path drawn to VGABuffer
; Destroys: AX, BX, CX, DX, SI, DI
; ----------------------------------------------------------------------------
DrawAIPathVGA PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI
    
    ; Iterate through PathBuffer and draw each path node
    MOV SI, 0                   ; Path index
    
DrawAIPathVGA_Loop:
    ; Check if we've reached the end of the path
    CMP SI, Logger.PathLength
    JAE DrawAIPathVGA_Done
    
    ; Get path node at index SI
    ; Calculate offset: SI * sizeof(PathNode)
    MOV AX, SI
    MOV CX, 8                   ; sizeof(PathNode) = 8 bytes
    MUL CX                      ; AX = SI * 8
    MOV DI, AX
    
    ; Get X and Y from PathBuffer[DI]
    LEA BX, PathBuffer
    ADD BX, DI
    MOV AL, [BX]                ; AL = X
    INC BX
    MOV AH, [BX]                ; AH = Y
    
    ; Calculate pixel position
    PUSH AX
    MOV AH, 0
    MOV CL, CELL_WIDTH
    MUL CL
    ADD AX, CELL_WIDTH / 2
    SUB AX, 2
    PUSH AX                     ; Save X pixel
    
    POP AX
    POP BX
    PUSH BX
    MOV AL, BH
    MOV AH, 0
    MOV CL, CELL_HEIGHT
    MUL CL
    ADD AX, CELL_HEIGHT / 2
    SUB AX, 2
    MOV BX, AX                  ; BX = Y pixel
    
    POP AX                      ; Restore X pixel
    
    ; Draw a small 4x4 square for path marker
    MOV CX, 4                   ; Width
    MOV DX, 4                   ; Height
    PUSH SI
    MOV SI, COLOR_RED           ; Red color for path
    CALL FillRect
    POP SI
    
    ; Move to next path node
    INC SI
    JMP DrawAIPathVGA_Loop
    
DrawAIPathVGA_Done:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
DrawAIPathVGA ENDP

; ============================================================================
; VGA BUFFER MANAGEMENT
; ============================================================================

; ----------------------------------------------------------------------------
; CopyBufferToVGA - Copy the off-screen buffer to VGA memory
; Input:  None (reads from VGABuffer)
; Output: VGABuffer copied to VGA memory at 0xA000:0000
; Destroys: AX, CX, SI, DI, ES, DS
; ----------------------------------------------------------------------------
CopyBufferToVGA PROC
    PUSH AX
    PUSH CX
    PUSH SI
    PUSH DI
    PUSH ES
    PUSH DS
    
    ; Set up source (VGABuffer in DS)
    MOV AX, @DATA
    MOV DS, AX
    LEA SI, VGABuffer
    
    ; Set up destination (VGA memory at 0xA000:0000)
    MOV AX, VGA_SEGMENT
    MOV ES, AX
    XOR DI, DI                  ; DI = 0 (start of VGA memory)
    
    ; Copy 64000 bytes using REP MOVSB
    ; For better performance, we can use REP MOVSW (32000 words)
    MOV CX, 32000               ; 64000 / 2 = 32000 words
    REP MOVSW                   ; Fast memory transfer
    
    POP DS
    POP ES
    POP DI
    POP SI
    POP CX
    POP AX
    RET
CopyBufferToVGA ENDP

; ----------------------------------------------------------------------------
; RenderFrameVGA - Orchestrate all VGA drawing operations for one frame
; Input:  None
; Output: Complete frame rendered to VGA screen
; Destroys: AX, BX, CX, DX, SI, DI
; ----------------------------------------------------------------------------
RenderFrameVGA PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI
    
    ; Step 1: Clear the VGA buffer
    CALL ClearVGABuffer
    
    ; Step 2: Draw the maze
    CALL DrawMazeVGA
    
    ; Step 3: Draw the AI path (if any)
    CMP Logger.PathLength, 0
    JE RenderVGA_SkipPath
    CALL DrawAIPathVGA
    
RenderVGA_SkipPath:
    ; Step 4: Draw the goal marker
    CALL DrawGoalVGA
    
    ; Step 5: Draw the player (drawn last so it appears on top)
    CALL DrawPlayerVGA
    
    ; Step 6: Copy buffer to VGA memory
    CALL CopyBufferToVGA
    
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
RenderFrameVGA ENDP

; ----------------------------------------------------------------------------
; InitializeVGARenderer - Initialize VGA graphics rendering system
; Input:  None
; Output: VGA mode set, buffer cleared
; Destroys: AX, BX, CX, DX
; ----------------------------------------------------------------------------
InitializeVGARenderer PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    
    ; Set VGA mode 13h
    CALL SetVGAMode
    JC InitVGARend_Error
    
    ; Set up color palette
    CALL CreateColorPalette
    
    ; Clear the VGA buffer
    CALL ClearVGABuffer
    
    ; Initial screen update
    CALL CopyBufferToVGA
    
    CLC
    JMP InitVGARend_Exit
    
InitVGARend_Error:
    STC
    
InitVGARend_Exit:
    POP DX
    POP CX
    POP BX
    POP AX
    RET
InitializeVGARenderer ENDP

; ----------------------------------------------------------------------------
; ShutdownVGARenderer - Cleanup VGA rendering system before exit
; Input:  None
; Output: Text mode restored
; Destroys: AX
; ----------------------------------------------------------------------------
ShutdownVGARenderer PROC
    PUSH AX
    
    ; Restore text mode
    CALL RestoreTextMode
    
    POP AX
    RET
ShutdownVGARenderer ENDP

; ============================================================================
; END OF PROGRAM
; ============================================================================

END MAIN
