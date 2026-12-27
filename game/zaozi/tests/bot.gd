extends RefCounted
## A simple player of 造字. It looks one step ahead: every piece that it can have on every cell, and takes what
## makes the board worth most. It never rearranges what stands, and knows nothing about the next rival.

const Words := preload("res://zaozi/words.gd")
const Board := preload("res://zaozi/board.gd")
const Run := preload("res://zaozi/run.gd")
## What a character is worth to it beyond its price.
const TRIPLE := 2.0
const FED := 0.5
const LOOSE := 0.56 # Per coin, for the first few pieces that wait for a partner.
const WAITING := 5
const THRIFT := 0.45 # What a coin is worth.

var taste := {} # Element or character -> factor. Gives every rival a face of its own.
var _known := {} # Text of a board -> value.


func worth(board: Board) -> float:
	var key := ",".join(board.cells)
	if _known.has(key):
		return _known[key]
	var units := board.units()
	var sum := 0.0
	var waiting := 0
	for unit in units:
		if unit.word:
			var value: float = unit.price + (TRIPLE if unit.piece.length() == 3 else 0.0)
			for next: int in unit.near:
				if Words.Wuxing.is_generating(units[next].element, unit.element):
					value += FED
			sum += value * taste.get(unit.element, 1.0) * taste.get(unit.word, 1.0)
		else:
			waiting += 1
			if waiting <= WAITING:
				sum += LOOSE * unit.price
	_known[key] = sum
	return sum


## One shop, from the first offer to the last coin worth spending.
func shop(run: Run) -> void:
	_known.clear()
	for step in 60:
		if _best_move(run):
			continue
		_clear_bench(run)
		if run.rolls < 6 and run.coins >= run.roll_price() + 3:
			run.reroll()
		else:
			break


func _best_move(run: Run) -> bool:
	var before := worth(run.board)
	var best := 0.05
	var from := Vector2i(-1, 0)
	var to := from
	var trial := run.board.copy()
	for i in Run.OFFERS + Run.SEATS:
		var place := Vector2i(Run.SHOP, i) if i < Run.OFFERS else Vector2i(Run.BENCH, i - Run.OFFERS)
		var held := run.look(place)
		if held == "":
			continue
		var cost := Words.price(held) if place.x == Run.SHOP else 0
		if cost > run.coins:
			continue
		for cell in Board.CELLS:
			var there := run.board.cells[cell]
			if there == held or there == "" and not _touches(run.board, cell):
				continue
			var after := Board.joined(there, held)
			trial.cells[cell] = after if after else held
			var gain := worth(trial) - before - cost * THRIFT
			trial.cells[cell] = there
			if gain > best:
				best = gain
				from = place
				to = Vector2i(Run.GRID, cell)
	if from.x < 0:
		return false
	if Board.joined(run.look(to), run.look(from)) == "" and run.seat() < 0:
		_clear_bench(run)
	return run.move(from, to)


## An empty cell is of interest beside others, and the middle on an empty board.
func _touches(board: Board, cell: int) -> bool:
	if board.price() == 0:
		return cell == 7
	var x := cell % Board.WIDTH
	return x > 0 and board.cells[cell - 1] != "" or x < Board.WIDTH - 1 and board.cells[cell + 1] != "" \
		or cell >= Board.WIDTH and board.cells[cell - Board.WIDTH] != "" or cell + Board.WIDTH < Board.CELLS and board.cells[cell + Board.WIDTH] != ""


func _clear_bench(run: Run) -> void:
	for seat in Run.SEATS:
		run.sell(Vector2i(Run.BENCH, seat))
