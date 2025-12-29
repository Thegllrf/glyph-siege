extends RefCounted
## 边走边写: the parts, the characters that they form and what each one does. Only data and what follows from it.
## A side is where the part in hand comes down, seen from the part on the board: UP is up on the screen, which never turns.

const Wuxing := preload("res://wuxing/wuxing.gd")
const Rules := preload("res://trial/rules.gd")
const Say := Rules.Say
## Each part has the colour of an element. 人 is water only because blue is easy to tell from the other four.
const PARTS := {"木": "木", "口": "金", "人": "水", "火": "火", "土": "土"}
const FIRST := ["木", "口", "人"] # In the deck from the beginning. The others come from cards.
const BAG := {"木": 3, "口": 3, "人": 2, "火": 3, "土": 2} # How many of each before the deck is shuffled again.
## parts: two in the order in which they are read. row: side by side, otherwise the first stands over the second.
## of: grows from this character with a third equal part. Those are the large ones, and 圭, which comes from a card.
## does: at most four characters, shown before it is written.
## every: seconds between two deeds. reach: metres.
const WORDS := {
	"杏": {"parts": "木口", "element": "木", "does": "修核心", "every": 3.0, "reach": 4.5},
	"呆": {"parts": "口木", "element": "水", "does": "定住", "every": 3.4, "reach": 6.0},
	"林": {"parts": "木木", "row": true, "element": "木", "does": "缠住", "every": 3.6, "reach": 5.5},
	"休": {"parts": "人木", "row": true, "element": "土", "does": "修机甲", "every": 1.8, "reach": 4.2},
	"吕": {"parts": "口口", "element": "金", "does": "震开", "every": 2.6, "reach": 6.5},
	"从": {"parts": "人人", "row": true, "element": "水", "does": "跟着打", "every": 0.8, "reach": 5.0},
	"炎": {"parts": "火火", "element": "火", "does": "烧一圈", "every": 2.6, "reach": 5.5},
	"伙": {"parts": "人火", "row": true, "element": "火", "does": "帮你射", "every": 0.4, "reach": 10.0},
	"灶": {"parts": "火土", "row": true, "element": "火", "does": "催邻字", "every": 2.0, "reach": 8.0},
	"吐": {"parts": "口土", "row": true, "element": "水", "does": "吐大浪", "every": 2.8, "reach": 12.0},
	"森": {"of": "林木", "element": "木", "does": "万木缠身", "every": 3.2, "reach": 10.0},
	"品": {"of": "吕口", "element": "金", "does": "剑雨", "every": 2.2, "reach": 12.0},
	"众": {"of": "从人", "element": "水", "does": "人潮", "every": 2.4, "reach": 13.0},
	"焱": {"of": "炎火", "element": "火", "does": "火海", "every": 2.6, "reach": 9.5},
	"圭": {"parts": "土土", "big": true, "element": "土", "does": "山崩", "every": 3.2, "reach": 9.0},
}


static func color(word_or_part: String) -> Color:
	return Wuxing.element_color(WORDS[word_or_part].element if WORDS.has(word_or_part) else PARTS[word_or_part])


## What comes out when `hand` comes down on each side of `lying`: side -> character. Sides that give nothing are not there.
static func sides(hand: String, lying: String) -> Dictionary:
	var found := {}
	for word: String in WORDS:
		var pair: String = WORDS[word].get("parts", "")
		if pair == "":
			continue
		var row: bool = WORDS[word].get("row", false)
		if pair == hand + lying:
			found[Vector2.LEFT if row else Vector2.UP] = word
		if pair == lying + hand:
			found[Vector2.RIGHT if row else Vector2.DOWN] = word
	return found


static func big(word: String) -> bool:
	return WORDS[word].has("of") or WORDS[word].has("big")


static func fits(one: String, two: String) -> bool:
	return not sides(one, two).is_empty()


## The large character that a third part makes, "" if it makes none.
static func grown(word: String, part: String) -> String:
	for next: String in WORDS:
		if WORDS[next].get("of", "") == word + part:
			return next
	return ""


## The part that lets a character grow.
static func third(word: String) -> String:
	for next: String in WORDS:
		if WORDS[next].get("of", "").begins_with(word):
			return WORDS[next].of[1]
	return ""


## Whether all of its parts are among these.
static func within(word: String, known: Array) -> bool:
	var data: Dictionary = WORDS[word]
	return within(data.of[0], known) if data.has("of") else known.has(data.parts[0]) and known.has(data.parts[1])


## How to write it, for the last page.
static func recipe(word: String) -> String:
	var data: Dictionary = WORDS[word]
	if data.has("of"):
		return Say.put("%s再来一个%s，就是%s", [Rules.named(data.of[0]), Rules.named(data.of[1]), Rules.named(word)])
	return Say.put("%s放在%s左边，就是%s" if data.get("row", false) else "%s放在%s上边，就是%s",
		[Rules.named(data.parts[0]), Rules.named(data.parts[1]), Rules.named(word)])
