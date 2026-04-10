# Maze Solver Game

An interactive x86 Assembly game that demonstrates AI pathfinding algorithms in real-time. Navigate mazes manually or watch as intelligent algorithms find the optimal path for you!

## Overview

The Maze Solver Game is a DOS-based educational project that combines low-level programming with artificial intelligence. The game generates random mazes and allows you to:

- **Play manually** using keyboard controls
- **Get AI hints** when you're stuck
- **Watch AI solve** the maze using different algorithms
- **Learn about pathfinding** through visual demonstrations

## Features

### Maze Generation
- Randomly generated mazes using recursive backtracking
- Configurable sizes from 10×10 to 20×20
- Guaranteed solvable paths from start to goal

### AI Algorithms
The game implements three classic pathfinding algorithms:

1. **Depth-First Search (DFS)**
   - Explores as far as possible along each branch
   - Fast but doesn't guarantee shortest path
   - Good for demonstrating backtracking

2. **Breadth-First Search (BFS)**
   - Explores all neighbors before going deeper
   - Guarantees shortest path
   - Shows level-by-level exploration

3. **A\* Algorithm**
   - Uses heuristics to guide the search
   - Finds optimal path efficiently
   - Explores fewer nodes than BFS
   - Uses Manhattan distance heuristic

### Display Modes
- **Text Mode**: ASCII art rendering (80×25 characters)
- **VGA Graphics**: Pixel-based rendering (320×200 resolution)

### Voice Assistant
- Context-aware hints and guidance
- Explains AI decisions in real-time
- Warns about dead ends
- Celebrates when you're close to the goal

### Sound Effects 🔊
- **Movement beep**: High-pitch sound when moving successfully
- **Wall collision**: Low-pitch tone when hitting walls
- **Hint notification**: Medium-pitch beep when getting hints
- **AI solve**: Triple beep pattern when AI runs
- **Victory melody**: Ascending 5-note tune when completing levels
- **Mute toggle**: Press M to enable/disable sounds

## Keyboard Controls

### Movement
```
Arrow Keys or WASD
  ↑ / W  - Move Up
  ↓ / S  - Move Down
  ← / A  - Move Left
  → / D  - Move Right
```

### Special Commands
```
H       - Request a hint from the AI
SPACE   - Toggle AI auto-solve mode
R       - Restart with a new maze
ESC     - Exit the game
D       - Toggle debug mode (shows algorithm stats)
M       - Mute/unmute sound
+/=     - Increase AI animation speed (NEW!)
-/_     - Decrease AI animation speed (NEW!)
TAB     - Show statistics summary (after completion) (NEW!)
```

## Game Modes

### 1. Manual Mode (Default)
Navigate the maze yourself using arrow keys or WASD. Try to reach the goal (★) from the start (@) position.

### 2. AI Assist Mode
Press **H** to get hints from the AI without revealing the full solution. The AI will suggest the best direction to move.

### 3. AI Auto-Solve Mode
Press **SPACE** to watch the AI solve the maze automatically. You can see the algorithm explore the maze step-by-step and find the optimal path.

## Visual Guide

### Text Mode Display
```
████████████████████
█@      █     █    █
█ ████  █ ███ █ ██ █
█    █    █   █  █ █
████ ████ █ ███  █ █
█        █       █ █
█ ██████ ███████ █ █
█      █         █ █
█ ████ █████████ █ █
█                 ★█
████████████████████

Legend:
  █  - Wall
  @  - Player position
  ★  - Goal
  .  - AI explored cell
  +  - AI solution path
```

### Status Display
```
Mode: Manual | Steps: 42 | Hints: 2 | Time: 1:23
Algorithm: A* | Nodes Explored: 87 | Path Length: 28
```

## 🚀 Quick Start

### Easy Setup (Recommended)

1. **Run the setup wizard:**
   ```batch
   setup.bat
   ```
   This will check for required tools and build the game automatically.

2. **Start playing:**
   ```batch
   run_game.bat
   ```

That's it! The setup wizard will guide you through any missing requirements.

### Manual Setup

#### Prerequisites
- **Assembler** (choose one):
  - **JWASM** (recommended, free): Download from http://www.japheth.de/JWasm.html
  - **MASM** (Microsoft Macro Assembler): Comes with Visual Studio
- **DOSBox**: Download from https://www.dosbox.com/

#### Building the Game

1. Get an assembler (JWASM or MASM)
2. Run the build script:
   ```batch
   build.bat
   ```
3. This creates `maze.com` (or `main.com`)

#### Running the Game

**Automatic** (if DOSBox is in PATH):
```batch
run_game.bat
```

**Manual** (in DOSBox):
```
mount c: C:\path\to\project
c:
maze.com
```

### 📖 Detailed Instructions

For complete setup and troubleshooting guide, see **[HOW_TO_RUN.md](HOW_TO_RUN.md)**

## Configuration Menu

When you start the game, you'll see a configuration menu:

1. **Maze Size**: Choose from 10×10, 15×15, or 20×20
2. **AI Algorithm**: Select DFS, BFS, or A*
3. **Display Mode**: Choose text or graphics mode
4. **Sound**: Enable or disable audio feedback

Use number keys to make selections, then press ENTER to start.

## Tips and Strategies

### For Manual Play
- Look for patterns in the maze structure
- Dead ends often lead to backtracking
- The goal is always in the bottom-right area
- Use hints sparingly to challenge yourself

### Understanding AI Algorithms
- **DFS** explores deeply but may take longer paths
- **BFS** guarantees the shortest path but explores more nodes
- **A\*** is usually the most efficient, balancing speed and optimality

### Performance
- Larger mazes (20×20) take longer to generate and solve
- A* typically explores 30-50% fewer nodes than BFS
- Text mode is faster than graphics mode

## Troubleshooting

### Build Issues
- **"MASM not found"**: Install MASM or add it to your PATH
- **"Linking failed"**: Ensure LINK.EXE is in your PATH
- **Syntax errors**: Check that you're using MASM-compatible syntax

### Runtime Issues
- **"DOSBox not found"**: Install DOSBox from https://www.dosbox.com
- **Game runs too fast**: Adjust `cycles` in dosbox.conf
- **Graphics glitches**: Try text mode instead of VGA mode
- **No sound**: Check PC Speaker settings in DOSBox

### Gameplay Issues
- **Maze unsolvable**: This shouldn't happen, but press R to generate a new maze
- **Controls not responding**: Make sure DOSBox window has focus
- **AI stuck**: Press ESC and restart the game

## Technical Details

### System Requirements
- DOS or DOSBox environment
- 16KB RAM minimum
- VGA graphics adapter (for graphics mode)
- PC Speaker (optional, for audio feedback)

### Memory Usage
- Code segment: ~8KB
- Data segment: ~4KB (varies with maze size)
- Stack: 1KB
- Video buffer: 4KB (text) or 64KB (VGA)

### Performance Metrics
- Maze generation: <100ms for 20×20 maze
- DFS solving: ~50-200ms depending on maze complexity
- BFS solving: ~100-300ms (explores more nodes)
- A* solving: ~75-250ms (most efficient)
- Frame rate: 30+ FPS in text mode

## Educational Value

This project demonstrates:
- **Low-level programming** in x86 Assembly
- **Data structures** (stacks, queues, priority queues)
- **Algorithm implementation** (DFS, BFS, A*)
- **Memory optimization** (bit-packing, buffer reuse)
- **Hardware interaction** (BIOS interrupts, direct video memory)
- **Real-time visualization** of abstract algorithms

## Credits

Developed as an educational project to demonstrate AI pathfinding algorithms and Assembly programming techniques.

## License

This project is provided for educational purposes. Feel free to study, modify, and share!

## Further Reading

- [Pathfinding Algorithms Explained](https://en.wikipedia.org/wiki/Pathfinding)
- [A* Search Algorithm](https://en.wikipedia.org/wiki/A*_search_algorithm)
- [x86 Assembly Programming](https://en.wikipedia.org/wiki/X86_assembly_language)
- [DOSBox Documentation](https://www.dosbox.com/wiki/)

---

**Enjoy exploring the maze and learning about AI pathfinding!**
