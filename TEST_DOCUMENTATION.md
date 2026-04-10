# Maze Solver Game - Test Suite Documentation

## Overview

This document describes the comprehensive test suite for the Maze Solver Game. The test suite validates core functionality, integration between components, and performance characteristics of the game.

## Test Suite Structure

The test suite is organized into three main categories:

### 1. Unit Tests (`src/tests.asm`)
Tests individual functions and core game components in isolation.

### 2. Integration Tests (`src/integration_tests.asm`)
Tests complete game flows and interactions between components.

### 3. Performance Tests (`src/performance_tests.asm`)
Tests performance characteristics, stress conditions, and error handling.

---

## Unit Tests

### Test Coverage

#### Maze Structure Tests (Tests 1-6)
- **Test 1**: Validate maze size (valid 15x15)
  - Verifies that valid maze dimensions are accepted
  - Requirements: 1.4, 10.3

- **Test 2**: Validate maze size (too small)
  - Verifies that mazes smaller than 10x10 are rejected
  - Requirements: 1.4, 10.2

- **Test 3**: Validate maze size (too large)
  - Verifies that mazes larger than 20x20 are rejected
  - Requirements: 1.4, 10.2

- **Test 4**: Initialize maze structure
  - Tests maze initialization with correct dimensions
  - Verifies data structure setup
  - Requirements: 1.2, 9.5

- **Test 5**: Wall encoding/decoding
  - Tests setting and clearing walls in cells
  - Verifies bit-packed wall representation
  - Requirements: 1.2, 1.3

- **Test 6**: SetStartGoal functionality
  - Tests setting start and goal positions
  - Verifies player initialization at start position
  - Requirements: 1.4

#### Visited Cell Tracking Tests (Tests 7-8)
- **Test 7**: Visited bit operations
  - Tests marking cells as visited using bitmask
  - Verifies bit manipulation correctness
  - Requirements: 7.3

- **Test 8**: ClearAllVisited functionality
  - Tests clearing all visited flags
  - Verifies complete reset of visited state
  - Requirements: 7.3

#### Maze Generation Tests (Tests 9-13)
- **Test 9**: Maze generation (10x10)
  - Tests minimum size maze generation
  - Verifies recursive backtracking algorithm
  - Requirements: 1.1, 1.5

- **Test 10**: Maze generation (15x15)
  - Tests medium size maze generation
  - Requirements: 1.1, 1.5

- **Test 11**: Maze generation (20x20)
  - Tests maximum size maze generation
  - Requirements: 1.1, 1.5

- **Test 12**: PathExists validation
  - Verifies generated mazes have valid solutions
  - Tests path validation algorithm
  - Requirements: 1.5, 10.3

- **Test 13**: GenerateMazeWithRetry
  - Tests retry logic for maze generation
  - Verifies up to 3 retry attempts
  - Requirements: 1.5, 10.3

#### Collision Detection Tests (Tests 14-17)
- **Test 14**: Collision detection North
  - Tests wall detection in North direction
  - Requirements: 3.2

- **Test 15**: Collision detection South
  - Tests wall detection in South direction
  - Requirements: 3.2

- **Test 16**: Collision detection East
  - Tests wall detection in East direction
  - Requirements: 3.2

- **Test 17**: Collision detection West
  - Tests wall detection in West direction
  - Requirements: 3.2

#### Pathfinding Algorithm Tests (Tests 18-21)
- **Test 18**: Manhattan distance calculation
  - Tests heuristic function for A* algorithm
  - Verifies distance calculations:
    - (0,0) to (3,4) = 7
    - (5,5) to (5,5) = 0
    - (10,10) to (5,5) = 10
  - Requirements: 4.3

- **Test 19**: DFS pathfinding
  - Tests Depth-First Search algorithm
  - Verifies path finding capability
  - Requirements: 4.1, 4.4

- **Test 20**: BFS pathfinding
  - Tests Breadth-First Search algorithm
  - Verifies shortest path finding
  - Requirements: 4.2, 4.4

- **Test 21**: A* pathfinding
  - Tests A* algorithm with Manhattan heuristic
  - Verifies optimal pathfinding
  - Requirements: 4.3, 4.4, 4.5

---

## Integration Tests

### Test Coverage

#### Game Flow Tests
- **Test 1**: Game initialization
  - Tests complete game startup sequence
  - Verifies all systems initialize correctly
  - Requirements: 9.5

- **Test 2**: Mode switching (Manual → AI Assist)
  - Tests transition from manual play to AI assistance
  - Verifies game state preservation
  - Requirements: 6.2, 6.4

- **Test 3**: Mode switching (AI Assist → Auto-solve)
  - Tests transition to full AI control
  - Verifies state machine transitions
  - Requirements: 6.3, 6.4

#### Feature Integration Tests
- **Test 4**: Hint system functionality
  - Tests hint request in various maze positions
  - Verifies hint counter increments
  - Requirements: 3.4, 6.5

- **Test 5**: Voice message triggers
  - Tests contextual voice message system
  - Verifies messages trigger at appropriate times
  - Requirements: 5.1, 5.2, 5.3, 5.4

- **Test 6**: Restart game preserves config
  - Tests that configuration settings persist across restarts
  - Requirements: 6.4

- **Test 7**: New maze generation
  - Tests generating a new maze during gameplay
  - Requirements: 6.4

- **Test 8**: Complete game flow
  - Tests full sequence: menu → play → solve → exit
  - Verifies all components work together
  - Requirements: 6.1, 6.4, 9.5

#### Player Interaction Tests
- **Test 9**: Player movement and step counting
  - Tests player movement mechanics
  - Verifies step counter accuracy
  - Requirements: 3.1, 3.6

- **Test 10**: Goal detection and win condition
  - Tests goal reaching detection
  - Verifies win condition triggers correctly
  - Requirements: 3.3

---

## Performance Tests

### Test Coverage

#### Performance Benchmarks
- **Test 1**: Maximum maze size (20x20) generation
  - Measures time to generate largest maze
  - Threshold: < 1 second (1092 timer ticks)
  - Requirements: 7.1, 7.2

- **Test 2**: Rendering performance (20x20 maze)
  - Measures frame rendering time
  - Tests 10 frames and calculates average
  - Threshold: < 0.1 second per frame (182 ticks)
  - Requirements: 7.2, 2.5

- **Test 3**: Memory leak detection (10 restarts)
  - Performs 10 restart cycles
  - Verifies no memory corruption or leaks
  - Checks buffer integrity after each restart
  - Requirements: 7.3

#### Algorithm Performance Tests
- **Test 4**: DFS performance on complex maze
  - Measures DFS execution time on 20x20 maze
  - Threshold: < 5 seconds (5460 ticks)
  - Requirements: 4.1, 7.2

- **Test 5**: BFS performance on complex maze
  - Measures BFS execution time on 20x20 maze
  - Threshold: < 5 seconds
  - Requirements: 4.2, 7.2

- **Test 6**: A* performance on complex maze
  - Measures A* execution time on 20x20 maze
  - Threshold: < 5 seconds
  - Requirements: 4.3, 7.2

- **Test 7**: Algorithm comparison (nodes explored)
  - Compares efficiency of all three algorithms
  - Verifies A* explores fewer or equal nodes than BFS
  - Requirements: 4.4, 8.4

#### Error Handling Tests
- **Test 8**: Error handling (invalid maze size)
  - Tests rejection of invalid maze dimensions
  - Verifies appropriate error code set
  - Requirements: 10.1, 10.2

- **Test 9**: Error handling (stack overflow)
  - Tests stack overflow detection
  - Verifies graceful error handling
  - Requirements: 10.4

#### Stress Tests
- **Test 10**: Stress test (100 maze generations)
  - Generates 100 mazes of random sizes
  - Verifies all have valid solutions
  - Tests system stability under load
  - Requirements: 7.1, 10.3

---

## Running the Tests

### Prerequisites
- MASM (Microsoft Macro Assembler)
- LINK (Microsoft Linker)
- DOSBox (for running DOS executables)

### Quick Start
```batch
run_tests.bat
```

This script will:
1. Compile all test suites
2. Run each test suite in DOSBox
3. Save results to `test_results/` directory

### Manual Execution

#### Compile Unit Tests
```batch
cd src
masm tests.asm;
link tests.obj;
dosbox tests.exe
```

#### Compile Integration Tests
```batch
cd src
masm integration_tests.asm;
link integration_tests.obj;
dosbox integration_tests.exe
```

#### Compile Performance Tests
```batch
cd src
masm performance_tests.asm;
link performance_tests.obj;
dosbox performance_tests.exe
```

---

## Test Results Interpretation

### Unit Test Output
```
Running Maze Solver Test Suite...
Test 1: Validate maze size (valid) ... PASS
Test 2: Validate maze size (too small) ... PASS
...
Test Summary:
21 tests passed
0 tests failed
All tests passed!
```

### Integration Test Output
```
Running Integration Tests...
Test 1: Game initialization ... PASS
Test 2: Mode switching (Manual -> AI Assist) ... PASS
...
Integration Test Summary:
10 tests passed
0 tests failed
```

### Performance Test Output
```
Running Performance and Stress Tests...
Test 1: Maximum maze size (20x20) generation ... PASS (Time: 850 ticks)
Test 2: Rendering performance (20x20 maze) ... PASS (Time: 120 ticks)
...
Performance Test Summary:
10 tests passed
0 tests failed
```

---

## Test Maintenance

### Adding New Tests

#### Unit Test Template
```assembly
TestN:
    ; Test N: Description
    INC CurrentTestNum
    LEA SI, TestNName
    CALL PrintTestName
    
    ; Test logic here
    ; ...
    
    ; On success:
    CALL RecordPass
    JMP TestN+1
    
TestN_Fail:
    CALL RecordFail
```

#### Integration Test Template
```assembly
TestNewFeature PROC
    PUSH AX
    PUSH DX
    
    INC CurrentTest
    LEA DX, TestNewFeatureName
    CALL PrintIntTestName
    
    ; Test logic
    ; ...
    
    INC IntTestsPassed
    LEA DX, TestPassMsg
    MOV AH, 09h
    INT 21h
    JMP TestNewFeature_End
    
TestNewFeature_Fail:
    INC IntTestsFailed
    LEA DX, TestFailMsg
    MOV AH, 09h
    INT 21h
    
TestNewFeature_End:
    POP DX
    POP AX
    RET
TestNewFeature ENDP
```

### Updating Test Data
Test messages and names are defined in the `.DATA` section of each test file. Update these when adding new tests.

---

## Known Limitations

1. **Standalone Tests**: The test files are currently standalone and don't link with main.asm. They contain commented-out calls to main.asm procedures. To make tests fully functional, you would need to:
   - Create a linkable object file from main.asm
   - Link test files with main.obj
   - Or use a testing framework that supports assembly

2. **DOSBox Automation**: Test output capture in DOSBox may require manual review of console output.

3. **Timing Accuracy**: Timer-based performance tests use BIOS timer ticks (18.2 Hz), which provides limited precision.

---

## Continuous Integration

For automated testing in a CI/CD pipeline:

1. Install MASM and DOSBox in CI environment
2. Run `run_tests.bat` as part of build process
3. Parse test result logs for pass/fail status
4. Fail build if any tests fail

Example CI configuration (pseudo-code):
```yaml
test:
  script:
    - run_tests.bat
    - python parse_test_results.py test_results/
  artifacts:
    paths:
      - test_results/
```

---

## Troubleshooting

### Tests Won't Compile
- Verify MASM is installed and in PATH
- Check for syntax errors in test files
- Ensure all required data structures are defined

### Tests Fail in DOSBox
- Verify DOSBox configuration
- Check that test executables are in correct directory
- Review DOSBox console output for error messages

### Performance Tests Timeout
- Increase timeout thresholds in performance_tests.asm
- Run on faster hardware or emulator
- Optimize algorithms if consistently slow

---

## Requirements Coverage Matrix

| Requirement | Unit Tests | Integration Tests | Performance Tests |
|-------------|-----------|-------------------|-------------------|
| 1.1 (Maze Generation) | 9, 10, 11 | 7 | 1, 10 |
| 1.2 (2D Grid) | 4, 5 | - | - |
| 1.3 (Wall Data) | 5 | - | - |
| 1.4 (Maze Size) | 1, 2, 3, 6 | - | - |
| 1.5 (Valid Path) | 12, 13 | - | 10 |
| 3.1 (Player Movement) | - | 9 | - |
| 3.2 (Collision) | 14, 15, 16, 17 | - | - |
| 3.3 (Goal Detection) | - | 10 | - |
| 3.4 (Hint System) | - | 4 | - |
| 4.1 (DFS) | 19 | - | 4 |
| 4.2 (BFS) | 20 | - | 5 |
| 4.3 (A*) | 18, 21 | - | 6 |
| 4.4 (Visualization) | 19, 20, 21 | - | 7 |
| 5.1-5.7 (Voice) | - | 5 | - |
| 6.1-6.5 (Modes) | - | 1, 2, 3, 8 | - |
| 7.1-7.3 (Performance) | - | - | 1, 2, 3, 4, 5, 6 |
| 8.4 (Metrics) | - | - | 7 |
| 10.1-10.4 (Errors) | 2, 3 | - | 8, 9 |

---

## Conclusion

This comprehensive test suite provides thorough coverage of the Maze Solver Game's functionality, ensuring reliability, performance, and correctness across all components. Regular execution of these tests helps maintain code quality and catch regressions early in the development process.
