extends Node
## Writes the running siege down in every break and after everything that is done there. A child of the arena.

const Last := preload("res://last/last.gd")

var _app: Node


func _init(app: Node) -> void:
	_app = app
	app.siege.noted.connect(_note)


func _note() -> void:
	if Last.open() and _app.siege.step in [_app.siege.Step.LEVEL, _app.siege.Step.SHOP] and not _app.run.finished:
		Last.keep(Last.State.pack(_app))
