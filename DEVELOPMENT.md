# Sunskip development log

## 0.2

1. Verified the 0.1 baseline with 76 gameplay checks and archived that build before editing.
2. Rebuilt the runner and three NPCs as white male characters. Marcus, Owen, and Finn keep their prior roles. Added new skeletal traversal poses to the existing rig.
3. Added swept vaults and mantles, bounded wall runs, wall kicks, double jumping, dashing, downhill slide momentum, and impact-based landings.
4. Added attribute XP, Mastery unlocks, validated combos, scoped development practice, and versioned saves with backup recovery.
5. Built village rooftops, Juniper Walk, Bubble Steps, Reed Bridge, and the Meadow Circuit around the original landmarks. Added three trials, 17 suns, and the training journal.
6. Fixed the low-rail probe so it detects an open rail above the knee ray. Adjusted the Sky Gap so the upgraded jump has a distinct route. Checked collection surfaces for every sun.
7. Verified 76 regression checks and 54 Update 0.2 checks in Godot 4.6.1. Captured full-HD screenshots and recorded frame times over the plaza and speed trial.
8. Exported the Windows x64 executable with the official Godot 4.6.1 template and included the runtime license notices.

## 0.3

1. Replaced the square valley with floating islands: a main island with a highland, cliffs and a brook between two waterfalls, a forest island, Sun Ridge, Dawn Isle and scenic islands around them. `SkyIsle` builds each one from an outline.
2. Moved Trail School, its two trials, two suns and Marcus to Dawn Isle. The course keeps its own coordinates below `ValleyGround.DAWN_ORIGIN`.
3. Added Tharser as guide, with dialogue, a rift that carries the runner between the islands and five saved lessons. Saves from 0.2 still load.
4. Replaced the world border with open edges. A fall returns the runner to the last safe spot.
5. Added the cloud sea, drifting clouds, waterfalls, rope bridges, ivy and height fog. Trees on distant islands use simpler crowns.
6. Moved the school coordinates in the older suites and added `tools/islands_test.gd`. It walks every trail and bridge, falls off three islands and plays the tutorial from start to finish.

## 0.4

1. Added a title screen with a name, playing alone, joining and hosting. The pause menu leads to the same pages.
2. Added online play for up to ten runners. The host's game is a WebSocket server on the loopback address, and a Cloudflare quick tunnel carries friends to it. Every game moves its own runner and reports it 20 times per second in 32 bytes.
3. Other runners are played back 65 to 450 milliseconds late, depending on how even the connection is, with their own hoodie color and name.
4. Added a handshake with version, password and player limit, automatic reconnecting with the same color, and a goodbye when the host stops.
5. Menus no longer stop the world while friends are in it.
6. Added `tools/online_test.gd` and set the older suites to skip the title screen.

Quick tunnels are meant for trying things out: Cloudflare gives no guarantee and picks a new address every time. A fixed address needs an account with a tunnel provider or a domain.

## 0.5

1. Added the Astral Mark: a light in the runner's neck that flares with every move that takes Astral Essence and grows with Trail Suns and Mastery. It is bound to the head bone, so it moves exactly along with the body.
2. Added the seven phases with four forms of the mark. The first three can be reached now, open their abilities right away and are saved. Saves from 0.4 still load and catch up within a moment.
3. Friends see each other's mark, its phase and its light. A report takes 33 bytes now.
4. Added an old route from the highland to an anchor without a rift: worn paving, a broken arch, floating pieces of a bridge and an inscription. It takes nothing but basic moves, in both directions.
5. Gave Finn, Owen, Marcus and Tharser words that follow what the runner has done, and six echoes to find. Owen ends the conversation when the attack comes up.
6. Added the pages **The mark** and **Echoes** to the Field guide, a banner for new phases, and `tools/lore_test.gd` with a runner that walks the old route and has every conversation.

## Next update

The first Hollow: dark creatures that drain an island, and a runner who defends it. The island loses its color and gets it back. A broader control and level-design playtest and feedback from the three trials are still open.
