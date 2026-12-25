# Maze Run

A CSE341 maze chase game written in 8086 assembly for EMU8086. Guide the
yellow `@` through a 31 × 15 maze, eat every dot and avoid four red `X`
enemies. You have three lives. Use the tunnels to escape when a gate cuts
off your route.

## Run in EMU8086

1. Open [Ibsan.asm](Ibsan.asm) and choose **Emulate** or press **F5**.
2. Set **step delay** to **0 ms** and choose **Run**.
3. Click the emulator screen. Use the **arrow keys** or **WASD** to steer.
   Tap for one tile. Hold to repeat if keyboard repeat is enabled. Press **Esc** to quit.

## How to play

- Eat all 228 dots to reach the next level. The enemies get faster on every
  level. Your five best scores are listed beside the maze.
- Five two-way tunnels connect opposite edges for both the player and enemies.
  Three cross the maze horizontally and two connect the top and bottom.
  Walk through a gap in the border and keep moving outward to cross.
- Five gates switch once per successful player step, including boosted steps.
  Waiting, blocked steps and enemy turns leave the gates unchanged. The upper-left, center and
  lower-right gates start open. When they close, the other two open.
  Green `=` means open and red `#` means closed. An occupied gate waits
  until the last character leaves without delaying the others.
- A red `X` costs one life. You start with three. Each surviving hit resets
  all five characters. The third hit ends play.
- All four enemies get a turn on the first legal step of each life and
  every regular round after that. Once play starts,
  enemies keep taking turns even if the player is blocked.
  Losing a life stops the round immediately.
- After **Game Over**, press **R** to restart at level 1 with three lives,
  zero points and a fresh maze. The top five scores carry over. Press **Esc** to quit.

### Quick check

Start with **Left** or **Right** (A or D). Walls block Up and Down at
spawn. Enemies wait for a successful move at the start of each life.
Watch the lower-right gate stay green before moving, turn red after one step
and return to green after the next.
Tap Right once and release. The player should stop after one tile while
enemies keep moving. A blocked direction should leave the player in place.

To see level 2 without eating 228 dots, change `PELLETS EQU 228` to
`PELLETS EQU 3` for one run. The level then ends after three dots.

## Project status

The current build covers maze movement, collision detection, alternating gates,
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

Each round visits the four enemies in the order shown below.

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

Two magenta `+` pickups double the player's movement opportunities for 110 game
ticks (about 6 seconds at full speed). A magenta or light gray background
behind an enemy indicates a boost or power pellet underneath it.
A hit ends the boost. An asterisk beside POWER or SPEED
indicates an active effect. Effects can overlap. Collecting another
pickup of the same kind refreshes its timer.

The game processes at most one update per BIOS tick. Slower emulation
stretches the pickup timers so effects survive missed updates. Every four
updates, the player can move first, then all four enemies act in sequence.
A speed boost gives the player an extra movement opportunity halfway through
each round. Each opportunity uses the latest pending direction once. Without
a new key, the player stays still. Enemies keep their usual pace.
Catching a blue enemy lets the remaining enemies act.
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

At level 1 each enemy gets one turn per regular player step. Each level
adds a quarter of an enemy round per regular step, up to three rounds at level 9.
The player's speed stays the same.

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
zero, `NEXT_LEVEL` raises `LEVEL` and calls `START_LEVEL`. Both level changes
and restarts use `START_LEVEL` to restore and draw the maze.
One full enemy round costs 4. `PLAY_ROUND` adds
`LEVEL` + 3 to `ENEMY_TIME` per regular step and runs rounds until less than 4 is left.
If you change the maze, change both copies and the `PELLETS` count.

`ADD_SCORE` adds AX to `SCORE`, and `TO_DIGITS` turns a number into text by
dividing by 10. `SAVE_SCORE` goes down the list and swaps whenever the new
score is higher, so the lower scores move down one rank.

