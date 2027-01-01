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

## 0.6

1. Added Wellspring, an island that lives off a well of Essence, with five old stones to climb: steps, ledges, a fallen column, half an arch and loose stones beyond the edge. All of them can be climbed with basic moves.
2. Added the first Hollow, built in code: the Leech hops and leaps, the Gazer floats and drinks from a distance, and the Herald comes last. They are beaten with parkour: land on them, dash through them or slide into them.
3. An attack has three waves out of dark crystals. The island, its plants, stones and water lose their color as the well runs dry and get it back when it is saved. The sky above it follows.
4. The Hollow come when the mark wakes up. Tharser, Finn and Owen talk about it, there is a seventh echo, and phase IV asks for a saved Wellspring. Its gift is Levitation: hold Space while falling.
5. Friends defend the same island. The host's game leads and sends 12 bytes plus 10 for each of the Hollow, 10 times per second. Hits show at once in the game that made them, and the host has the last word. When the host leaves, everybody fights on in their own game.
6. A bigger group gets more crystals and more of the Hollow, while each one drinks a little less.
7. One of every creature is drawn once behind the title screen, too small to see, so the graphics card does not have to stop for them in the first fight.
8. Added seven sounds, `tools/hollow_test.gd` with a runner that defends the island from start to finish, and a shared defence in the online suite.
9. The page for joining now says where the code comes from, after a player filled in a name there.

## 0.7

1. Gave the whole game one new look: cartoon shapes with real materials, evening light and depth. The models, the islands and the movement are the ones of 0.6. A check compares all 527 collision shapes.
2. Drew the textures with a script, `tools/make_textures.py`: six kinds of ground and ten surfaces for built things, each with color, relief and roughness, and sheets for leaves, clouds and water.
3. Wrote shaders for the ground, everything built, leaves, grass, clothes, clouds, mist, lamp glow and dust, and rewrote those for the sky, the cloud sea, water and waterfalls. They share light and haze through global uniforms in `shaders/air.gdshaderinc`.
4. Added moods. One resource holds the light, the sky, the air and the color grading of a place, and any two can be blended. The Null uses that to take over Wellspring.
5. Replaced the crowns with leafy ones, gave trunks bark, and grew grass and flowers that bend for the wind and the runner. Trees have a light version for a distance and one for their shadow, and grass shares a few meshes over all islands.
6. Lit lanterns, windows, bridges, the well, the rift and the crystals.
7. Added picture quality with an automatic mode, bright day and a frame counter to the settings.
8. Added `tools/look_test.gd`.

The renderer is still Compatibility, because it runs on nearly every computer. It has no reflections of things next to each other, no light that bounces and no shafts of light. Wet stones and water reflect the sky, the sun and the lamps. Three shaders of the old look, `foliage`, `living_stone` and `ridge`, are no longer used.

## 0.8

1. Movement: a jump and its landing keep the pace. A jump within 0.17 seconds of a landing adds 0.4 m/s, up to 11.6 m/s, and anything faster wears off. The runner turns in the air without losing speed, and slides and jumps can be pressed a little early.
2. Moved the wall kicks, the tower and the slide bench from the East Meadow to a new island, Gale Meadow, behind a rope bridge from Dawn Isle. Their suns kept their names, so saves still count them. The East Meadow has a viewpoint now.
3. Added the island atlas and a tracker that knows where the runner is. Tharser and his rift wait at the landing spot closest to the runner, and move when nobody looks.
4. One passage carries the runner through rifts: a fall opens one below, and travel uses the same transition. Only one crossing runs at a time. A second fall from the same spot leads to a landing spot, so there is no loop.
5. Added a day and night cycle with keyed moods, a sun and a moon, stars, glowing flowers and fireflies. Online it follows the clock, so friends see the same hour.
6. Composed music in three layers with a script, gave it a channel and a slider of its own, and added twelve sounds.
7. Added tips for new players, saved with the progress. Older saves only get tips about what is new.
8. Added Developer Tools with free flight, a readout and jumps to every landing spot. They pause the progress.
9. Gave every menu and the HUD one style: night blue, gold lines, and the fonts Cinzel and Alegreya Sans, both under the SIL Open Font License (`assets/fonts/`). Conversations stand at the bottom, so the island stays in view.
10. Added `tools/update_08_test.gd`.

## 0.9

1. Depth: haze now has exactly the color of the sky behind it, so far islands sink into the distance. `air_sky` in `shaders/air.gdshaderinc` draws both. The Compatibility renderer converts ALBEDO, EMISSION and the sky from sRGB once more, but not FOG; `air_seen` makes up for that. Before, haze came out far too pale.
2. Imitated volumetric fog, because the real one needs the Forward+ renderer. Banks of mist hang in the gaps around the islands (`shaders/air_bank.gdshader`) and fade where they meet land and close to the eye. Shafts of light (`environments/sun_shafts.gd`) look from every point towards the sun and count how much open sky lies on the way. They cost nothing while the sun is out of sight. Both are off on Low.
3. Clouds: the cloud sea, the banks and the high clouds share one soft palette (`air_cloud`) that stays close to the horizon of the moment.
4. Light: less light from all around, stronger contact shadows on High, and soft shade below the runner on every surface. Glow starts at 1.25, so only lamps, rifts and the sun have it.
5. Plants: warmer grass, leaves with less contrast. Waterfalls spread on their way down and end in spray.

## 1.0

1. Added The Beyond, an island of its own 1,300 meters from the valley, so neither shows behind the other. Whatever is not in sight does not draw or run; only its ground stays solid.
2. Added the road to magic: a violet rift next to Owen after the five lessons, a first look at the island, the wizard, the awakening and a drawn explanation in seven steps. All of it can be skipped, happens once and is saved. Old saves get the rift as soon as their lessons are done.
3. The violet rift uses the same passage as Tharser's. It takes the picture apart into dust on the way out. Tharser does not go to The Beyond.
4. Added magic as a mode next to moving: `MagicAbility` and `MagicRules` hold the numbers, `MagicCaster` aims and throws out of a pool of six, `MagicMastery` keeps a level of its own. An event pays XP once.
5. The Hollow take fire as damage that adds up to one of the hits they already knew. In a group the leading game decides, and the one who threw gets the XP.
6. Registered the Astral Form at level 10. The screen says that it is unlocked and that it cannot be used yet. Levels 2 to 9 are empty and shown that way.
7. Wrote 18 shaders for The Beyond: wet ground with signs that light up, a mirror image for all pools at one height, plants that react to somebody close by, crystals, rain that can stand still, lightning, streams of energy. `awakening` and `rain_beat` are global uniforms, so one value turns the whole island from violet to blue.
8. Added motion blur as a setting. It follows the turn of the camera and the speed, and leaves the middle of the picture alone.
9. Gave the runner a new body and clothes.
10. Added seventeen sounds, made with a script, and `tools/update_10_test.gd`.

The renderer is still Compatibility. So the volumetric light is imitated, the mirror is a second small picture instead of traced reflections, and particles run on the processor or in a shader.

## 1.1

1. Fireball gets a wide blast at Magic Mastery 5. `MagicAbility` has an area, a damage for it and the level that opens it. A blast hits everybody within reach once, not through walls, and each of them pays XP once. It also counts when the ball bursts on the ground next to them.
2. Built the Astral Form after the world bible: partly see-through, light in the eyes, the mark spread over the body, sparks and traces of light, faster, able to fly, stronger magic, five seconds in the beginning, and an energy of its own. Chosen here: key 2, twenty seconds to fill up, no harm from the Hollow, flying into one counts as a dash, and not during trials, so records stay fair.
3. `MagicForm` is a kind of `MagicAbility` that changes the runner instead of throwing something. The Mastery page, the save and the unlocking did not have to change for it.
4. The body in the form paints the picture behind it onto itself, so it looks like glass without arms showing through the chest. It is a single material in place of the usual one.
5. Reports between games carry the flight as a pose, and a throw says whether it is wide or blue. Everybody needs 1.1 to play together.
6. Added four sounds and `tools/update_11_test.gd`.

## 1.2

1. Added missions without an end. `MissionPlan` turns a level and a seed into pieces of land, a way between them, crystals and a goal. Friends only send each other those numbers.
2. No gap takes more than about 80 percent of the longest jump, and no obstacle asks for a move that the runner does not have. A test runner played 84 of these ways from level 2 to 90 and 45 complete missions with the Hollow in them.
3. Difficulty comes ever closer to a limit and never reaches it. The size grows until about level 50, to 2 kilometers. After that only the seed makes the difference.
4. Split the rules of the fight into `HollowField`, which Wellspring and the missions share, and gave the Hollow in missions a home that they guard.
5. The land is built in pieces over several frames while the offer is on the table, in one of two bays, so the next mission is ready before the old one goes.
6. Chosen here: the Drift, the three goals, the stars, help after four falls, one mission at a time for a group, and that a lighter mission pays less.
7. The sea of clouds moves along in long missions. Fixed a thin line of black dots in the clouds straight across from the sun.
8. Everybody needs 1.2 to play together. Added `tools/update_12_test.gd`.

## 1.2.1

1. A mission that was left before the end is kept, with its seed and the moves it was made for, and Tharser offers exactly that one again. The save keeps the last twelve. The level never goes down.
2. **Start over** on the leave page builds the same mission in the other bay, so it takes the usual rift. It is only there when nobody else is in the mission.
3. A guest who asks the host for a mission now sends the seed too, so everybody gets the one Tharser described. Everybody needs 1.2.1 to play together.

## 1.3

1. Added the Sunstep Arcane VFX Library 2.0: 120 effects as recipes, with their meshes, shaders and two textures. Its catalog, tests, thumbnails and exports are not in the game.
2. `ArcaneShow` stands between the game and the library. Its table says which effect a moment uses and how it is changed: the height that counts as its middle, parts that make no sense here, colors, and whether the game does the moving. Changed recipes only live in memory.
3. 22 effects are in use. Fireball: the flying fire, a heavier one with the wide blast, the impact and a ring of fire over the ground. Astral Form: the circle it begins in, wings, and the way back. Rifts: the violet rift and its opening, Tharser's fracture, and a figure of light for whoever leaves or arrives. The Hollow: the coming and the end of a Herald, breaking crystals, and hits in violet. Moments: the ritual, a lit anchor, a saved Wellspring, and growth of the mark or of Mastery. Moves: dash, double jump and hard landing.
4. The library adds light to what is behind it, which turns white in front of a sunlit valley. `tools/arcane_daylight.gd` makes versions of its shaders that cover what is behind them as well, so fire stays red by day.
5. Effects are made before the game starts and used again. They follow the picture quality, and moments more than 75 meters away are not drawn. One effect takes about 0.02 milliseconds of the processor per frame.
6. Nothing about the rules changed: reach, damage, prices and times are the same. Friends see each other's effects through the reports that were already sent.
7. The recipes are JSON, so the export filter now includes them. Added `tools/update_13_test.gd`.

Waiting for a spell that uses them: ice, lightning, most of the void and healing effects, shields, beams, mantles, summoning, and the weather and light of the environment effects.

## Next update

Which abilities fill levels 2 to 4 and 6 to 9, and whether the Astral Form lasts longer as the mark grows. Phases V to VII have no steps yet, and the Sanctum is still to come. The balance of the attack and of Fireball comes from simulated runners and needs people who play it, alone and in groups.

## 1.3.1

1. Calmer moves: a dash and a jump leave a few white threads of wind (`effects/wind_wisp.gd`, `shaders/wind.gdshader`) instead of the big blue effects. Three effects of the library are out of use again, so 19 are left.
2. Every landing throws up crumbs of what is underfoot, more after a longer fall (`effects/crumbs.gd`).
3. The Fireball is about a third smaller, with fewer sparks and a dimmer hit. Damage and reach are the same.
4. Fixed: on a moving stone the feet walked while the runner stood still. Speed over the ground now leaves out the speed of the ground (`RunnerMotor.own_velocity`).
5. Fixed: moss slid over moving stones, because its pattern was tied to the world. It now belongs to the stone (`Surfaces.loose`).

## 1.4

1. A playable opening for new saves (`OpeningJourney`, `HomeRoom`): a room to walk around in, a clock that stops, a rift, Tharser and his offer. Older saves go on where they were and can see it from the title screen.
2. `Chronicle` keeps the story in the save: moments that happened once, the last eight deeds, who has heard about them, and the pieces that came home. Damaged or older saves are safe; missions from before 1.4 count as pieces.
3. Tharser sends the runner to the wizard, and the violet rift waits for that. Missions and Wellspring wait for magic. Saves that already did either keep them, and following friends or helping in an attack is always possible.
4. Every finished mission brings a piece of land home. Eighteen places in the sky, no collision, one mesh each.
5. Finn, Marcus, Owen and Tharser react to deeds (`VillageNews`), each deed once per person. Owen has five memories, at most one per new deed, kept as echoes.
6. The Echoes page shows three columns, so twelve echoes fit.
7. Added `tools/update_14_test.gd`.

## 1.5

1. The thread of the story (`Storyline`, `StoryGuide`, `StoryCard`, `StoryPage`): seven chapters with steps, always in sight, with a sign in the world. Nothing about a step is saved. What the save already knew says how far the story is, so older saves are in the right chapter at once.
2. Five new villagers, who walk around like Finn, Owen and Marcus do now. No navigation mesh: 46 spots and the ways between them (`VillagePaths`), checked for obstacles by a test. They keep to the right, walk around each other, watch the runner, and step out of the line of somebody who runs. Their models share the skeleton and clips of the residents.
3. Chapter VI, "Fractured Truths" (`TruthJourney`, `NightRun`): Owen's lantern, four places that remember, one evening to run through, and a choice. It has no new ability on purpose: the lantern does what the Astral Sight of the world bible would do, so that one stays free for later.
4. Typed questions (`talk/`): a linear model over hashed words, pairs of words and parts of words, 79 topics by 8192 buckets, one byte per weight. It is trained inside Godot in half a minute. 850 written answers in ten voices.
5. A villager who only comes by does not push in front of a rift, a stone or a trial (`InteractionTarget.passing`), and what the runner faces counts as closer.
6. The Echoes page is a list with one echo open, because there are eighteen now.
7. Fixed: friends could be seen in a place where the runner should be alone.
8. Added `tools/update_15_test.gd`, `update_15_folk_test.gd`, `update_15_talk_test.gd` and `update_15_online_test.gd`.

## 1.5.1

1. Developer Tools with control over everything (`DeveloperMode`, `DeveloperPage`): six pages with scenes, world, runner, story, fights and places.
2. `ScenePlayer` and `SceneActs`: 74 scenes, moments, effects and moves that can be played again, in a row and in a loop. The journeys play their own scenes with `show_again()`, so there is only one version of each. Nothing in them counts.
3. The save cannot change while the mode is on. `ParkourProgress` keeps the own save apart and counts on a copy (`rehearse`). `StoryProfile` makes up a save for every step of the story.
4. A free camera that also flies in a frozen world (`FollowCamera.let_loose`), slow motion, and a clock that stands still.
5. Missions of a chosen land and goal (`MissionPlan.search`). The same numbers still give the same mission.
6. A trip through a rift can be interrupted, also on the way to a mission.
7. Which games can play together is apart from the version now (`NetSession.COMMON_VERSION`). 1.5.0 and 1.5.1 can.
8. Fixed: a friend who joined could not see the lantern on their own hip.
9. Added `tools/update_151_test.gd`.

## 1.6

1. The Center (`environments/center`, `center`): a second way to play, from the title screen or through Tharser's rift. `CenterWar` runs the waves on top of `HollowField`, `WarPlan` holds the numbers per wave, `WarMind` what every kind does, `WarBoosts` the thirteen boosts, `CenterDesk` everything that is said or chosen.
2. The Ashborn (`hollow/ash_forge.gd`), a second side next to the Hollow: brutes, slingers and a warlord. The two sides fight each other as well. The name is a working name.
3. Weapons (`blades`): eight models of the Sunstep weapon library and swings of its Dawn animations, moved over to the skeleton of the runner with `tools/bake_strikes.gd`. A new weapon is one entry in `Armory`.
4. What the story does not say yet, nobody in the game says either: why the crystal became unstable, what the UPPER have to do with it, and whether it can be conquered. Tharser says that he does not know.
5. Ordinary subjects such as cookies, pets, phones and sums (`OddSubjects`). A list of words finds the subject, and every voice has an answer in `ODD`. Whoever does not understand a question says so. Three new topics for `TopicEar`: the crystal, the war and weapons.
6. Whoever asks Tharser in their own words to go somewhere gets a rift (`TutorialJourney.asked_to_travel`).
7. Friends: the leader of the game leads the waves, everybody keeps their own health and boosts. `RunnerState` has the weapon in it, so only 1.6 plays with 1.6.
8. Developer Tools: any wave, boosts and Ashborn on demand, the crystal and every weapon as a scene.
9. Added `tools/update_16_test.gd` and `tools/build_center_audio.py`.

## 1.7

1. The arena of The Center comes from the package `environment.the_centre` 1.1.0. `tools/bake_centre.gd` turns its GLB into `assets/centre/centre.scn`: 102 pieces instead of 618, baked shade in `UV2.y`, sway in `UV2.x`, the kind of finish in `COLOR.a`, collision, a loop of 60 seconds for what drifts, and a simple copy of the columns that only casts shadows. Run it with `godot --headless --path . --script res://tools/bake_centre.gd -- /path/to/The_Centre.glb`. The GLB itself is not part of the project.
2. Its finishes are in `shaders/center`: stone (also brass, cloth, leaves, moss, fault lines), the crystal, the sky and the far worlds. They light themselves a little with the colors of the nebula, so the arena needs one sun.
3. `CenterLayout` has the new sizes: the floor runs to 49 meters, the fight stays within 42, the crystal hangs at 17.1. What stands on the floor comes from `CentreMason`, in the same style.
4. `TheCenter.pulse` sends a ring of light over the floor when a wave comes. `TheCenter.set_detail` leaves out dust, rubble and the far city on Low.
5. Runners stand somewhere else than in 1.6, so only 1.7 plays with 1.7.
6. Added `tools/update_17_test.gd`.

## 1.8

1. Balance, after playing 1.7: a runner got strong too fast, levels did not change the attacks, and the Fireball felt like an ultimate.
2. Fireball (`resources/magic/fireball.tres`): 12 damage at level 1 and 6% of that more per level. The wide blast starts at 1.9 meters and does half the damage. The large effects and the full blast now belong to the Astral Form only.
3. Magic Mastery (`mastery_rules.tres`) runs to level 20, asks for more XP and pays about half for each of them. Old saves keep their level.
4. Weapons follow Parkour Mastery (`ParkourProgress.might`): 90% at level 1, 117.5% at level 12. All training asks for about 40% more XP.
5. The Hollow get 6% tougher with every level of a mission or an attack, up to 2.2 times (`HollowField.hardened`). The Herald already gets more lives and is left out.
6. Most boosts at The Center are a bit smaller (`WarBoosts`).
7. Damage goes to the leading game in halves, so only 1.8 plays with 1.8.
8. Added `tools/update_18_test.gd`.

## 1.8.1

1. What you see stops you. Rocks, the boards of fences, railings, rope rails, signs, lanterns, benches, the legs of platforms, chimneys and the walls of Stonebridge had no collision. Hitboxes of the mill follow its slanted wall.
2. Small things are on physics layer 6 (`WorldKit.SMALL`, set with `WorldKit.firm`). The runner and the villagers are stopped by it and can vault it, the camera looks past it.
3. Rocks get two hulls each from their own mesh (`ValleyVegetation._harden_rocks`). Pebbles below 0.28 meters stay soft. No rock lies on a trail or where villagers walk.
4. A few signs and one fence moved beside the path they stood on.
5. Added `tools/update_181_test.gd`. 1.8.1 plays with 1.8.0.

## 1.9

1. Water, the first step of the new main island. The brook, the tarn and the school stream are grids now (`Brook._sheet`) that carry their depth, flow and distance to the bank. `shaders/brook.gdshader` shows the bed, bends it, and draws waves, foam, rings and the sky; `brook_plain.gdshader` is the lighter one for Low. The shared half is in `water.gdshaderinc` and `water_fragment.gdshaderinc`.
2. `WaterMap` knows the level of all water (`level`, `depth`, `column`). Anything that has to know whether it is wet asks there. Home, The Center and The Drift have none.
3. The brook is about 2.6 meters deep in the middle and the plunge pool over 3 (`ValleyGround._hollow_out`), the tarn is 1.75 meters deeper. Stones, rocks and posts in the water reach the bed.
4. `RunnerMotor.Mode.SWIM`: wading slows the runner down, deep water floats them, Ctrl dives, Space rises and leaps out at the surface. The numbers are in the Water group of `movement_tuning.gd`.
5. `WaterWake` gives runners, friends included, their splashes, rings, bubbles, drips and sounds. `WaterRings` holds the 12 newest rings for the shader and `Splash` is a small pool of drops.
6. Under water `UnderwaterView` colors the edges of the picture and muffles the sound, and the shader global `water_eye` turns the air blue for everything that uses `air.gdshaderinc`. The camera stays on one side of the surface.
7. Seven new sounds, made by `tools/build_water_audio.py`.
8. Friends see each other swim, so only 1.9 plays with 1.9.
9. Added `tools/update_19_test.gd`.

## 1.9.1

1. Trees in one piece. `tools/bake_trees.gd` lays one skin over the stem, the branches and the roots and writes `assets/trees/trunk.res` and `trunk_light.res`, the version for shadows and for the distance. Change the shape there and run it again. The tubes of `PlantForge._limb` are still used in The Beyond.
2. `shaders/bark.gdshader` is the finish of a trunk: calmer bark without black streaks, grain that runs over from one limb into the next, moss at the foot and some light below the crown.
3. `leaves.gdshader`: near the lens sprigs shrink and round shapes open up between their leaves, instead of fading in a pattern of dots. The underside of a crown is no longer black.
4. Nothing moved and no hitbox changed, so 1.9.1 plays with 1.9.0. Added `tools/update_191_test.gd`.

## 1.10

1. `tools/build_clouds.py` (Python, numpy and PIL) makes the shapes of all clouds: `cloud_deck.png` (a tile of heaps), `cloud_heaps.png` (four clouds of their own) and `cloud_range.png` (a row along the horizon). Red and green hold the slope, blue how open a spot is, alpha the height or the outline. No light is painted in, so they follow every hour of the day.
2. `shaders/clouds.gdshaderinc` lights them all in the same way.
3. `cloud_sea.gdshader`: the sea of clouds has real hills of 27 m now, in two layers that drift past each other, with the shade of one heap on the next. The grid is fine around the islands and coarse towards the horizon. `Cloudscape.set_detail` sets how far that shade is followed: not on Low, 3 places on Medium, 5 on High.
4. `cloud_card.gdshader`: 48 clouds rise from that sea or sail between the far islands, drawn in one go.
5. `willow_sky.gdshader`: a deck of heaps overhead and three ranges of cloud behind each other along the horizon.
6. `air_bank.gdshader` also draws ground mist over the brook and in the hollows when the air is damp, in the early morning. Not on Low.
7. `shaders/cloud_puff.gdshader` is no longer used and can be deleted.
8. Nothing that can be touched has changed, so 1.10 plays with 1.9. Added `tools/update_110_test.gd`.
9. The smoke test no longer fails now and then because another villager happens to stand nearer.

## 1.11

1. Darker nights: `resources/moods/night.tres`. Lanterns, windows, the moon and the mark carry the light now.
2. Stars: `star_field` in `shaders/willow_sky.gdshader`. Three sets, from dust to a few bright ones with a soft glow, a river of stars with dark lanes, and now and then one that falls. They fade near the moon and in the haze below. Every mood with `stars` above 0 gets them.
3. The moon has plains and a little shade at its rim.
4. Settings: a row of buttons and a slider for the time of day, in place of Light. `SkyMood.MOMENTS` holds the hours of the buttons, `SkyMood.choose(moves, hour)` sets them. Old settings are taken over: always evening and bright day become those hours.
5. At a fixed hour every island has the same light. Before, Dawn Isle and Wellspring had their own in the evening setting.
6. Who keeps the night for good still finds all villagers up. They only go to bed when the day moves on by itself.
7. Nothing that can be touched has changed, so 1.11 plays with 1.9 and 1.10. Added `tools/update_111_test.gd`.
8. The islands test no longer fails now and then because Marcus happens to stand beside Tharser.
