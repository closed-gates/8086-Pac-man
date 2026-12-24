# Maze Run

A CSE341 maze chase game written in 8086 assembly for EMU8086. Guide the
yellow `@` through a 31 × 15 maze and avoid four red `X` enemies. You have
three lives. Use the tunnels to escape when a gate cuts off your route.

## Run in EMU8086

1. Open [Ibsan.asm](Ibsan.asm) and choose **Emulate** or press **F5**.
2. Set **step delay** to **0 ms** and choose **Run**.
3. Click the emulator screen. Use the **arrow keys** or **WASD** to steer.
   Tap once to keep moving. Queue a turn before a junction. Press **Esc** to quit.

## How to play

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

## Project status

The current build covers maze movement, collision detection, timed gates,
tunnels, lives and respawning. It uses BIOS interrupts for the display
(`INT 10H`), keyboard (`INT 16H`) and clock (`INT 1AH`).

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
on its lane while the others wander. Each blue enemy caught adds 100
points to CATCH and sits out the rest of the effect. Enemies return
on their next turns after expiry once their home tiles are free.

Two magenta `+` pickups double the automatic movement rate for 110 game
ticks (about 6 seconds at full speed). A magenta or light gray background
behind an enemy indicates a boost or power pellet underneath it.
A hit ends the boost. An asterisk beside POWER or SPEED
indicates an active effect. Effects can overlap. Collecting another
pickup of the same kind refreshes its timer.

The game processes at most one update per BIOS tick. Slower emulation
stretches the pickup timers so effects survive missed updates. Normal movement
takes four updates per tile, boosted movement takes two, and each enemy
gets a turn every eight. Player and enemy turns are staggered. An enemy
tries another direction if a tile is occupied and waits if trapped.

The speed pickups are on the third horizontal tunnel near the right
edge and the first horizontal tunnel near the left edge.
For power, look just inside any corner. Pickups are single-use per run.
CATCH counts enemy points only. Regular pellets, levels and leaderboard
integration are still pending.

### Assembly design

`MOVE_ENEMY` prioritizes the larger horizontal or vertical gap for the
chaser and blocker. It tries directions until one succeeds, avoiding
immediate reversals where possible. The blocker uses a spare position
slot to predict the player's path. Moving tiles are drawn directly
in text video memory at B800h. `ITEMS` stores
pickup locations. `COLLECT_ITEM`, `TICK_EFFECTS` and `ADD_CATCH` handle
collection, timing and scoring.

