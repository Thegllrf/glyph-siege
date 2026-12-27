extends RefCounted
## The siege that waits. last/keeper.gd writes it in every break, last/state.gd knows what is in it, core/main.gd
## goes on with it or drops it. See last/slot.gd for the file.

const Slot := preload("res://last/slot.gd")
const State := preload("res://last/state.gd")
const FILE := "run.json"
const VERSION := 1

static var slot := Slot.new(FILE, VERSION, State.fits)


static func open() -> bool:
	return Slot.open()


static func look() -> Dictionary:
	return slot.look()


static func keep(state: Dictionary) -> void:
	slot.keep(state)


static func drop() -> void:
	slot.drop()
