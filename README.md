# Maze Run

A CSE341 maze chase game written in 8086 assembly for EMU8086. Guide the
yellow `@` through a 31 × 15 maze and avoid four red `X` enemies. You have
three lives. Use the tunnels to escape when a gate cuts off your route.

## Run in EMU8086

1. Open [Ibsan.asm](Ibsan.asm) and choose **Emulate** or press **F5**.
2. Set **step delay** to **0 ms** and choose **Run**.
3. Click the emulator screen. Use the **arrow keys** or **WASD** to move one tile per
   keypress and **Esc** to quit.

## How to play

- Five two-way tunnels connect opposite edges for both the player and enemies.
  Three cross the maze horizontally and two connect the top and bottom.
  Walk through a gap in the border and keep moving outward to cross.
- Five gates switch about every four seconds. The upper-left, center and
  lower-right gates start open. When they close, the other two open.
  Green `=` means open and red `#` means closed. An occupied gate waits
  until the last character leaves without delaying the others.
- A red `X` costs one life. You start with three. Each surviving hit resets
  all five characters. The third hit ends play.
- Enemies take turns moving. The game checks for input between turns.

### Quick check

Start with **Left** or **Right** (A or D). Walls block Up and Down at
spawn. Enemies wait for a successful move at the start of each life.
Press Right once and stop moving to test collision and respawning.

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
| Left of the player | Chases the player by favoring nearby tiles closer to them. |
| Right of the player | Patrols the middle row through the side tunnels and reverses at a closed gate. |
| Upper left | Targets up to four tiles ahead of the last arrow pressed and waits there to block the player. |
| Bottom center | Picks a pseudorandom direction and checks alternatives if blocked. |

Four white `O` pellets near the corners turn all active enemies blue for
about six seconds. They wander during this time. Each blue enemy caught
adds 100 points to CATCH and sits out the rest of the effect. Enemies
return home on their next turns after expiry, waiting if the player is
on their spawn tile.

Two magenta `+` pickups give about four seconds of double movement,
starting on the next arrow press. Both steps check walls, pickups and
collisions. A hit ends the boost. An asterisk beside POWER or SPEED
indicates an active effect. Effects can overlap. Collecting another
pickup of the same kind refreshes its timer.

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

