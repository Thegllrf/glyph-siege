extends RefCounted
## One run of 造字 without any picture: money, shop, bench, board, and which rival comes next.
## A place is Vector2i(SHOP, BENCH or GRID, number). The same seed gives the same shop and the same rivals.

const Words := preload("res://zaozi/words.gd")
const Board := preload("res://zaozi/board.gd")
const Fight := preload("res://zaozi/fight.gd")
const Rivals := preload("res://zaozi/rivals.gd")
const Slot := preload("res://last/slot.gd")
signal changed() # Something was done in the shop.
enum { SHOP, BENCH, GRID }
const OFFERS := 5
const SEATS := 6
const WINS := 10
const LOSSES := 5
const ROUNDS := WINS + LOSSES - 1
## What every round brings, won or lost. What is left over stays.
const INCOME := [12, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13, 14, 14, 15]
const CHEAP_ROLLS := 3 # In a round for one coin each. After that they cost two.

## The run that waits, with the deeds of zaozi.gd. The number goes up when a value gets another meaning.
static var slot := Slot.new("zaozi_run.json", 1, fits)
var number := 1 # Of the round.
var wins := 0
var losses := 0
var coins := 0
var rolls := 0
var offers: Array[Dictionary] = [] # {piece, locked}. An empty piece is sold.
var bench := PackedStringArray()
var board := Board.new()
var rival := {} # {text, name, main}
var dice := RandomNumberGenerator.new()


func _init(start: int) -> void:
	dice.seed = start
	bench.resize(SEATS)
	for i in OFFERS:
		offers.append({"piece": "", "locked": false})
	_begin_round()


## All money that somebody has had by the end of the shop of this round.
static func purse(round_number: int) -> int:
	var sum := 0
	for i in mini(round_number, INCOME.size()):
		sum += INCOME[i]
	return sum


func is_over() -> bool:
	return wins >= WINS or losses >= LOSSES


func _begin_round() -> void:
	coins += INCOME[mini(number, INCOME.size()) - 1]
	rolls = 0
	_stock()
	var list: Array = Rivals.BOARDS[mini(number, Rivals.BOARDS.size()) - 1]
	rival = Rivals.meet(list[dice.randi_range(0, list.size() - 1)])


## New goods in every place that is not locked. The first new one always goes with something that the player
## has already, so that nobody has to wait for luck alone. Who has nothing yet gets two that go together.
func _stock() -> void:
	var partner := owned()
	var lone := partner == ""
	for offer in offers:
		if offer.locked and offer.piece:
			continue
		offer.locked = false
		offer.piece = _draw(partner)
		partner = offer.piece if lone else ""
		lone = false


## A piece by chance. With a partner: one that forms a character with a piece of that text.
func _draw(partner := "") -> String:
	var chances := {}
	for row: Array in Words.CHANCES:
		if number >= row[0]:
			chances = row[1]
	var useful := {}
	if partner:
		for word: String in Words.WORDS:
			var parts := Words.parts(word)
			for piece in parts:
				if partner.contains(parts.erase(parts.find(piece))) or parts.length() == 3 and partner.contains(piece):
					useful[piece] = true
	var weights := {}
	var sum := 0
	for price: int in chances:
		var pieces := Words.PIECES.keys().filter(func(piece: String) -> bool: return Words.PIECES[piece].price == price)
		for piece: String in pieces:
			if useful.is_empty() or useful.has(piece):
				weights[piece] = chances[price] * 60 / pieces.size()
				sum += weights[piece]
	if sum == 0:
		return _draw()
	var at := dice.randi_range(1, sum)
	for piece: String in weights:
		at -= weights[piece]
		if at <= 0:
			return piece
	return weights.keys().back()


## All pieces on the board and on the bench, in one text.
func owned() -> String:
	return "".join(board.cells) + "".join(bench)


func roll_price() -> int:
	return 1 if rolls < CHEAP_ROLLS else 2


func reroll() -> bool:
	if coins < roll_price():
		return false
	coins -= roll_price()
	rolls += 1
	_stock()
	changed.emit()
	return true


func lock(slot: int) -> void:
	if offers[slot].piece:
		offers[slot].locked = not offers[slot].locked
		changed.emit()


func look(place: Vector2i) -> String:
	match place.x:
		SHOP:
			return offers[place.y].piece
		BENCH:
			return bench[place.y]
	return board.cells[place.y]


func _put(place: Vector2i, content: String) -> void:
	if place.x == BENCH:
		bench[place.y] = content
	elif place.x == GRID:
		board.cells[place.y] = content
	else:
		offers[place.y].piece = content


## What a hand takes from a place: all of it, or only what a frame holds.
func grip(place: Vector2i, inner := false) -> String:
	var content := look(place)
	return content[1] if inner and content.length() == 2 else content


## Moves a piece, buys it if it comes from the shop, and joins or exchanges it with what lies there already.
func move(from: Vector2i, to: Vector2i, inner := false) -> bool:
	var held := grip(from, inner)
	if held == "" or from == to or to.x == SHOP:
		return false
	if from.x == SHOP and coins < Words.price(held):
		return false
	var there := look(to)
	var after := Board.joined(there, held)
	var spare := from
	if after == "":
		after = held
		# What was there goes where the piece came from, or to the bench.
		if from.x == SHOP or look(from) != held:
			spare = Vector2i(BENCH, seat())
			if spare.y < 0:
				return false
	else:
		there = ""
	if from.x == SHOP:
		coins -= Words.price(held)
		offers[from.y].piece = ""
		offers[from.y].locked = false
	else:
		_put(from, look(from)[0] if look(from) != held else "")
	if there:
		_put(spare, there)
	_put(to, after)
	changed.emit()
	return true


## The first free place on the bench, -1 if there is none.
func seat() -> int:
	return bench.find("")


static func refund(content: String) -> int:
	var sum := 0
	for piece in content:
		sum += (Words.PIECES[piece].price + 1) / 2
	return sum


func sell(from: Vector2i, inner := false) -> bool:
	var held := grip(from, inner)
	if held == "" or from.x == SHOP:
		return false
	coins += refund(held)
	_put(from, look(from)[0] if look(from) != held else "")
	changed.emit()
	return true


## Fights the rival of this round. The run goes on with `next()`.
func fight() -> Dictionary:
	var result := Fight.fight(board, Board.from_text(rival.text), number, dice.randi() & 0x7fffffff)
	if result.winner == 0:
		wins += 1
	else:
		losses += 1
	return result


func next() -> void:
	number += 1
	_begin_round()


## All of it in plain values, to go on later. Only between two fights.
func pack() -> Dictionary:
	return {"number": number, "wins": wins, "losses": losses, "coins": coins, "rolls": rolls, "offers": offers.duplicate(true),
		"bench": bench.duplicate(), "cells": board.cells.duplicate(), "rival": rival.text, "dice": [dice.seed, dice.state]}


static func unpack(state: Dictionary) -> RefCounted:
	var run: RefCounted = new(0)
	for part in ["number", "wins", "losses", "coins", "rolls"]:
		run.set(part, state[part])
	run.offers.assign(state.offers.duplicate(true))
	run.bench = state.bench.duplicate()
	run.board.cells = state.cells.duplicate()
	run.rival = Rivals.meet(state.rival)
	run.dice.seed = state.dice[0]
	run.dice.state = state.dice[1]
	return run


## "第 3 回合 2 胜 0 败" for the title, empty if no run waits.
static func told() -> String:
	var state := slot.look()
	return "第 %d 回合 %d 胜 %d 败" % [state.number, state.wins, state.losses] if state else ""


## Whether this version of the game knows everything in it.
static func fits(state: Dictionary) -> bool:
	if not state.has_all(["number", "wins", "losses", "coins", "rolls", "offers", "bench", "cells", "rival", "dice", "deeds"]):
		return false
	if state.offers.size() != OFFERS or state.bench.size() != SEATS or state.cells.size() != Board.CELLS or Board.from_text(state.rival) == null:
		return false
	var pieces: String = "".join(state.bench) + "".join(state.cells) + "".join(state.offers.map(func(offer: Dictionary) -> String: return offer.piece))
	return Words.PIECES.has_all(pieces.split("", false)) and state.wins < WINS and state.losses < LOSSES
