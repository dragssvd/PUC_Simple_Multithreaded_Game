# Multithreaded Terminal Game in C: pthreads + POSIX Shared Memory

[![CI](https://github.com/dragssvd/PUC_Simple_Multithreaded_Game/actions/workflows/ci.yml/badge.svg)](https://github.com/dragssvd/PUC_Simple_Multithreaded_Game/actions/workflows/ci.yml)

A real-time, multiplayer treasure-collecting game for the terminal, written in pure C for an Operating Systems course.
Up to **4 player processes** and up to 6 **beast threads** share one maze. A server process owns the game state.
The processes talk through **POSIX shared memory** and **process-shared semaphores**, with no sockets involved.
Rendering uses **ncurses**.

<p align="center"><img src="docs/map.png" width="640" alt="Game map"></p>
<p align="center"><sub>The maze, drawn from <code>_Server/map.txt</code> and <code>hide_on_bush.txt</code>.</sub></p>

## Gameplay

Collect coins (`c` = 1, `C` = 10, `T` = 50) and bring them back to the campsite `A`. Coins only count once they are deposited.
Bushes `#` slow you down for a turn. Running into a beast `*` or another player sends you back to your spawn point,
and the coins you carried drop on the floor as `D` for anyone to pick up. Each player sees only a 5×5 window around them.

| Server view | Player view |
|---|---|
| ![server](https://user-images.githubusercontent.com/97313850/203628411-0a8a34f2-9972-4d26-9486-4f6d8015b53a.png) | ![player](https://user-images.githubusercontent.com/97313850/203628498-97869b28-9cce-4b6e-91a7-2fba4feae655.png) |

**Player keys:** `w a s d` move, `q` quit. **Server keys:** `c` / `C` / `T` spawn coins or treasure, `b` spawn a beast, `q` end the game.

## Architecture

```mermaid
flowchart LR
  subgraph S["server process"]
    R["render + tick thread<br/>(200 ms rounds)"]
    K["admin keyboard thread"]
    B["beast threads ×6 max<br/>(chase players)"]
    M[("game state<br/>+ mutex")]
    R --- M
    K --- M
    B --- M
  end
  subgraph SHM["POSIX shared memory (/dev/shm)"]
    CM["MANAGER<br/>connection slots"]
    P0["player_0 … player_3<br/>position, minimap, stats,<br/>sender / receiver semaphores"]
  end
  subgraph C["player processes ×4"]
    I["input thread"]
    D["render thread"]
  end
  R <--> P0
  I --> P0
  D --> P0
  C -. claims a free slot .-> CM
```

**One round, as seen by one player:**

```mermaid
sequenceDiagram
  participant P as player input thread
  participant SHM as player_i shared memory
  participant S as server tick thread
  participant Bt as beast thread
  P->>SHM: write direction, sem_post(sender)
  P->>SHM: sem_wait(receiver), blocks until the move is applied
  S->>SHM: sem_trywait(sender) succeeded, so read the direction
  S->>Bt: sem_post(beast.sender)
  Bt-->>S: move computed, sem_post(beast.receiver)
  S->>S: lock mutex, resolve walls, bushes, coins, collisions
  S->>SHM: write new position and 5×5 minimap
  S->>SHM: sem_post(receiver), so the player can send the next move
```

Design points:
- **One shared-memory object per player slot.** A client process can only ever touch its own slot. The `MANAGER` object hands out slots.
- **A semaphore handshake gives at most one move per tick.** The server polls with `sem_trywait`, so an idle or slow client never blocks a round.
- **Beasts are threads that step in lockstep with the round** through their own semaphore pair. All writes to the board happen under one mutex.
- **Clients render only the 5×5 minimap** the server writes into their slot, so fog of war is enforced by the server.

## Build and run (Linux)

```bash
sudo apt install libncurses-dev
make                 # builds _Server/main and _Player/main
make run-server      # terminal 1
make run-player      # terminals 2–5
```

macOS isn't supported: it doesn't implement unnamed process-shared semaphores (`sem_init` with `pshared=1`).

## Bug fixes

A code review fixed several bugs without changing the design:
- **Coin collision ran for every player:** `if (player_move[i] = 1)` assigned instead of comparing, so it ran for disconnected players too and read `board[-1][-1]`.
- **Dropped coins never appeared:** after a beast kill, coins were zeroed before the "did they carry anything?" check.
- **Drop marker written to the wrong cell:** `board[x][y]` was used instead of `board[y][x]`, which wrote out of bounds on the 53×27 map.
- **Dangling pointer:** beast threads received `&i`, a loop variable that goes out of scope. They now receive the index by value.
- **Shutdown:** `active = 1` assigned instead of comparing, so shutdown cancelled threads that were never started.
- **Shared memory sizing:** the client resized the manager object instead of its own slot, and the connection table was cleared with 4 bytes instead of its full size.
- **Linking:** shared globals were defined in the headers, which GCC 10+ rejects (`-fno-common`). They are now declared `extern` and defined once.
- **Build hygiene:** committed binaries removed, and a top-level Makefile and CI build added.
