extends RefCounted
## The grid of 造字: which piece lies where, which characters stand there, and the board as a short text.
## A cell holds "" or one piece, or a frame with the piece in it ("囗木").

const Words := preload("res://zaozi/words.gd")
const WIDTH := 5
const HEIGHT := 4
const CELLS := WIDTH * HEIGHT
const MARK := "字1:" # Begins every text. The number changes when old texts no longer fit.

var cells := PackedStringArray()


func _init() -> void:
	cells.resize(CELLS)


func copy() -> RefCounted:
	var other: RefCounted = get_script().new()
	other.cells = cells.duplicate()
	return other


## Everything that stands on the board, in reading order of the first cell:
## {word ("" for a piece alone), piece, element, cells, price, near: the units beside it}.
## Characters of three pieces are read before those of two. Of the same size the one that begins further up,
## then further left comes first, and there left and right before top and bottom.
func units() -> Array[Dictionary]:
	var owner := PackedInt32Array()
	owner.resize(CELLS)
	owner.fill(-1)
	var found: Array[Dictionary] = []
	for i in CELLS:
		if cells[i].length() == 2:
			owner[i] = found.size()
			found.append(_unit(Words.framed(cells[i]), cells[i], [i]))
	for size in 2:
		for i in CELLS:
			if cells[i].length() != 1 or owner[i] >= 0:
				continue
			for pattern: Array in Words.beginning_with(cells[i])[size]:
				var taken := _match(pattern[1], i, owner)
				if not taken.is_empty():
					for cell: int in taken:
						owner[cell] = found.size()
					found.append(_unit(pattern[0], Words.parts(pattern[0]), taken))
					break
	for i in CELLS:
		if cells[i] != "" and owner[i] < 0:
			owner[i] = found.size()
			found.append(_unit("", cells[i], [i]))
	for i in CELLS:
		if owner[i] < 0:
			continue
		for next: int in ([i + 1] if i % WIDTH < WIDTH - 1 else []) + ([i + WIDTH] if i + WIDTH < CELLS else []):
			if owner[next] >= 0 and owner[next] != owner[i] and not owner[next] in found[owner[i]].near:
				found[owner[i]].near.append(owner[next])
				found[owner[next]].near.append(owner[i])
	return found


func _match(shape: Array, at: int, owner: PackedInt32Array) -> Array[int]:
	var taken: Array[int] = []
	for part: Array in shape:
		var x: int = at % WIDTH + part[0]
		var cell: int = at + part[0] + part[1] * WIDTH
		if x < 0 or x >= WIDTH or cell >= CELLS or cells[cell] != part[2] or owner[cell] >= 0:
			return []
		taken.append(cell)
	return taken


func _unit(word: String, pieces: String, at: Array) -> Dictionary:
	var element: String = Words.WORDS[word].element if word else Words.PIECES[pieces[0]].element
	return {"word": word, "piece": pieces, "element": element, "cells": at, "price": Words.price(pieces), "near": []}


## The unit on a cell, {} for an empty one.
static func at(list: Array[Dictionary], cell: int) -> Dictionary:
	for unit in list:
		if cell in unit.cells:
			return unit
	return {}


## What lies in a cell after `held` was put there, "" if only an exchange is possible.
static func joined(there: String, held: String) -> String:
	if there == "":
		return held
	if there.length() == 1 and held.length() == 1:
		if Words.framed(there + held):
			return there + held
		if Words.framed(held + there):
			return held + there
	return ""


## Cell -> {word, missing} for every place where `held` would belong to a character.
## `missing` is the number of pieces still needed: 0, or 1 for a character of three.
func hints(held: String) -> Dictionary:
	var found := {}
	var before := units()
	var trial: RefCounted = copy()
	for cell in CELLS:
		var after := joined(cells[cell], held)
		if after == "":
			continue
		trial.cells[cell] = after
		var word: String = at(trial.units(), cell).word
		if word and (held.length() == 1 or word != Words.framed(held)):
			found[cell] = {"word": word, "missing": 0}
		elif not word:
			var hope := _promise(trial, cell, before)
			if hope:
				found[cell] = {"word": hope, "missing": 1}
		trial.cells[cell] = cells[cell]
	return found


## A character of three pieces that would need only one more on an empty cell.
func _promise(trial: RefCounted, cell: int, before: Array[Dictionary]) -> String:
	for word: String in Words.WORDS:
		if not Words.WORDS[word].has("rows") or Words.parts(word).length() != 3 or not trial.cells[cell] in Words.parts(word):
			continue
		for shape: Array in Words.shapes(word):
			for part: Array in shape:
				var start: Vector2i = Vector2i(cell % WIDTH, cell / WIDTH) - Vector2i(part[0], part[1])
				var here := 0
				var free := 0
				for other: Array in shape:
					var spot := start + Vector2i(other[0], other[1])
					if spot.x < 0 or spot.x >= WIDTH or spot.y < 0 or spot.y >= HEIGHT:
						break
					var index := spot.x + spot.y * WIDTH
					if trial.cells[index] == other[2] and (index == cell or not at(before, index).word):
						here += 1
					elif trial.cells[index] == "":
						free += 1
				if here == 2 and free == 1:
					return word
	return ""


## The element with the most pieces behind it, "" for an empty board. This is what the other side can counter.
static func main_element(list: Array[Dictionary]) -> String:
	var count := {}
	for unit in list:
		count[unit.element] = count.get(unit.element, 0) + (unit.piece.length() * 2 if unit.word else 1)
	var best := ""
	for element: String in Words.ELEMENTS:
		if count.get(element, 0) > count.get(best, 0):
			best = element
	return best


## What all pieces cost in the shop.
func price() -> int:
	return Words.price("".join(cells))


## Row by row, like the notation of a chess position: a digit for empty cells, brackets for what a frame holds.
## 字1:木口3/5/2囗[木]1/5
func to_text() -> String:
	var rows := PackedStringArray()
	for y in HEIGHT:
		var row := ""
		var empty := 0
		for x in WIDTH:
			var content := cells[y * WIDTH + x]
			if content == "":
				empty += 1
				continue
			row += (str(empty) if empty else "") + content[0] + ("[%s]" % content[1] if content.length() == 2 else "")
			empty = 0
		rows.append(row + (str(empty) if empty else ""))
	return MARK + "/".join(rows)


## The board of a text, null if the text is not one. It may come from somebody else, so nothing is taken for granted.
static func from_text(text: String) -> RefCounted:
	text = text.strip_edges()
	if text.length() > 90 or not text.begins_with(MARK):
		return null
	var rows := text.trim_prefix(MARK).split("/")
	if rows.size() != HEIGHT:
		return null
	var board: RefCounted = load("res://zaozi/board.gd").new()
	for y in HEIGHT:
		var x := 0
		var i := 0
		var row := rows[y]
		while i < row.length():
			var letter := row[i]
			if letter in "12345":
				x += int(letter)
				i += 1
				continue
			if x >= WIDTH or not Words.PIECES.has(letter):
				return null
			if row.substr(i + 1, 1) == "[":
				if row.substr(i + 3, 1) != "]" or Words.framed(letter + row[i + 2]) == "":
					return null
				letter += row[i + 2]
				i += 3
			board.cells[y * WIDTH + x] = letter
			x += 1
			i += 1
		if x != WIDTH:
			return null
	return board
