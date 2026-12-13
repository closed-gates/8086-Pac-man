# Maze Run

A CSE341 maze chase game written in 8086 assembly for EMU8086. Guide the
yellow `@` through a 31 × 15 maze and avoid four red `X` patrols. You have
three lives. Use the tunnels to escape when a gate cuts off your route.

## Run in EMU8086

1. Open [Ibsan.asm](Ibsan.asm) and choose **Emulate** or press **F5**.
2. Set **step delay** to **0 ms** and choose **Run**.
3. Click the emulator screen. Use the **arrow keys** to move one tile per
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

Run without moving. The left enemy should reach you three times, with
the counter dropping from 3 to 2 to 1 to 0. Run again and press the up
arrow at the starting position. The wall should block that move.

## Project status

The current build covers maze movement, collision detection, timed gates,
tunnels, lives and respawning. It uses BIOS interrupts for the display
(`INT 10H`), keyboard (`INT 16H`) and clock (`INT 1AH`).

| Team member | Responsibilities |
| --- | --- |
| Ibsan | Maze movement and collision, lives and respawning |
| Nafiz | Enemy behavior, power pellets and speed boosts |
| Sakib | Pellet collection, levels, scoring and leaderboard |

The four simple patrols let you test collisions while the remaining features
are in development.

