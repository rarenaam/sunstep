class_name FolkTalk
extends RefCounted
## Small talk with the rest of the village. Everybody has a few things to say
## and one or two questions they like to answer. What they say follows what
## happened to the island.

## Per person, the first line whose condition holds is the newest. Without a
## condition it is simply what they always say.
const LINES := {
	"Nell": [
		["told", "I was under a table that night. I was six. My mother held my hand and counted out loud, so I would not hear the rest.\n\nNow I know what she was counting for. Thank you. I think."],
		["kept", "Owen came by for bread. He bought two loaves and stood there smiling at the wheel.\n\nIn thirty years I never saw that man smile at a wheel. What did you do to him?"],
		["defended", "The wind smells of grass again, now that the east is green. I baked something for you.\n\nOwen ate it. I am sorry."],
		["", "Mind your elbows, that is flour. Half of the island eats because that wheel turns.\n\nIf you climb onto my awning again, at least wipe your shoes."]],
	"Tobias": [
		["told", "Six. For thirty years I told everybody that I counted six. I counted seven, runner. I heard myself say six.\n\nIt was easier to be wrong than to know something."],
		["kept", "That lantern of his is gone from the stall. I looked twice.\n\nI am not asking. An old man who asks gets an answer, and then he has to carry it."],
		["lantern", "You have his lantern. He let you have it. Well, well.\n\nHold it high when the road is dark. That one shows more than the road, I always thought."],
		["night", "This is my hour. One flame, and then the next one, and in the morning all the way back.\n\nGo on, walk along. Nobody ever does."],
		["", "Four lanterns, and every one of them has its own moods. I light them, I put them out again. Thirty years now.\n\nOwen has one as well, next to his stall. That one I am not allowed to touch."]],
	"Ada": [
		["told", "I planted something at the north gate this morning. Seven bulbs, in a row.\n\nIt felt like the right number."],
		["mission", "These seeds came down with one of your pieces. I have never seen this green before.\n\nWhatever lived over there, it wants to grow here too."],
		["", "On the path, please. I know that you like the roofs better, but nothing flowers up there."]],
	"Jory": [
		["defended", "Is it true that they have no faces? Pim says that they have no faces.\n\nI am not scared. I only want to know."],
		["", "Bet you cannot catch me. Nobody can. Only Pim, and Pim cheats."]],
	"Pim": [
		["told", "Owen told us a story, and Nell cried, and then everybody ate soup.\n\nIs the one with half a blue neck still sad?"],
		["defended", "Did you hit them with fire? Did they go pop? Jory says that they go pop."],
		["", "Why is your neck blue? Does it hurt? Can I have one?"]]
}
const QUESTIONS := {
	"Nell": [
		["Does the wind ever stop?", "Once. One evening, when I was small. The sails stood still, and everybody came outside to listen.\n\nMy mother put me under the table. That is all I know about it."],
		["Who eats all that bread?", "Tobias eats for two, Ada feeds hers to the birds, and Owen pays with apples.\n\nYour red friend never eats anything. It worries me."]],
	"Tobias": [
		["Why are you not allowed to touch it?", "He says it needs no oil. A lantern that needs no oil! And it burns blue.\n\nI let him have that one. Everybody here has something they would rather not explain."],
		["What was here before the clouds?", "More of it. My brother lived two days to the south.\n\nI still leave the lantern at the south path on a little longer. It is a habit."]],
	"Ada": [
		["What are you growing?", "Whatever remembers how. The ground here has been through a lot. You have to ask it nicely.\n\nThe red ones by the cottage are the oldest. They were here when everything was still in one piece."],
		["Do the golden suns help?", "Everything leans toward them. I have a rose that turned around in one night because you took one off the roof.\n\nI am not angry. The rose is."]],
	"Jory": [
		["How does she cheat?", "She is fast."],
		["Do you want to be a runner?", "I AM a runner. I only do not have the blue thing yet.\n\nMarcus says it is about the feet. So I have half of it."]],
	"Pim": [
		["It does not hurt", "Good. Then I want one as well.\n\nThe red man says that you do not get to choose. That is also what they say about bedtime."],
		["What is your favorite place?", "The edge! You can drop things off it and count.\n\nNever tell Ada. It was her good trowel."]]
}
## Two people who need no conversation to say something back.
const GOODBYE := {"Nell": "Watch the flour", "Tobias": "Good night, Tobias", "Ada": "On the path, yes", "Jory": "You are it", "Pim": "See you, Pim"}

static func knows(who: String) -> bool:
	return LINES.has(who)

## `now` says which conditions hold.
static func opening(who: String, now: Dictionary) -> String:
	for line: Array in LINES[who]:
		if line[0] == "" or now.get(line[0], false):
			return line[1]
	return ""
