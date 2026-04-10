# How to Run the Maze Solver Game

## Quick Start

### Step 1: Get an Assembler

The game is written in MASM assembly. You need one of these:

#### Option A: JWASM (Easiest - Free)
1. Download JWASM from: http://www.japheth.de/JWasm.html
2. Extract `jwasm.exe` to this project folder
3. Done!

#### Option B: MASM (Microsoft Assembler)
1. Install Visual Studio with "Desktop development with C++"
2. MASM (ml.exe) will be in your PATH
3. Done!

### Step 2: Compile the Game

Simply run:
```batch
build.bat
```

This will create `maze.com` (or `main.com`)

### Step 3: Install DOSBox

Download and install DOSBox from: https://www.dosbox.com/

### Step 4: Run the Game

#### Automatic (if DOSBox is in PATH):
```batch
run_game.bat
```

#### Manual:
1. Open DOSBox
2. Type these commands:
   ```
   mount c: C:\path\to\your\project
   c:
   maze.com
   ```

## Game Controls

### Movement
- **Arrow Keys** or **WASD**: Move player
- **H**: Get hint (shows next best move)
- **Space**: Toggle AI solver mode
- **R**: Restart current maze
- **ESC**: Exit game

### AI Speed Control (NEW!)
- **+** or **=**: Increase AI animation speed
- **-** or **_**: Decrease AI animation speed

### Other Controls
- **M**: Mute/unmute sound
- **Tab**: Show statistics (after completing maze)
- **D**: Toggle debug mode

## Game Modes

### Manual Mode (Default)
- Navigate the maze yourself
- Use hints when stuck
- Try to find the shortest path

### AI Solver Mode (Space)
- Watch the AI solve the maze
- Choose from 3 algorithms:
  - **DFS** (Depth-First Search)
  - **BFS** (Breadth-First Search) - Guarantees shortest path
  - **A*** (A-Star) - Most efficient

### AI Speed Settings
- **Slow**: 500ms per step (good for learning)
- **Medium**: 250ms per step (default)
- **Fast**: 100ms per step (quick demonstration)

## Maze Configuration

At startup, you can configure:
- Maze width (10-20)
- Maze height (10-20)
- Algorithm selection (DFS/BFS/A*)
- Display mode (Text/VGA)

## Troubleshooting

### "No assembler found"
- Download JWASM and place `jwasm.exe` in the project folder
- Or install Visual Studio with C++ tools

### "Build failed"
- Check that `src/main.asm` exists
- Make sure you have write permissions in the folder
- Check the error messages for syntax issues

### "DOSBox not found"
- Install DOSBox from https://www.dosbox.com/
- Or run DOSBox manually and mount the folder

### Game runs too fast/slow in DOSBox
- Press `Ctrl+F11` to slow down
- Press `Ctrl+F12` to speed up
- Or edit `dosbox.conf` and adjust `cycles`

### No sound
- Press **M** to unmute
- Check DOSBox sound settings
- Some DOSBox versions have sound disabled by default

## Performance Tips

### For Best Performance:
1. Use VGA mode (better graphics, faster rendering)
2. Use smaller mazes (10x10 or 15x15)
3. In DOSBox, set `cycles=max` in dosbox.conf

### For Learning:
1. Use Text mode (easier to see walls)
2. Use slow AI speed
3. Try DFS first, then BFS, then A*

## Statistics Screen

After completing a maze, press **Tab** to see:
- Algorithm used
- Nodes explored
- Path length
- Your steps taken
- Hints used

Compare your performance against the AI!

## Advanced: DOSBox Configuration

Create a `dosbox.conf` file:

```ini
[cpu]
core=auto
cputype=auto
cycles=max

[render]
frameskip=0
aspect=false
scaler=normal2x

[dosbox]
memsize=16

[autoexec]
@echo off
mount c: .
c:
maze.com
```

Then run: `dosbox -conf dosbox.conf`

## Building from Source

If you want to modify the code:

1. Edit `src/main.asm`
2. Run `build.bat`
3. Test in DOSBox

The code includes:
- Optimized rendering with lookup tables
- Three pathfinding algorithms
- PC speaker sound effects
- VGA graphics support
- Voice assistant hints

## System Requirements

### To Build:
- Windows (for batch files)
- JWASM or MASM assembler
- ~1 MB disk space

### To Run:
- DOSBox (any version)
- ~640 KB conventional memory (DOS)
- VGA graphics (for VGA mode)
- PC speaker (for sound)

## Credits

Built with x86 assembly for DOS/DOSBox
Optimized for performance and user experience
Includes DFS, BFS, and A* pathfinding algorithms

---

**Enjoy the game!** 🎮🧩
