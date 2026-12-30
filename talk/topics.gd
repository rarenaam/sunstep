class_name Topics
extends RefCounted
## Everything a question can be about, as TopicEar knows it.
##
## Per topic: the question as it stands on a button, who knows most about it,
## what lies close to it, and what has to have happened before anybody brings it
## up. Without a question nobody ever offers it, but it can be typed.

const ALL := {
	# --- Small talk ---
	"hello": ["", "", ["work", "village"]],
	"bye": ["", "", []],
	"thanks": ["", "", ["next"]],
	"how": ["How are you?", "", ["work", "like"]],
	"who": ["Who are you?", "", ["work", "past", "like"]],
	"work": ["What do you do all day?", "", ["past", "like", "house"]],
	"past": ["Where are you from?", "", ["lost", "broke", "house"]],
	"house": ["Where do you sleep?", "", ["village", "food"]],
	"like": ["What do you like?", "", ["dream", "food", "music"]],
	"fear": ["What are you afraid of?", "", ["hollow", "future", "dream"]],
	"dream": ["What do you wish for?", "", ["future", "fear", "like"]],
	"friend": ["Are we friends?", "", ["like", "praise"]],
	"praise": ["", "", ["like"]],
	"insult": ["", "", ["how"]],
	"joke": ["Do you know a joke?", "", ["secret", "music"]],
	"real": ["", "", ["who", "earth"]],
	"secret": ["Do you know a secret?", "", ["anchor", "joke"]],
	"sorry": ["", "", ["how"]],
	"yes": ["", "", []],
	"no": ["", "", []],
	"why": ["", "", []],
	"more": ["", "", []],
	# --- The world ---
	"village": ["What is this place?", "Finn", ["places", "broke", "mill"]],
	"broke": ["What happened to this world?", "Owen", ["hollow", "past", "places"]],
	"places": ["Where can I go?", "Finn", ["rift", "beyond", "suns"]],
	"rift": ["What are those rifts?", "Tharser", ["earth", "places", "beyond"]],
	"anchor": ["What is that ring in the north?", "Finn", ["broke", "upper", "missions"]],
	"essence": ["What is Astral Essence?", "Tharser", ["mark", "suns", "hollow"]],
	"mark": ["What is this blue mark?", "Tharser", ["upper", "essence", "suns"]],
	"upper": ["Who are the UPPER?", "Tharser", ["mark", "hollow", "strong"]],
	"hollow": ["What are the Hollow?", "Tharser", ["null", "well", "strong"]],
	"null": ["What is the Null?", "Tharser", ["hollow", "forsaken"], "defended"],
	"forsaken": ["Who are The Forsaken?", "Tharser", ["null", "lights", "future"], "list"],
	"lights": ["How many lights came down?", "Owen", ["forsaken", "upper"], "seen"],
	"birds": ["Why did the birds leave?", "Owen", ["broke", "lights"], "birds"],
	"lantern": ["What is that blue lantern?", "Owen", ["anchor", "lamps"], "free"],
	"sky": ["Why does the sky look like that?", "Tobias", ["lamps", "places"]],
	"earth": ["What about my world?", "Tharser", ["rift", "upper"]],
	# --- What a runner does ---
	"suns": ["What are those golden suns?", "Owen", ["mark", "places"]],
	"next": ["What should I do now?", "", ["missions", "suns", "trial"]],
	"run": ["How do I run faster?", "Marcus", ["jump", "slide", "trial"]],
	"jump": ["How do I jump further?", "Marcus", ["run", "wall", "dash"]],
	"dash": ["How does the dash work?", "Marcus", ["jump", "mark"]],
	"wall": ["Can I run along walls?", "Marcus", ["jump", "dash"]],
	"slide": ["How do I slide?", "Marcus", ["run", "trial"]],
	"blink": ["", "Marcus", ["dash", "form"]],
	"fall": ["What happens when I fall?", "Marcus", ["rift", "jump"]],
	"trial": ["How do I win a medal?", "Marcus", ["run", "suns"]],
	"missions": ["What is a mission?", "Tharser", ["anchor", "herald", "places"], "pieces"],
	"well": ["What is Wellspring?", "Tharser", ["hollow", "places"], "phase2"],
	"herald": ["What is a Herald?", "Tharser", ["missions", "strong"], "mission"],
	"magic": ["How does magic work?", "The wizard", ["form", "beyond", "hollow"], "sent"],
	"form": ["What is the Astral Form?", "The wizard", ["magic", "mark"], "magic"],
	"beyond": ["What is The Beyond?", "The wizard", ["wizard", "rift"], "sent"],
	"center": ["What is that crystal?", "Tharser", ["war", "hollow", "broke"], "crystal"],
	"war": ["Who fights at The Center?", "Tharser", ["center", "blades", "hollow"], "crystal"],
	"blades": ["Where do I get a weapon?", "Tharser", ["war", "strong"], "crystal"],
	"school": ["What is Dawn Isle?", "Marcus", ["run", "trial"]],
	"friends": ["", "Tharser", ["missions", "rift"]],
	"keys": ["", "Marcus", ["next", "run"]],
	# --- The people ---
	"finn": ["What do you think of Finn?", "Finn", ["places", "marcus"]],
	"marcus": ["What do you think of Marcus?", "Marcus", ["school", "finn"]],
	"owen": ["What do you think of Owen?", "Owen", ["shop", "past"]],
	"tharser": ["What do you think of Tharser?", "Tharser", ["upper", "strong"]],
	"wizard": ["Who is the old man in the rain?", "The wizard", ["beyond", "magic"], "sent"],
	"nell": ["What do you think of Nell?", "Nell", ["mill", "food"]],
	"tobias": ["What do you think of Tobias?", "Tobias", ["lamps", "lights"]],
	"ada": ["What do you think of Ada?", "Ada", ["flowers", "kids"]],
	"kids": ["Whose children are those?", "Nell", ["nell", "village"]],
	# --- Things ---
	"shop": ["What do you sell?", "Owen", ["food", "owen"]],
	"food": ["What do you like to eat?", "Nell", ["shop", "mill"]],
	"mill": ["Tell me about the mill", "Nell", ["food", "nell"]],
	"lamps": ["Who lights the lanterns?", "Tobias", ["sky", "tobias"]],
	"flowers": ["What grows here?", "Ada", ["water", "ada"]],
	"looks": ["", "", ["like", "friend"]],
	"music": ["Is there ever music here?", "Marcus", ["joke", "like"]],
	"strong": ["Who is the strongest?", "Tharser", ["herald", "fear"]],
	"lost": ["Did you lose somebody?", "", ["past", "broke"]],
	"future": ["What happens now?", "Tharser", ["fear", "dream", "next"]],
	"water": ["Where does the water go?", "Finn", ["places", "flowers"]],
	"love": ["Do you love somebody?", "", ["like", "friend"]],
	# It is about something, but nobody here has ever heard of it.
	"none": ["", "", []]
}

static func question(id: String) -> String:
	return ALL[id][0]

static func expert(id: String) -> String:
	return ALL[id][1]

static func near(id: String) -> Array:
	return ALL[id][2]

## What has to have happened before somebody brings it up, or "".
static func need(id: String) -> String:
	return ALL[id][3] if ALL[id].size() > 3 else ""
