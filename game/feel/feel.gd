extends Node
## Small answers to what the player does: it hangs in core/main.tscn, waits for a game to begin and joins
## its parts to it, so the other scripts do not have to call it.

const Change := preload("res://feel/change.gd")

var _app: Node
var _joined := false


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_app = get_parent()


func _process(_delta: float) -> void:
	if not _joined and is_instance_valid(_app.run):
		_joined = true
		_join()


func _join() -> void:
	if _app.siege:
		_app.siege.prep.preview = Change.card.bind(_app.siege)
		_app.siege.bazaar.preview = Change.goods.bind(_app.siege)
