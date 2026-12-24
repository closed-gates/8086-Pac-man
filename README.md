# Maze Run

A CSE341 maze chase game written in 8086 assembly for EMU8086. Guide the
yellow `@` through a 31 × 15 maze, eat every dot and avoid four red `X`
enemies. You have three lives. Use the tunnels to escape when a gate cuts
off your route.

## Run in EMU8086

1. Open [Ibsan.asm](Ibsan.asm) and choose **Emulate** or press **F5**.
2. Set **step delay** to **0 ms** and choose **Run**.
3. Click the emulator screen. Use the **arrow keys** or **WASD** to steer.
   Tap once to keep moving. Queue a turn before a junction. Press **Esc** to quit.

## How to play

- Eat all 228 dots to reach the next level. The enemies get faster on every
  level. Your five best scores are listed beside the maze.
- Five two-way tunnels connect opposite edges for both the player and enemies.
  Three cross the maze horizontally and two connect the top and bottom.
  Walk through a gap in the border and keep moving outward to cross.
- Five gates switch every 73 BIOS ticks (about four seconds), even while waiting to start a life. The upper-left, center and
  lower-right gates start open. When they close, the other two open.
  Green `=` means open and red `#` means closed. An occupied gate waits
  until the last character leaves without delaying the others.
- A red `X` costs one life. You start with three. Each surviving hit resets
  all five characters. The third hit ends play.
- Enemies take turns moving. The game checks for input between turns.

### Quick check

Start with **Left** or **Right** (A or D). Walls block Up and Down at
spawn. Enemies wait for a successful move at the start of each life.
Before moving, watch the lower-right gate alternate between green and red.
Tap Right and immediately tap Up to turn at the next opening.

To see level 2 without eating 228 dots, change `PELLETS EQU 228` to
`PELLETS EQU 3` for one run. The level then ends after three dots.

## Project status

The current build covers maze movement, collision detection, timed gates,
tunnels, lives, respawning, enemy behavior, pickups, pellets, levels,
scoring and a saved leaderboard. It uses BIOS interrupts for the display
(`INT 10H`), keyboard (`INT 16H`) and clock (`INT 1AH`), and DOS
(`INT 21H`) for the score file.

| Team member | Responsibilities |
| --- | --- |
| Ibsan | Maze movement and collision, lives and respawning |
| Nafiz | Enemy behavior, power pellets and speed boosts |
| Sakib | Pellet collection, levels, scoring and leaderboard |

## Nafiz's features

The four enemies start at different locations and take turns moving.

| Starting location | Behavior |
| --- | --- |
| Left of the player | Picks a pseudorandom direction and avoids reversing unless trapped. |
| Right of the player | Patrols the middle row through the side tunnels and reverses at a closed gate. |
| Upper left | Targets up to four tiles ahead of the current travel direction and waits there to block the player. |
| Bottom center | Chases the current player position, prioritizing the larger gap. |

Four white `O` pellets near the corners turn all active enemies blue for
182 game ticks (about 10 seconds at full speed). The patroller stays
on its lane while the others wander. Each blue enemy caught sits out
the rest of the effect. Enemies return on their next turns after expiry
once their home tiles are free.

Two magenta `+` pickups double the automatic movement rate for 110 game
ticks (about 6 seconds at full speed). A magenta or light gray background
behind an enemy indicates a boost or power pellet underneath it.
A hit ends the boost. An asterisk beside POWER or SPEED
indicates an active effect. Effects can overlap. Collecting another
pickup of the same kind refreshes its timer.

The game processes at most one update per BIOS tick. Slower emulation
stretches the pickup timers so effects survive missed updates. Normal movement
takes four updates per tile, boosted movement takes two, and at level 1
each enemy gets a turn every eight. Player and enemy turns are staggered.
An enemy tries another direction if a tile is occupied and waits if trapped.

The speed pickups are on the third horizontal tunnel near the right
edge and the first horizontal tunnel near the left edge.
For power, look just inside any corner. Pickups are single-use per level.

## Sakib's features

### Pellets and levels

Every free tile starts with a dot, 228 in total. Gates, pickups and the
player's start tile have none. Eating the last dot starts the next level:
the dots and pickups return and everyone goes back to the start. Lives and
score are kept.

Each level up to 9 gives the enemies a quarter of a move more per turn. The
player's speed stays the same. Enemies are as fast as the player at level 5
and faster after that, so every level is harder.

### Score

| Action | Points |
| --- | --- |
| Dot | 10, plus 1 for each dot before it in the streak (up to 20) |
| Power pellet `O` | 50 |
| Blue enemies caught in one power-up | 100, 200, 400, 800 |

A streak is a run of dots eaten one after another. Stepping on a tile with
nothing to eat ends it, and so does losing a life or finishing a level.
Bumping into a wall does not.

### Leaderboard

TOP SCORES shows the five best scores with their ranks. When the game ends,
the new score takes its rank and the list is saved in `SCORES.DAT`. EMU8086
keeps this file in its `MyBuild` folder. Delete the file to clear the list.
Quitting with Esc in the middle of a game does not save the score.

## Assembly design

`MOVE_ENEMY` prioritizes the larger horizontal or vertical gap for the
chaser and blocker. It tries directions until one succeeds, avoiding
immediate reversals where possible. The blocker uses a spare position
slot to predict the player's path. Moving tiles are drawn directly
in text video memory at B800h. `ITEMS` stores
pickup locations. `COLLECT_ITEM`, `TICK_EFFECTS` and `ADD_CATCH` handle
collection, timing and scoring.

`EAT_PELLET` erases a dot from `MAZE` and counts `PELLETS_LEFT` down. At
zero, `NEXT_LEVEL` raises `LEVEL`, copies `FULL_MAZE` over `MAZE` and calls
`START_LEVEL` to draw it. One enemy move costs 4. `ADVANCE` adds `LEVEL` + 3
to `ENEMY_TIME` every turn and moves enemies until less than 4 is left.
If you change the maze, change both copies and the `PELLETS` count.

`ADD_SCORE` adds AX to `SCORE`, and `TO_DIGITS` turns a number into text by
dividing by 10. `SAVE_SCORE` goes down the list and swaps whenever the new
score is higher, so the lower scores move down one rank.

