extends Node
## Child of core/sfx.gd. Hears what the main scene does not pass on: hits that iron survives, shells that burst, tokens,
## the third stamp of 象, a shield that holds, what the shop says, and the buttons of the menu.

var _known := {} # Name in the main scene -> the node that is already listened to.


func _process(_delta: float) -> void:
	var app := get_parent().get_parent()
	for part in ["weapon", "run", "forge", "siege", "menu"]:
		var node: Variant = app.get(part)
		if is_instance_valid(node) and not is_same(_known.get(part), node):
			_known[part] = node
			call("_hear_" + part, node, get_parent(), app)


func _hear_weapon(weapon: Node, sfx: Node, app: Node) -> void:
	weapon.impact.connect(func(_point: Vector3, _piercing: bool) -> void: sfx.cue("iron"))
	weapon.exploded.connect(func(_radius: float) -> void:
		if app.run.chassis == "炮": # 象 reports its ring too.
			sfx.cue("burst"))
	weapon.discharged.connect(func(strong: bool) -> void:
		if strong:
			sfx.instead("stamp", "stamp_hard"))


func _hear_run(run: Node, sfx: Node, _app: Node) -> void:
	run.hurt_feedback.connect(func(blocked: bool) -> void:
		if blocked:
			sfx.instead("start", "guard"))


func _hear_forge(forge: Node, sfx: Node, _app: Node) -> void:
	forge.gathered.connect(func(_amount: int) -> void: sfx.cue("token"))


func _hear_siege(siege: Node, sfx: Node, _app: Node) -> void:
	siege.cue.connect(func(id: String) -> void:
		if get_tree().paused: # The shop.
			sfx.instead(id, {"evolve": "buy", "hit": "refuse"}.get(id, id)))


func _hear_menu(menu: Node, sfx: Node, _app: Node) -> void:
	for button: BaseButton in menu.find_children("*", "BaseButton", true, false):
		button.pressed.connect(sfx.cue.bind("start"))
