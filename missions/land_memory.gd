class_name LandMemory
extends RefCounted
## What an anchor still knows about the land it held. One line per mission, and
## always the same one for the same mission.

const LIST := {
	"meadow": ["a kite that got away, and a child who ran after it until dark", "hay on a cart, and somebody asleep on top of it", "a gate that nobody ever closed, because everybody was welcome"],
	"autumn": ["a table in the open air, with one chair too many", "the smell of apples, and a ladder against a tree", "an old dog who knew the way home better than its owner"],
	"pines": ["a lamp in a window, lit every night for somebody at sea", "snow without a single footprint, and then the first one", "two names cut into a tree, and a third one added later"],
	"blossom": ["a wedding, and rain, and nobody who went inside", "a song that everybody knew, except for the last line", "a letter that was read so often that it came apart at the folds"],
	"dusk": ["a market that stayed open until the last lantern went out", "someone on a doorstep, counting stars out loud", "a bridge where people stopped to talk, and the talk that never ended"]
}

static func of(plan: MissionPlan) -> String:
	var lines: Array = LIST[plan.land]
	return lines[posmod(plan.seed_value, lines.size())]
