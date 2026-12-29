extends RefCounted
## How often each short game was begun and won on this computer. The title shows it: which one do people begin again
## by themselves? Nothing is sent anywhere.

const Slot := preload("res://last/slot.gd")
const Say := preload("res://tongue/say.gd")
const FILE := "trial.json"
const VERSION := 1

static var slot := Slot.new(FILE, VERSION, fits)


static func fits(state: Dictionary) -> bool:
	return state.values().all(func(one: Variant) -> bool: return one is Dictionary and one.has("games") and one.has("wins"))


static func of(kind: String) -> Dictionary:
	return slot.look().get(kind, {"games": 0, "wins": 0})


static func add(kind: String, won: bool) -> void:
	var all: Dictionary = slot.look().duplicate(true)
	var one: Dictionary = of(kind).duplicate()
	one.games = int(one.games) + 1
	one.wins = int(one.wins) + int(won)
	all[kind] = one
	slot.keep(all)


## For the title. "" before the first game.
static func told(kind: String) -> String:
	var one := of(kind)
	return Say.put("玩过 %d 局　赢 %d", [one.games, one.wins]) if one.games else ""
