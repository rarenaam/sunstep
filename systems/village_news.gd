class_name VillageNews
extends RefCounted
## What people say about something the runner did. Every deed gets one line per
## person at most, and "" means that this person has nothing to say about it.

const LANDS := {
	"meadow": "a green meadow", "autumn": "an autumn wood", "pines": "a cold pine wood",
	"blossom": "an orchard in blossom", "dusk": "a land in evening light"
}
const HERALD := 2

## The newest thing this person has not talked about yet, or "".
static func pick(who: String, chronicle: Chronicle) -> String:
	var deed := chronicle.news_for(who, func(found: Dictionary) -> bool: return not line(who, found).is_empty())
	return "" if deed.is_empty() else line(who, deed)

static func line(who: String, deed: Dictionary) -> String:
	match who:
		"Finn": return _finn(deed)
		"Marcus": return _marcus(deed)
		"Owen": return _owen(deed)
		"Tharser": return _tharser(deed)
	return ""

## The first of the lines is for the very first time.
static func _one_of(deed: Dictionary, lines: Array) -> String:
	return lines[0 if int(deed.get("level", 0)) == 1 else int(deed.get("n", 0)) % lines.size()]

static func _land(deed: Dictionary) -> String:
	return LANDS.get(deed.get("land", ""), "a piece I do not know")

static func _big(words: String) -> String:
	return words.left(1).to_upper() + words.substr(1)

static func _finn(deed: Dictionary) -> String:
	match deed.id:
		"school":
			return "The red one says you finished his school. I tried it once. I never got past the rails.\n\nThen my map is of some use to you now. Follow the signs. Or do not."
		"magic":
			return "You went into that violet thing next to Owen, and you came out again. I stay away from it. My compass spins when I stand too close.\n\nIs your hand warm, or do I imagine that?"
		"mastery":
			return "" if int(deed.get("level", 0)) < 5 else "There was a bang behind the hill, and every bird on the island got up at once.\n\nThat was you. Was it not?"
		"mission":
			return _one_of(deed, [
				"There is something new in the sky. I looked at it through my glass: %s. It was not there this morning.\n\nI have stopped drawing my map in ink." % _land(deed),
				"Another one came home. I climbed up to Sun Ridge for a better look. It is %s, and I swear there is a light on it." % _land(deed),
				"Visitors ask me when the sky will be full. I tell them to ask you.\n\nThis time it was %s. I gave it a name already, but I am not telling you which." % _land(deed)])
		"wellspring":
			return "They came back to Wellspring, and so did you. I keep two colors of ink for that island.\n\nI hope the grey one dries out."
		"well_lost":
			return "The east went grey again. Nobody here says it out loud, but everybody looks that way.\n\nYou will get it back. I did not change the map."
		"trial":
			return "I happened to stand near the %s. By the time I found my watch, you were gone.\n\nMarcus writes the times down. I only watch." % deed.get("title", "trial")
		"suns":
			return "%d suns. When I drew my first map I counted seventeen of them, and I never reached a single one." % int(deed.get("count", 0))
	return ""

static func _marcus(deed: Dictionary) -> String:
	var falls := int(deed.get("falls", 0))
	var hits := int(deed.get("hits", 0))
	match deed.id:
		"school":
			return "Five lessons done! Do not let it go to your head.\n\nNow you link them. A jump into a slide into a vault, until nobody can tell where one stops and the next one starts."
		"magic":
			return "So now you throw fire as well. I am impressed. It does not carry you across a gap, though.\n\nKeep your feet as good as your hands."
		"mastery":
			return "" if int(deed.get("level", 0)) < 5 else "My training walls are warm. I am not asking any questions.\n\nJust leave them standing."
		"mission":
			if falls + hits == 0:
				return "Not one fall, and nobody touched you. I asked your red friend twice, to be sure.\n\nWhat do I still have to teach you?"
			if int(deed.get("goal", 0)) == HERALD:
				return "I heard you stood in front of a big one. It runs straight at you, does it not? And you step aside at the very last moment.\n\nThat is no magic. That is footwork."
			if falls >= 6:
				return "You fell %d times out there. Good. Whoever never falls is not trying anything new.\n\nLook where you want to land. Not where you are afraid to." % falls
			if hits >= 3:
				return "They got to you %d times. I know why: you stop to look around.\n\nKeep running, and look while you run." % hits
			return _one_of(deed, [
				"You brought one back. I saw it float in while I was stretching.\n\nNext time, faster.",
				"Another piece. Your landings are getting quieter, did you notice? That is how I know somebody is getting good."])
		"gave_up":
			return "You turned around halfway. That is fine. It is the same mission when you go back, so you know half of it already.\n\nShake out your legs and try again."
		"wellspring":
			return "You held Wellspring on your own two feet. I tell everybody that I trained you.\n\nIt is a little bit true."
		"well_lost":
			return "You lost the well. I once trained a whole year for a race, and lost it by one step.\n\nYou go again. That is the only trick I know."
		"trial":
			if deed.get("rating", "") == "gold":
				return "Gold on the %s! I was going to say something about your corners. Never mind.\n\nShow me that again." % deed.get("title", "trial")
			return "%s on the %s. You lose your time in the corners, not on the straights.\n\nThere is always a line that is a little shorter." % [str(deed.get("rating", "")).capitalize(), deed.get("title", "trial")]
	return ""

static func _owen(deed: Dictionary) -> String:
	match deed.id:
		"school":
			return "So you are staying. I thought you might.\n\nEat something. You look like somebody who forgets that."
		"magic":
			return "I set up my stall, I turn around, and there is a hole in the air. All my life a merchant, and now this.\n\nYou smell of rain. Was it raining in there?"
		"mastery":
			return "" if int(deed.get("level", 0)) < 3 else "I felt a warm wind just now, and there was no wind.\n\nBe careful with that near the awning."
		"mission":
			return _one_of(deed, [
				"That piece you brought back. I looked at it until my tea was cold.\n\nI think I have walked there once. When you could still walk there.",
				"Every time one comes back I think: now I will see where the road went. And then it is another piece.\n\nDo not stop, though.",
				"All those years the sky was so empty that you no longer noticed. Until there is something in it again."])
		"wellspring":
			return "You held them off. Here, take an apple.\n\nIt is not much for a whole island. I know."
		"well_lost":
			return "It went grey again. I did not look. I know what it looks like."
		"suns":
			return "%d of those sparks are in your neck now. They were always looking for a place to stay.\n\nBetter there than in a rock." % int(deed.get("count", 0))
	return ""

static func _tharser(deed: Dictionary) -> String:
	var falls := int(deed.get("falls", 0))
	match deed.id:
		"phase":
			return TutorialJourney.praise(int(deed.get("level", 1)))
		"mission":
			if int(deed.get("goal", 0)) == HERALD:
				return "A Herald. The last time I stood in front of one, there were five of us. Four went home.\n\nYou came back and asked for the next mission. I do not know whether to be proud or worried."
			if int(deed.get("stars", 0)) >= 3:
				return "Fast and clean. I saw that anchor burn from here, before I saw you.\n\nThat is one more they will never drink."
			if falls >= 6:
				return "I caught you %d times out there. My arms are fine, thank you for asking.\n\nYou also got up %d times. Remember that number, not the other one." % [falls, falls]
			return "It came in quietly. %s. Look up, next time you cross the plaza.\n\nThat is one more they will never drink." % _big(_land(deed))
		"gave_up":
			return "You came back without it. A runner who knows when to turn around lives longer than one who does not.\n\nThat piece still drifts out there, exactly as you left it."
		"wellspring":
			return "Wellspring breathes. Somebody will write that down as my work.\n\nI will tell them whose it was."
		"well_lost":
			return "We lost it today. We, not you. I held the rift, and that was not enough either.\n\nThe well is still there. So are we."
		"mastery":
			return "" if int(deed.get("level", 0)) < 3 else "Your fire has grown. I can see it in the way you hold your hands.\n\nI never got that far. I never even got the first step."
		"trial":
			return "" if deed.get("rating", "") != "gold" else "Marcus does not stop talking about your time on the %s. I pretend that I am not listening." % deed.get("title", "trial")
		"suns":
			return "" if int(deed.get("count", 0)) < 17 else "All seventeen. Whoever poured that light into the rock would have liked to meet you."
	return ""
