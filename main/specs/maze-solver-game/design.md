# Design Document

## Overview

The Maze Solver Game is implemented in x86 Assembly language (MASM/NASM) targeting DOS/DOSBox environment. The architecture follows a modular design with clear separation between maze generation, rendering, player control, AI pathfinding, and voice assistance. The system operates in real-mode with direct hardware access for optimal performance.

## Architecture

### High-Level Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                     Main Game Loop                          │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐  │
│  │  Input   │→ │  Update  │→ │   AI     │→ │  Render  │  │
│  │ Handler  │  │  Logic   │  │  Engine  │  │  Engine  │  │
│  └──────────┘  └──────────┘  └──────────┘  └──────────┘  │
└─────────────────────────────────────────────────────────────┘
         ↓              ↓              ↓              ↓
┌────────────┐  ┌────────────┐  ┌────────────┐  ┌────────────┐
│   Maze     │  │   Player   │  │     AI     │  │   Voice    │
│ Generator  │  │ Controller │  │  Solver    │  │ Assistant  │
└────────────┘  └────────────┘  └────────────┘  └────────────┘
         ↓              ↓              ↓              ↓
┌─────────────────────────────────────────────────────────────┐
│                    Memory Management                         │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐  │
│  │   Maze   │  │  Render  │  │   Path   │  │   Debug  │  │
│  │  Buffer  │  │  Buffer  │  │  Stack   │  │  Logger  │  │
│  └──────────┘  └──────────┘  └──────────┘  └──────────┘  │
└─────────────────────────────────────────────────────────────┘
```

### Memory Layout

```
Segment Organization (Real Mode):
┌──────────────────────────────────┐
│  Code Segment (CS)               │  Main program code
├──────────────────────────────────┤
│  Data Segment (DS)               │  
│  ├─ Maze Grid (2D Array)         │  20×20 max = 400 bytes
│  ├─ Cell Wall Data               │  4 bits per cell
│  ├─ Visited Flags (Bitmask)      │  50 bytes (400 bits)
│  ├─ Player State                 │  8 bytes
│  ├─ AI State                     │  16 bytes
│  └─ Configuration Data           │  32 bytes
├──────────────────────────────────┤
│  Stack Segment (SS)              │
│  ├─ DFS/BFS Stack/Queue          │  800 bytes
│  ├─ Function Call Stack          │  1024 bytes
│  └─ Temporary Variables          │  256 bytes
├──────────────────────────────────┤
│  Video Buffer (ES)               │
│  ├─ Text Mode: 0xB800            │  4000 bytes (80×25×2)
│  └─ VGA Mode: 0xA000             │  64000 bytes (320×200)
└──────────────────────────────────┘
```

## Components and Interfaces

### 1. Maze Generator Module

**Purpose:** Generate random solvable mazes using recursive backtracking.

**Interface:**
```assembly
; Input: AX = width, BX = height
; Output: Maze buffer populated, CF = 0 on success
GenerateMaze PROC
    ; Initialize all cells as walls
    ; Start from random cell
    ; Recursive backtracking algorithm
    ; Mark visited cells and carve paths
    RET
GenerateMaze ENDP
```

**Data Structure:**
```
Maze Cell Format (1 byte per cell):
Bits 0-3: Wall flags (North, South, East, West)
Bit 4: Visited flag
Bit 5: Current path flag
Bit 6: AI explored flag
Bit 7: Reserved

Cell Encoding:
  Bit 0 (0x01): North wall
  Bit 1 (0x02): South wall
  Bit 2 (0x04): East wall
  Bit 3 (0x08): West wall
```

**Algorithm:**
1. Initialize grid with all walls present
2. Choose random starting cell, mark as visited
3. While unvisited cells exist:
   - Get current cell's unvisited neighbors
   - If neighbors exist:
     - Choose random neighbor
     - Remove wall between current and neighbor
     - Push current to stack
     - Make neighbor current
   - Else:
     - Pop from stack to backtrack
4. Set start (0,0) and goal (width-1, height-1)

### 2. Rendering Engine

**Purpose:** Display maze and game state in text or graphics mode.

**Interface:**
```assembly
; Input: None (reads from maze buffer)
; Output: Screen updated
RenderFrame PROC
    CALL ClearScreen
    CALL DrawMaze
    CALL DrawPlayer
    CALL DrawAIPath
    CALL DrawUI
    RET
RenderFrame ENDP
```

**Text Mode Implementation:**
- Use BIOS INT 10h for character output
- Character mapping:
  - `█` (0xDB): Wall
  - ` ` (0x20): Path
  - `@` (0x40): Player
  - `*` (0x2A): Goal
  - `.` (0x2E): AI explored
  - `+` (0x2B): AI current path

**VGA Mode Implementation (Optional):**
- Set mode 13h (320×200, 256 colors)
- Each cell = 16×10 pixels
- Color palette:
  - 0x00: Black (walls)
  - 0x0F: White (paths)
  - 0x0E: Yellow (player)
  - 0x0A: Green (goal)
  - 0x09: Blue (AI path)
  - 0x08: Gray (visited)

**Double Buffering:**
```assembly
; Maintain off-screen buffer to prevent flicker
VideoBuffer DB 4000 DUP(0)  ; For text mode

UpdateScreen PROC
    ; Copy VideoBuffer to 0xB800:0000
    PUSH DS
    PUSH ES
    MOV AX, SEG VideoBuffer
    MOV DS, AX
    MOV AX, 0xB800
    MOV ES, AX
    XOR SI, SI
    XOR DI, DI
    MOV CX, 2000  ; 80×25 characters
    REP MOVSW
    POP ES
    POP DS
    RET
UpdateScreen ENDP
```

### 3. Player Controller

**Purpose:** Handle keyboard input and player movement.

**Interface:**
```assembly
; Input: None (reads keyboard)
; Output: Player position updated, AL = key code
GetPlayerInput PROC
    ; Check keyboard buffer (INT 16h)
    ; Return key code or 0 if no input
    RET
GetPlayerInput ENDP

; Input: AL = direction (0=up, 1=down, 2=left, 3=right)
; Output: CF = 1 if collision
MovePlayer PROC
    ; Calculate new position
    ; Check wall collision
    ; Update player position if valid
    ; Trigger voice feedback if collision
    RET
MovePlayer ENDP
```

**Key Mapping:**
```
Arrow Keys / WASD:
  Up/W    : 0x48 / 0x77
  Down/S  : 0x50 / 0x73
  Left/A  : 0x4B / 0x61
  Right/D : 0x4D / 0x64

Special Keys:
  H       : 0x68 (Hint)
  Space   : 0x20 (Toggle AI auto-solve)
  ESC     : 0x1B (Exit)
  R       : 0x72 (Restart/New maze)
```

**Player State:**
```assembly
PlayerState STRUC
    PosX    DB ?    ; Current X coordinate
    PosY    DB ?    ; Current Y coordinate
    Steps   DW ?    ; Total steps taken
    Hints   DB ?    ; Hints used
    Mode    DB ?    ; 0=Manual, 1=AI assist, 2=AI auto
PlayerState ENDS
```

### 4. AI Pathfinding Engine

**Purpose:** Implement multiple search algorithms for maze solving.

**Core Algorithms:**

#### A. Depth-First Search (DFS)
```assembly
DFS_Solve PROC
    ; Initialize stack with start position
    ; While stack not empty:
    ;   Pop current position
    ;   If current == goal: success
    ;   Mark current as visited
    ;   For each unvisited neighbor:
    ;     Push neighbor to stack
    ;     Store parent for path reconstruction
    RET
DFS_Solve ENDP
```

**Stack Structure:**
```assembly
DFSStack DB 800 DUP(?)  ; Max 400 positions × 2 bytes
StackPtr DW 0
```

#### B. Breadth-First Search (BFS)
```assembly
BFS_Solve PROC
    ; Initialize queue with start position
    ; While queue not empty:
    ;   Dequeue current position
    ;   If current == goal: success
    ;   Mark current as visited
    ;   For each unvisited neighbor:
    ;     Enqueue neighbor
    ;     Store parent for path reconstruction
    RET
BFS_Solve ENDP
```

**Queue Structure:**
```assembly
BFSQueue DB 800 DUP(?)
QueueHead DW 0
QueueTail DW 0
```

#### C. A* Algorithm
```assembly
AStar_Solve PROC
    ; Initialize priority queue with start (f=0+h)
    ; While queue not empty:
    ;   Extract node with minimum f-score
    ;   If current == goal: success
    ;   For each neighbor:
    ;     Calculate g = current.g + 1
    ;     Calculate h = Manhattan distance to goal
    ;     Calculate f = g + h
    ;     If neighbor not in queue or better path:
    ;       Update neighbor scores
    ;       Add/update in priority queue
    RET
AStar_Solve ENDP
```

**Heuristic Function (Manhattan Distance):**
```assembly
; Input: AX = x1, BX = y1, CX = x2, DX = y2
; Output: AX = distance
ManhattanDistance PROC
    PUSH BX
    PUSH CX
    SUB AX, CX      ; dx = x1 - x2
    JNS @F
    NEG AX          ; abs(dx)
@@: MOV CX, AX
    POP AX          ; Get y1
    SUB AX, DX      ; dy = y1 - y2
    JNS @F
    NEG AX          ; abs(dy)
@@: ADD AX, CX      ; distance = abs(dx) + abs(dy)
    POP BX
    RET
ManhattanDistance ENDP
```

**Visited Tracking (Bitmasking):**
```assembly
; For 20×20 maze = 400 cells = 50 bytes
VisitedBits DB 50 DUP(0)

; Input: AX = cell index (0-399)
; Output: ZF = 1 if visited
IsVisited PROC
    PUSH BX
    PUSH CX
    MOV BX, AX
    SHR BX, 3       ; Byte index = cell / 8
    MOV CL, AL
    AND CL, 7       ; Bit index = cell % 8
    MOV AL, 1
    SHL AL, CL      ; Create bit mask
    TEST VisitedBits[BX], AL
    POP CX
    POP BX
    RET
IsVisited ENDP
```

### 5. Voice Assistant Module

**Purpose:** Provide contextual audio/text feedback to player.

**Interface:**
```assembly
; Input: AL = message ID
; Output: Message displayed/played
VoiceOutput PROC
    ; Look up message string
    ; Display on screen
    ; If audio available, play WAV sample
    RET
VoiceOutput ENDP
```

**Message Database:**
```assembly
VoiceMessages:
    DB "Warning: Dead end ahead!", 0
    DB "Almost there! Move right.", 0
    DB "Almost there! Move left.", 0
    DB "Analyzing shortest path...", 0
    DB "Go right", 0
    DB "Go left", 0
    DB "Go up", 0
    DB "Go down", 0
    DB "Try another direction", 0
    DB "Path found!", 0
    DB "Maze solved!", 0

MessageOffsets DW 11 DUP(?)  ; Pointers to each message
```

**Context Detection:**
```assembly
AnalyzePlayerContext PROC
    ; Check if player near dead end (3 walls)
    ; Check if player near goal (distance < 3)
    ; Check if player in loop (visited recently)
    ; Return appropriate message ID in AL
    RET
AnalyzePlayerContext ENDP
```

**Audio Playback (Optional):**
```assembly
; Simple PC Speaker beep for feedback
PlayBeep PROC
    ; Input: AX = frequency, BX = duration
    ; Use INT 15h or direct port access (0x61, 0x43, 0x42)
    RET
PlayBeep ENDP
```

### 6. Game Mode Manager

**Purpose:** Control game flow and mode switching.

**State Machine:**
```
States:
  0: MENU        - Configuration screen
  1: PLAYING     - Manual player mode
  2: AI_ASSIST   - Player with hints
  3: AI_SOLVE    - Auto-solve animation
  4: PAUSED      - Game paused
  5: COMPLETED   - Maze solved
  6: EXIT        - Cleanup and exit
```

**Interface:**
```assembly
GameState DB 0

; Input: AL = new state
; Output: State changed, screen updated
ChangeGameState PROC
    MOV GameState, AL
    CALL InitializeState
    RET
ChangeGameState ENDP
```

### 7. Logger and Debug System

**Purpose:** Track performance metrics and debug information.

**Data Structure:**
```assembly
DebugLog STRUC
    AlgorithmUsed   DB ?    ; 0=DFS, 1=BFS, 2=A*
    NodesExplored   DW ?    ; Total nodes visited
    PathLength      DW ?    ; Solution path length
    TimeElapsed     DD ?    ; CPU cycles or timer ticks
    PlayerSteps     DW ?    ; Steps taken by player
    HintsUsed       DB ?    ; Number of hints requested
DebugLog ENDS
```

**Performance Measurement:**
```assembly
; Use BIOS timer (INT 1Ah) for timing
StartTimer PROC
    PUSH AX
    PUSH CX
    PUSH DX
    MOV AH, 0
    INT 1Ah         ; Get tick count in CX:DX
    MOV WORD PTR StartTime, DX
    MOV WORD PTR StartTime+2, CX
    POP DX
    POP CX
    POP AX
    RET
StartTimer ENDP
```

## Data Models

### Maze Grid Model
```assembly
MAZE_MAX_SIZE EQU 20

MazeData STRUC
    Width       DB ?
    Height      DB ?
    StartX      DB ?
    StartY      DB ?
    GoalX       DB ?
    GoalY       DB ?
    Grid        DB MAZE_MAX_SIZE * MAZE_MAX_SIZE DUP(?)
MazeData ENDS
```

### AI Path Model
```assembly
PathNode STRUC
    X           DB ?
    Y           DB ?
    ParentIdx   DW ?    ; Index of parent node
    GScore      DW ?    ; Cost from start (A*)
    FScore      DW ?    ; Total cost (A*)
PathNode ENDS

PathBuffer PathNode 400 DUP(<>)  ; Max nodes
```

## Error Handling

### Error Codes
```assembly
ERR_NONE            EQU 0
ERR_MEMORY          EQU 1
ERR_INVALID_SIZE    EQU 2
ERR_NO_SOLUTION     EQU 3
ERR_STACK_OVERFLOW  EQU 4
ERR_KEYBOARD        EQU 5
```

### Error Handler
```assembly
HandleError PROC
    ; Input: AL = error code
    ; Display error message
    ; Log error details
    ; Cleanup resources
    ; Exit gracefully
    MOV AH, 4Ch
    INT 21h
HandleError ENDP
```

### Validation
- Check maze dimensions before generation (10-20 range)
- Validate stack/queue bounds before push/enqueue
- Verify memory allocation success
- Check for infinite loops in pathfinding (max iterations)

## Testing Strategy

### Unit Testing Approach

**1. Maze Generation Tests**
- Generate 100 mazes, verify all have valid paths
- Test boundary conditions (10×10, 20×20)
- Verify wall encoding correctness
- Check start/goal placement

**2. Pathfinding Algorithm Tests**
- Create known mazes with predetermined solutions
- Verify DFS finds a solution (not necessarily shortest)
- Verify BFS finds shortest path
- Verify A* finds optimal path with fewer nodes than BFS
- Test with no-solution mazes (should detect and report)

**3. Collision Detection Tests**
- Test all 4 directions against walls
- Test boundary collisions
- Verify player cannot move through walls

**4. Performance Tests**
- Measure cycles per frame
- Measure algorithm execution time
- Test with maximum maze size (20×20)
- Verify no memory leaks or corruption

### Integration Testing

**Test Scenarios:**
1. Complete game flow: Menu → Play → Solve → Exit
2. Mode switching: Manual → AI Assist → Auto-solve
3. Hint system: Request hint in various positions
4. Voice feedback: Trigger all message types
5. Restart: Generate new maze without restart

### Manual Testing Checklist
- [ ] Maze displays correctly in text mode
- [ ] Player movement responds to all keys
- [ ] AI solves maze successfully with each algorithm
- [ ] Voice messages appear at appropriate times
- [ ] Performance is smooth (no lag)
- [ ] Game exits cleanly without hanging
- [ ] All error conditions handled gracefully

## Performance Optimization Techniques

### 1. Memory Optimization
- Use bit-packing for wall data (4 bits per cell)
- Use bitmasks for visited flags (1 bit per cell)
- Reuse buffers between algorithm runs
- Minimize data segment size

### 2. CPU Optimization
- Use registers for frequently accessed variables
- Minimize memory access in inner loops
- Use bit shifts instead of multiplication/division
- Unroll critical loops where beneficial
- Use lookup tables for repeated calculations

### 3. Rendering Optimization
- Only redraw changed cells (dirty rectangle)
- Use double buffering to prevent flicker
- Batch character writes
- Minimize BIOS calls in inner loops

### 4. Algorithm Optimization
- Early termination when goal found
- Prune impossible paths in A*
- Use efficient data structures (circular queue for BFS)
- Cache heuristic calculations

## Platform-Specific Considerations

### DOS/DOSBox Environment
- Real mode: 16-bit addressing, 64KB segments
- Direct hardware access available
- BIOS interrupts for I/O
- No memory protection
- Single-threaded execution

### Required BIOS/DOS Interrupts
```assembly
INT 10h - Video Services
  AH=00h: Set video mode
  AH=02h: Set cursor position
  AH=09h: Write character and attribute
  AH=0Eh: Teletype output

INT 16h - Keyboard Services
  AH=00h: Read keystroke
  AH=01h: Check for keystroke

INT 1Ah - Time Services
  AH=00h: Get system time

INT 21h - DOS Services
  AH=4Ch: Terminate program
```

### Assembly Syntax (MASM)
```assembly
.MODEL SMALL
.STACK 1024
.DATA
    ; Data declarations
.CODE
MAIN PROC
    MOV AX, @DATA
    MOV DS, AX
    ; Program code
    MOV AH, 4Ch
    INT 21h
MAIN ENDP
END MAIN
```

## Build and Deployment

### Build Process
```batch
REM Assemble
MASM /Zi maze.asm;

REM Link
LINK maze.obj;

REM Run in DOSBox
dosbox maze.exe
```

### File Structure
```
maze-solver-game/
├── src/
│   ├── main.asm          # Entry point and main loop
│   ├── maze.asm          # Maze generation
│   ├── render.asm        # Rendering engine
│   ├── player.asm        # Player controller
│   ├── ai.asm            # AI pathfinding
│   ├── voice.asm         # Voice assistant
│   ├── utils.asm         # Utility functions
│   └── data.asm          # Data definitions
├── assets/
│   └── sounds/           # Optional WAV files
├── docs/
│   ├── requirements.md
│   ├── design.md
│   └── tasks.md
└── README.md
```

## Future Enhancement Considerations

### Extensibility Points
1. **Algorithm Plugins:** Design allows adding new pathfinding algorithms
2. **Rendering Modes:** Abstract rendering interface supports multiple display modes
3. **Input Methods:** Controller interface can support mouse or joystick
4. **Audio System:** Voice module can be extended with real audio playback
5. **Maze Algorithms:** Generator can support different maze types (Prim's, Kruskal's)

### Scalability
- Current design supports up to 20×20 mazes
- Can be extended to larger mazes with memory model changes
- Algorithm implementations are size-independent
- Rendering can be optimized for larger displays
