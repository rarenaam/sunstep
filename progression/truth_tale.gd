class_name TruthTale
extends RefCounted
## Everything that is said in chapter VI, "Fractured Truths". TruthJourney
## decides who says it and when.
##
## A page is a text and its answers. An answer leads to another page, or, with
## an exclamation mark, to something that TruthJourney does.

const PAGES := {
	# --- Owen, before he gives away his lantern ---
	"closing": ["I was just closing up.\n\nCome to the old arch in the north, will you? Behind the tarn. I do not want to say it down here, between the apples.",
		[["I will be there", "!close"]]],
	"arch": ["I have sold apples on that square for longer than I can say. And every evening I told myself: tomorrow I will tell somebody.\n\nToday is tomorrow.",
		[["I am listening", "night"], ["What are you doing up here?", "here"]]],
	"here": ["Looking at it. From down there you can pretend that it is an old well.\n\nI closed the stall. I have not closed the stall in thirty years.",
		[["Tell me", "night"]]],
	"night": ["I was a boy. I lived up here, in the north quarter. A bakery, a school, a street full of noise. There is nothing left of it but this path.\n\nI saw who did it. And then everybody told me, very kindly, that I could not have seen that.",
		[["I believe you", "who"], ["Who did it?", "who"]]],
	"who": ["If I say it, it is a story from a man who sells apples. I want you to see it.\n\nLook first. Then tell me that I am not mad.",
		[["How can I see it?", "lantern"]]],
	"lantern": ["This was burning that night. I came home with it in my hand, and it has not gone out since. I do not put oil in it.\n\nHold it up where something happened, and it burns like it did back then. Four places. I never had the legs for them. You do.",
		[["Take the lantern", "!lantern"]]],
	"where": ["Four places. The ridge in the west, where the birds went over. The mill. The square. And the edge in the south, behind the store.\n\nWhen the flame jumps, hold it up.",
		[["What will I see?", "what"], ["I am on my way", "!close"]]],
	"what": ["What the stones saw. They do not have an opinion about it. That is why I trust them.\n\nBe quick, once it burns. They get tired of remembering.",
		[["I am on my way", "!close"]]],
	# --- What he says about each of the four ---
	"vi_birds": ["So something was open before the lights came. That same morning.\n\nI always said that the birds knew.", [["What about the rest?", "!next"]]],
	"vi_seam": ["Straight as the seam in my awning. I told you. The Hollow gnaw. They do not cut.", [["What about the rest?", "!next"]]],
	"vi_order": ["The light, then the ground, then the Hollow. In that order. Write it down somewhere, would you?\n\nNobody ever did.", [["What about the rest?", "!next"]]],
	"vi_count": ["Seven. I knew it was seven.\n\nThey told me that I was a child, and that children count badly.", [["What about the rest?", "!next"]]],
	"all": ["All four. I can hear them from here, like glasses in a cupboard.\n\nGo ahead, across the stones. I will be at the gate before you. Do not ask how.",
		[["I will see you there", "!close"]]],
	# --- At the gate ---
	"gate": ["Do not ask me how I got across. I had thirty years to look at those stones.\n\nYou have all four. I can hear them from here.",
		[["What happens now?", "ring"], ["I am ready", "ring"]]],
	"ring": ["The ring misses a stone. It was there that night. Hold the lantern where it should be, and it will remember itself.\n\nI will not come with you. I have been in there every night for thirty years.",
		[["Then I will look for you", "!close"], ["Whose stone is it?", "stone"]]],
	"stone": ["I found it in my lantern when I came home. A splinter, no bigger than a seed. I thought it was a spark.\n\nI was a boy. I thought that somebody had given me a present.",
		[["I will bring it back", "!close"]]],
	# --- And after it ---
	"pale": ["You are pale. Sit down. No, do not sit down, it is wet.\n\nWhat did you see?",
		[["The gate was opened from this side", "open"], ["Give me a moment", "!close"]]],
	"open": ["Open? From this side?\n\nSo it was one of them. One of the ones who came down to help us.",
		[["The other six cut the ground loose, to stop it", "cut"]]],
	"cut": ["With us still on it.\n\nSo that there would be anything left at all.",
		[["Did they leave you behind?", "tears"], ["I am sorry", "tears"]]],
	"tears": ["No. One of them carried me home. Held me so tight that it hurt. I looked up, and there were tears under that hood.\n\nI never knew what to do with that. You do not cry over something that was somebody else's fault.",
		[["You are not mad, Owen", "mad"]]],
	"mad": ["No.\n\nNo, I am not, am I?\n\nThirty years. Hm. I would like to stand on the plaza for a while, and not be mad.\n\nGo and ask your red friend how many names are on his list.",
		[["I will", "!owen"]]],
	"bench": ["I am just standing here. Not being mad. It is quite pleasant.\n\nHave you asked him yet? How many went out that night, and how many came home?",
		[["I am going to", "!close"]]],
	# --- Tharser ---
	"tharser": ["You have been at the gate again. I can see it in how you stand.\n\nSay it.",
		[["How many of you came down that night?", "six"], ["Something else first", "!journey"]]],
	"six": ["Six. Six went out, six came home. It is on my list. I know the names by heart.\n\nWhy do you ask?",
		[["Owen counted seven. So did I.", "smudge"]]],
	"smudge": ["There is a smudge under the last name. I always thought that somebody had been careless with the ink.\n\nThe UPPER are not careless.",
		[["One of them held the gate open", "forsaken"]]],
	"forsaken": ["The Forsaken.\n\nThey tell recruits that story, so that they sleep badly. A god who reached into the Null, and was taken out of every book. I thought it was a story. I told it myself.",
		[["They lied to you", "lied"]]],
	"lied": ["They lied to all of us. Perhaps they had a reason. I would have liked to hear it from them, and not from a gate.\n\nI took my orders from that list for longer than you have been alive.",
		[["What do we do now?", "beside"]]],
	"beside": ["Now I stop reading lists. You ask the questions that I should have asked, and I stand next to you when the answer comes.\n\nNot in front of you. Next to you.",
		[["Next to me", "!tharser"]]],
	# --- Who may know ---
	"choice": ["They are all here. I told them that the bread was free.\n\nI could tell them. I have practiced it often enough. But you saw it, and I was a child. What do you think?",
		[["Tell them everything", "!tell"], ["Let them sleep. Keep it between us", "!keep"], ["What would you do?", "would"], ["I need to think about it", "!close"]]],
	"would": ["Thirty years ago I would have shouted it from the mill. Now I look at Pim, and I think: she sleeps so well.\n\nA truth is like that lantern. It gives light. It also never goes out again.",
		[["Tell them everything", "!tell"], ["Let them sleep. Keep it between us", "!keep"], ["I need to think about it", "!close"]]],
	"again": ["I still think about it, you know. When I count the money, or when Tobias says six.\n\nDo you think it is time?",
		[["Yes. Tell them everything", "!tell"], ["Not yet", "!close"]]]
}

## The questions after the seven lights.
const COUNTS := [
	["The lights are gone, and the stone is quiet again.\n\nHow many came down?", ["Six", "Seven", "Eight"], 1],
	["Seven came down.\n\nAnd how many went up again?", ["Five", "Six", "Seven"], 1]
]
const MISCOUNTED := "The flame leans to one side. That is not what the stone saw.\n\nIt does not mind showing you again. It has been patient for thirty years."

## Two of the UPPER, somewhere far above. The mark lets it through: seconds,
## words and how long they stay.
const COUNCIL := [
	[1.6, "“It is done, and it is closed. Some doors are better left without a name.”", 4.4],
	[6.6, "“They asked. After all this time, somebody finally asked.”", 4.0],
	[11.2, "“And if they open it again?”", 3.0],
	[14.8, "“Then they will at least know what it is. Let them know.”", 4.2]
]

## The evening on the plaza, one way or the other.
const TOLD := [
	[0.5, "Owen told them. All of it. He did not leave out a single thing.", 3.4],
	[4.6, "For a long time nobody said a word.", 2.8],
	[8.2, "Then Tobias said, very quietly: “Seven. I counted seven as well.”", 3.4],
	[12.0, "That night every lamp in Willow Run burned until the morning.", 3.4]
]
const KEPT := [
	[0.5, "Owen looked at all of them. Then he told them about the bread.", 3.4],
	[4.6, "They laughed, and he laughed with them.", 2.8],
	[8.2, "Only Tobias did not laugh. He looked at Owen, and nodded once.", 3.4],
	[12.0, "Some things are heavy. Two people can carry them.", 3.4]
]
## Who stands where when Owen speaks: spots in VillagePaths.
const CIRCLE := {"Finn": &"ring_finn", "Nell": &"ring_nell", "Tobias": &"ring_tobias", "Ada": &"ring_ada", "Jory": &"ring_jory", "Pim": &"ring_pim"}
