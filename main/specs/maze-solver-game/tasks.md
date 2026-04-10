# Implementation Plan

- [x] 1. Set up project structure and core data definitions





  - Create main.asm with program entry point and DOS model declarations
  - Define all data structures (MazeData, PlayerState, PathNode, DebugLog)
  - Create constant definitions (maze sizes, error codes, key mappings)
  - Set up memory segments (code, data, stack) with appropriate sizes
  - _Requirements: 9.5_

- [x] 2. Implement maze data structure and memory management



  - [x] 2.1 Create maze grid storage with bit-packed wall encoding


    - Implement cell structure with 4-bit wall flags
    - Write procedures to set/get wall states for each direction
    - Create bitmask array for visited cell tracking (50 bytes for 400 cells)
    - Write IsVisited and MarkVisited procedures using bit manipulation
    - _Requirements: 1.2, 1.3, 7.3_


  - [x] 2.2 Implement maze initialization and validation

    - Write InitializeMaze procedure to set all walls and clear flags
    - Create ValidateMazeSize procedure to check 10×10 to 20×20 range
    - Implement SetStartGoal procedure to mark entry and exit points
    - Write unit test code to verify maze structure integrity
    - _Requirements: 1.4, 10.3_

- [x] 3. Implement maze generation algorithm




  - [x] 3.1 Create recursive backtracking maze generator


    - Implement GenerateMaze procedure with width/height parameters
    - Write GetUnvisitedNeighbors function to find adjacent cells
    - Create RemoveWall procedure to carve paths between cells
    - Implement stack-based backtracking using DFS approach
    - Add random number generator for neighbor selection
    - _Requirements: 1.1, 1.5_

  - [x] 3.2 Add maze generation validation and retry logic


    - Implement PathExists procedure to verify start-to-goal connectivity
    - Add retry mechanism (up to 3 attempts) if generation fails
    - Write test cases with known maze configurations
    - Verify generated mazes always have valid solutions
    - _Requirements: 1.5, 10.3_

- [x] 4. Implement basic rendering engine (text mode)




  - [x] 4.1 Create screen buffer and character output procedures


    - Allocate VideoBuffer (4000 bytes for 80×25 text mode)
    - Write ClearScreen procedure using BIOS INT 10h
    - Implement WriteChar procedure for positioned character output
    - Create SetCursorPosition wrapper for BIOS INT 10h AH=02h
    - _Requirements: 2.1, 2.5_

  - [x] 4.2 Implement maze rendering with ASCII characters


    - Write DrawMaze procedure to iterate through grid cells
    - Map wall configurations to ASCII characters (█ for walls, space for paths)
    - Implement color attribute handling for different cell types
    - Add DrawPlayer procedure to display player position (@)
    - Add DrawGoal procedure to display goal position (*)
    - _Requirements: 2.1, 2.2, 2.4_

  - [x] 4.3 Add double buffering for flicker-free rendering


    - Implement UpdateScreen procedure to copy buffer to video memory (0xB800)
    - Use REP MOVSW for fast memory transfer
    - Write RenderFrame procedure to orchestrate all drawing operations
    - Test rendering performance with full 20×20 maze
    - _Requirements: 2.5, 7.2_

- [x] 5. Implement player input and movement system




  - [x] 5.1 Create keyboard input handler


    - Write GetPlayerInput procedure using BIOS INT 16h
    - Implement key code mapping for arrow keys and WASD
    - Add special key detection (H for hint, Space for AI, ESC for exit, R for restart)
    - Create non-blocking input check (INT 16h AH=01h)
    - _Requirements: 3.1, 3.5_

  - [x] 5.2 Implement player movement and collision detection


    - Write MovePlayer procedure with direction parameter
    - Implement CheckCollision function to test wall presence
    - Update PlayerState structure (PosX, PosY, Steps)
    - Add boundary checking to prevent out-of-bounds movement
    - Increment step counter on successful moves
    - _Requirements: 3.1, 3.2, 3.6_

  - [x] 5.3 Add goal detection and win condition


    - Write CheckGoalReached procedure comparing player position to goal
    - Implement DisplayWinMessage procedure with statistics
    - Show total steps, hints used, and time elapsed
    - Add prompt to restart or exit after winning
    - _Requirements: 3.3_

- [x] 6. Implement AI pathfinding - Depth-First Search (DFS)




















  - [x] 6.1 Create DFS stack data structure and operations

    - Allocate DFSStack buffer (800 bytes)
    - Write PushStack and PopStack procedures with overflow checking
    - Implement IsStackEmpty function
    - Add stack pointer management (StackPtr variable)
    - _Requirements: 4.1, 7.4, 10.4_


  - [x] 6.2 Implement DFS solving algorithm


    - Write DFS_Solve procedure with start/goal parameters
    - Implement main DFS loop: pop, check goal, mark visited, push neighbors
    - Create GetNeighbors function to find valid adjacent cells
    - Store parent pointers for path reconstruction
    - Add maximum iteration limit to prevent infinite loops
    - _Requirements: 4.1, 4.4, 10.4_


  - [x] 6.3 Add path reconstruction and visualization


    - Write ReconstructPath procedure using parent pointers
    - Mark solution path cells in maze grid
    - Implement step-by-step animation with delay
    - Display path length and nodes explored
    - _Requirements: 4.4, 4.6, 8.4_

- [x] 7. Implement AI pathfinding - Breadth-First Search (BFS)






  - [x] 7.1 Create BFS queue data structure and operations

    - Allocate BFSQueue buffer (800 bytes)
    - Write Enqueue and Dequeue procedures with circular buffer logic
    - Implement IsQueueEmpty and IsQueueFull functions
    - Manage QueueHead and QueueTail pointers
    - _Requirements: 4.2, 7.4_


  - [x] 7.2 Implement BFS solving algorithm

    - Write BFS_Solve procedure with start/goal parameters
    - Implement main BFS loop: dequeue, check goal, mark visited, enqueue neighbors
    - Reuse GetNeighbors function from DFS implementation
    - Store parent pointers for shortest path reconstruction
    - Add iteration limit for safety
    - _Requirements: 4.2, 4.4_


  - [x] 7.3 Add BFS path visualization and comparison

    - Reuse ReconstructPath procedure for BFS results
    - Display BFS-specific statistics (guaranteed shortest path)
    - Implement side-by-side comparison mode (DFS vs BFS)
    - Show nodes explored difference between algorithms
    - _Requirements: 4.4, 4.6, 8.4_

- [x] 8. Implement AI pathfinding - A* Algorithm








  - [x] 8.1 Create priority queue for A* open set

    - Allocate AStarQueue with f-score sorting
    - Write InsertPriorityQueue procedure maintaining sorted order
    - Implement ExtractMin function to get lowest f-score node
    - Create UpdatePriority procedure for existing nodes
    - _Requirements: 4.3, 7.4_


  - [x] 8.2 Implement Manhattan distance heuristic

    - Write ManhattanDistance function with x1,y1,x2,y2 parameters
    - Calculate absolute differences: |x1-x2| + |y1-y2|
    - Optimize using bit shifts and conditional jumps
    - Create unit tests with known distance values
    - _Requirements: 4.3_



  - [x] 8.3 Implement A* solving algorithm



    - Write AStar_Solve procedure with start/goal parameters
    - Initialize start node with g=0, h=heuristic, f=g+h
    - Implement main A* loop: extract min, check goal, process neighbors
    - Calculate g-score (current.g + 1) and f-score (g + h) for neighbors
    - Update or insert neighbors in priority queue
    - Store parent pointers for path reconstruction

    - _Requirements: 4.3, 4.4, 4.5_

  - [x] 8.4 Add A* visualization and performance metrics

    - Display explored nodes with different color/character
    - Show f-score, g-score, h-score for current node (debug mode)
    - Compare A* performance with DFS and BFS
    - Verify A* explores fewer nodes than BFS for same optimal path
    - _Requirements: 4.4, 4.6, 8.4_

- [x] 9. Implement algorithm selection and mode management




  - [x] 9.1 Create game state machine


    - Define GameState variable with state codes (MENU, PLAYING, AI_SOLVE, etc.)
    - Write ChangeGameState procedure to handle state transitions
    - Implement InitializeState procedure for state-specific setup
    - Add state validation to prevent invalid transitions
    - _Requirements: 6.1, 6.4_

  - [x] 9.2 Implement configuration menu

    - Write DisplayMenu procedure showing maze size options
    - Add algorithm selection menu (DFS, BFS, A*)
    - Implement display mode selection (text/graphics)
    - Create GetMenuSelection procedure for user input
    - Store configuration in global variables
    - _Requirements: 9.1, 9.2, 9.3, 9.4_

  - [x] 9.3 Add mode switching during gameplay

    - Write ToggleAIMode procedure (manual → AI assist → auto-solve)
    - Implement PreserveGameState to save maze and player position
    - Add visual indicator showing current mode on screen
    - Allow seamless switching without losing progress
    - _Requirements: 6.2, 6.3, 6.4, 6.5_

- [x] 10. Implement voice assistant system




  - [x] 10.1 Create message database and display system


    - Define VoiceMessages array with all message strings
    - Create MessageOffsets lookup table for fast access
    - Write VoiceOutput procedure with message ID parameter
    - Implement DisplayMessage to show text at fixed screen position
    - Add message timeout/clearing mechanism
    - _Requirements: 5.1, 5.2, 5.3, 5.4, 5.5_

  - [x] 10.2 Implement context analysis for smart hints


    - Write AnalyzePlayerContext procedure
    - Detect dead ends by counting walls around player (3+ walls)
    - Calculate distance to goal using Manhattan distance
    - Detect loops by checking recent position history
    - Return appropriate message ID based on context
    - _Requirements: 5.1, 5.2, 5.4_

  - [x] 10.3 Add AI decision explanation system


    - Write ExplainAIDecision procedure
    - Generate messages describing why AI chose a direction
    - Show heuristic values for A* decisions
    - Display "Backtracking" message when DFS backtracks
    - Explain "Exploring level X" for BFS breadth levels
    - _Requirements: 5.7_

  - [x] 10.4 Implement hint system for manual mode


    - Write GetHint procedure that runs AI algorithm partially
    - Show next best move without revealing full solution
    - Increment hint counter in PlayerState
    - Display hint message with directional guidance
    - Add cooldown to prevent hint spam
    - _Requirements: 3.4, 6.5_

- [x] 11. Implement optional PC Speaker audio feedback






  - [x] 11.1 Create basic sound generation procedures

    - Write PlayBeep procedure with frequency and duration parameters
    - Use port I/O (ports 0x61, 0x43, 0x42) for PC Speaker control
    - Implement delay loop for sound duration
    - Create sound effect constants (move, collision, win, hint)
    - _Requirements: 5.6_


  - [x] 11.2 Add sound effects to game events

    - Play short beep on successful player movement
    - Play different tone on wall collision
    - Play victory melody when goal reached
    - Play notification sound when hint displayed
    - Add option to mute sounds in configuration
    - _Requirements: 5.6, 3.6_

- [x] 12. Implement logging and debug system






  - [x] 12.1 Create debug log data structure and procedures

    - Define DebugLog structure with all metrics fields
    - Write InitializeLog procedure to clear log data
    - Implement LogEvent procedure to record events
    - Create UpdateMetrics procedure for real-time stats
    - _Requirements: 8.1, 8.2, 8.3_


  - [x] 12.2 Add performance measurement

    - Write StartTimer procedure using BIOS INT 1Ah
    - Implement StopTimer and CalculateElapsed procedures
    - Count nodes explored during pathfinding
    - Track path length and player steps
    - Record algorithm type used
    - _Requirements: 8.4, 7.2_


  - [x] 12.3 Implement debug display mode

    - Write DisplayDebugInfo procedure
    - Show real-time algorithm state (current node, queue size)
    - Display performance metrics on screen
    - Add toggle key (D) to enable/disable debug mode
    - Show memory usage statistics
    - _Requirements: 8.5_

- [x] 13. Implement error handling and validation






  - [x] 13.1 Create error handling framework

    - Define error code constants (ERR_MEMORY, ERR_INVALID_SIZE, etc.)
    - Write HandleError procedure with error code parameter
    - Implement DisplayErrorMessage for user-friendly messages
    - Add cleanup procedures for graceful exit
    - Log error details before termination
    - _Requirements: 10.1, 10.5_


  - [x] 13.2 Add input validation


    - Write ValidateInput procedure for menu selections
    - Check maze size bounds (10-20) before generation
    - Validate algorithm selection (0-2 range)
    - Ignore invalid key presses during gameplay
    - Add error messages for invalid inputs
    - _Requirements: 10.2, 9.2_


  - [x] 13.3 Add runtime safety checks


    - Implement stack overflow detection in Push operations
    - Add queue full/empty checks in Enqueue/Dequeue
    - Verify array bounds before memory access
    - Add iteration limits to prevent infinite loops
    - Check memory allocation success
    - _Requirements: 10.4, 7.4_

- [x] 14. Implement main game loop and integration




  - [x] 14.1 Create main game loop structure


    - Write MAIN procedure with initialization sequence
    - Implement game loop: input → update → AI → render
    - Add frame timing to maintain consistent speed
    - Handle state transitions within loop
    - Implement clean exit on ESC key
    - _Requirements: 6.1, 9.5_

  - [x] 14.2 Integrate all modules


    - Wire maze generator to game initialization
    - Connect player controller to movement system
    - Link AI solver to auto-solve mode
    - Integrate voice assistant with game events
    - Connect debug logger to all operations
    - _Requirements: 6.4, 9.5_

  - [x] 14.3 Add restart and new maze functionality


    - Write RestartGame procedure to reset player position
    - Implement NewMaze procedure to generate fresh maze
    - Preserve configuration settings across restarts
    - Clear all state variables and buffers
    - Reset timers and counters
    - _Requirements: 6.4_

- [x] 15. Implement optional VGA graphics mode




  - [x] 15.1 Create VGA mode initialization


    - Write SetVGAMode procedure (mode 13h: 320×200)
    - Allocate off-screen buffer for double buffering
    - Implement pixel plotting procedure (x, y, color)
    - Create color palette definitions
    - _Requirements: 2.3_

  - [x] 15.2 Implement graphical maze rendering

    - Write DrawMazeVGA procedure with pixel-based cells
    - Render each cell as 16×10 pixel block
    - Draw walls as filled rectangles
    - Draw player as colored circle or sprite
    - Draw AI path as colored line
    - _Requirements: 2.3, 2.4_

  - [x] 15.3 Add VGA buffer management

    - Implement CopyBufferToVGA procedure
    - Use direct memory writes to 0xA000 segment
    - Optimize with REP STOSB for filled areas
    - Add dirty rectangle tracking for partial updates
    - _Requirements: 2.5, 7.2_

- [x] 16. Create comprehensive test suite






  - [x] 16.1 Write unit tests for core functions

    - Test maze generation with various sizes
    - Verify wall encoding/decoding correctness
    - Test collision detection in all directions
    - Validate pathfinding algorithms with known mazes
    - Test Manhattan distance calculation
    - _Requirements: 1.1, 1.2, 1.3, 4.1, 4.2, 4.3_

  - [x] 16.2 Create integration test scenarios

    - Test complete game flow: menu → play → solve → exit
    - Verify mode switching preserves game state
    - Test hint system in various maze positions
    - Validate voice messages trigger correctly
    - Test restart and new maze generation
    - _Requirements: 6.1, 6.2, 6.3, 6.4, 3.4, 5.1_


  - [x] 16.3 Perform performance and stress testing
    - Test with maximum maze size (20×20)
    - Measure frame rate and rendering performance
    - Verify no memory leaks after multiple restarts
    - Test all three algorithms on complex mazes
    - Validate error handling under failure conditions
    - _Requirements: 7.1, 7.2, 7.3, 10.1, 10.3, 10.4_

- [x] 17. Create build system and documentation





  - [x] 17.1 Write build scripts


    - Create build.bat for MASM assembly and linking
    - Add dosbox.conf for DOSBox configuration
    - Write run.bat to launch game in DOSBox
    - Add clean.bat to remove build artifacts
    - _Requirements: 9.5_

  - [x] 17.2 Create user documentation


    - Write README.md with project overview
    - Document keyboard controls and game modes
    - Explain AI algorithms in simple terms
    - Add screenshots or ASCII art examples
    - Include build and run instructions
    - _Requirements: 9.1, 9.2, 9.3, 9.4_

  - [x] 17.3 Create developer documentation


    - Document code structure and module organization
    - Explain data structures and memory layout
    - Add inline comments to complex algorithms
    - Create architecture diagrams
    - Document all procedures with input/output specifications
    - _Requirements: 8.5_

- [x] 18. Final polish and optimization





  - [x] 18.1 Optimize critical code paths


    - Profile rendering loop and optimize bottlenecks
    - Use lookup tables for repeated calculations
    - Optimize inner loops with register usage
    - Minimize memory access in hot paths
    - Use bit shifts instead of multiply/divide where possible
    - _Requirements: 7.1, 7.2_

  - [x] 18.2 Improve user experience


    - Add smooth animations for AI solving
    - Implement adjustable AI speed (slow/medium/fast)
    - Add visual feedback for all interactions
    - Improve menu aesthetics with borders and colors
    - Add game statistics summary screen
    - _Requirements: 4.4, 6.3_

  - [x] 18.3 Final testing and bug fixes



    - Perform complete playthrough testing
    - Fix any discovered bugs or edge cases
    - Verify all requirements are met
    - Test on actual DOS hardware if available
    - Validate DOSBox compatibility
    - _Requirements: 10.1, 10.2, 10.3, 10.4, 10.5_
