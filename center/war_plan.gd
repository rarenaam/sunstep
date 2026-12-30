class_name WarPlan
extends RefCounted
## Who comes through the rifts in a wave, and how strong they are. The same
## number always gives the same kind of wave: the Hollow, the Ashborn, and then
## both of them at once. Every fifth wave somebody brings their leader.

const Kind := HollowCreature.Kind
enum Side { HOLLOW, ASH, BOTH }

const BOSS_EVERY := 5
const LIFE := [18.0, 22.0, 380.0, 58.0, 30.0, 500.0, 1.0]
## What they take from a runner's health when they hit.
const DAMAGE := [8.0, 9.0, 17.0, 13.0, 6.0, 18.0, 9.0]
## How much of a wave one of them takes up.
const COST := [0.7, 1.2, 0.0, 2.3, 1.9, 0.0, 0.0]
## So many of them walk around at once.
const ROOM := 24
const MOST_ROOM := 34

static func side_of(wave: int) -> Side:
	if is_boss(wave):
		return [Side.HOLLOW, Side.ASH, Side.BOTH][(wave / BOSS_EVERY - 1) % 3]
	return [Side.HOLLOW, Side.ASH, Side.BOTH][(wave - 1) % 5 % 3]

static func is_boss(wave: int) -> bool:
	return wave % BOSS_EVERY == 0

static func room(crowd: int) -> int:
	return mini(MOST_ROOM, ROOM + (crowd - 1) * 3)

static func life(kind: Kind, wave: int, crowd: int) -> float:
	var more := 1.0 + 0.10 * (wave - 1) + 0.0035 * (wave - 1) * (wave - 1)
	if kind == Kind.EMBER:
		return 1.0
	if kind in [Kind.HERALD, Kind.WARLORD]:
		return LIFE[kind] * more * 0.72 * (0.65 + 0.35 * crowd)
	return LIFE[kind] * more

static func damage(kind: Kind, wave: int) -> float:
	return DAMAGE[kind] * minf(1.0 + 0.045 * (wave - 1), 4.0)

static func haste(wave: int) -> float:
	return minf(1.0 + 0.012 * (wave - 1), 1.45)

## Everybody of a wave, in the order in which they come.
static func muster(wave: int, crowd: int, dice: RandomNumberGenerator) -> Array[int]:
	var side := side_of(wave)
	var left := (6.0 + wave * 2.5 + 0.04 * wave * wave) * (0.62 + 0.38 * crowd)
	left = minf(left, 150.0)
	if is_boss(wave):
		left *= 0.55
	var list: Array[int] = []
	while left > 0.0:
		var ash := side == Side.ASH or side == Side.BOTH and dice.randf() < 0.48
		var kind := Kind.BRUTE if ash else Kind.LEECH
		if ash and dice.randf() < minf(0.22 + 0.02 * wave, 0.46):
			kind = Kind.SLINGER
		elif not ash and wave > 2 and dice.randf() < minf(0.20 + 0.02 * wave, 0.48):
			kind = Kind.GAZER
		list.append(kind)
		left -= COST[kind]
	if is_boss(wave):
		var bosses: Array[int] = []
		if side != Side.ASH:
			bosses.append(Kind.HERALD)
		if side != Side.HOLLOW:
			bosses.append(Kind.WARLORD)
		for boss in bosses:
			list.insert(mini(2, list.size()), boss)
	return list

static func title(wave: int) -> String:
	var side := side_of(wave)
	if is_boss(wave):
		return ["The Herald comes for it", "The Warlord comes for it", "Two leaders want it"][side]
	return ["The Hollow", "The Ashborn", "The Hollow and the Ashborn"][side]

static func line(wave: int) -> String:
	if is_boss(wave):
		return "Watch how it winds up, and be somewhere else."
	match side_of(wave):
		Side.HOLLOW:
			return "They have come to drink from it."
		Side.ASH:
			return "They have come to carry it home."
	return "They want each other gone as much as you."
