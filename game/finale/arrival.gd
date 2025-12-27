extends Node3D
## Makes the arrival of 死, 將 and 龍 an event: a card with the name, a dark gust with lightning, a column
## of light and a mark on the ground. Only a picture. The fight goes on, and nothing here draws from
## the random numbers of the game, so the same seed still gives the same game.

## For the music. Nobody leaves unbeaten: the round waits for the fall, see siege.gd.
signal entered(glyph: String)
signal settled(glyph: String) # The entrance is over, the boss is not.
signal left(glyph: String, fell: bool)

const Props := preload("res://finale/props.gd")
const GONE := 2.2 # Seconds until the mark on the ground is away.
const LANDING := {"死": .30, "將": 1.0, "龍": 1.0} # When the ground shakes.
const FLIGHT := {"龍": .7} # Seconds in the air before that begins.
const LIGHT := {"死": Color("ff4128"), "將": Color("ffc25a"), "龍": Color("ff6a2c")}

var beaten := {} # Glyph -> how often it fell.
var card := preload("res://finale/card.gd").new()
var _app: Node3D
var _last := 0 # The instance that arrived last.
var _glyph := ""
var _here := false
var _entering := false
var _age := GONE
var _landed := true
var _mark := Props.flat(preload("res://finale/arrival.gdshader"), 10.0, -6)
var _column := Props.upright(preload("res://finale/column.gdshader"), 1.0, 1)
var _burst := Props.motes(70, {"way": 2, "size": .07})


func setup(app: Node3D) -> void:
	_app = app
	app.overlay.add_child(card)
	for piece: MeshInstance3D in [_mark, _column, _burst]:
		piece.hide()
		add_child(piece)
	_mark.position.y = .045
	app.run.round_over.connect(func(_number: int) -> void: _leave(false))


func _process(delta: float) -> void:
	var guest: Node3D = _app.siege.giant if is_instance_valid(_app.siege.giant) else null
	if guest and guest.get_instance_id() != _last:
		_last = guest.get_instance_id()
		_begin(guest, guest.GLYPH if &"GLYPH" in guest else "將" if guest.has_signal(&"summon") else "死")
	if _entering and not card.playing():
		_entering = false
		settled.emit(_glyph)
	if _age < GONE:
		_age = minf(GONE, _age + delta)
		_draw_arrival()
	# The card tells the same, and it leads the eye to the health bar.
	_app.siege.boss_bar.modulate.a = 0.0 if card.playing() else 1.0


func _begin(guest: Node3D, glyph: String) -> void:
	_glyph = glyph
	_age = -FLIGHT.get(glyph, 0.0)
	_landed = false
	_here = true
	_entering = true
	guest.connect(&"destroyed", _leave.bind(true), CONNECT_ONE_SHOT)
	global_position = Vector3(guest.global_position.x, 0, guest.global_position.z)
	card.present(glyph, _app.run.held + 1, signf(global_position.x - _app.pilot.global_position.x))
	_app.run.notice = ""
	_app.run.get_node("HUD").queue_redraw()
	var eye: Vector3 = _app.pilot.get_node("Camera").global_position
	_app.arena.evening.omen(atan2(global_position.x - eye.x, eye.z - global_position.z))
	_mark.material_override.set_shader_parameter(&"general", glyph != "死")
	for piece: MeshInstance3D in [_column, _burst]:
		piece.material_override.set_shader_parameter(&"tint", LIGHT[glyph])
	_column.material_override.set_shader_parameter(&"extent", Vector2(3.6, 15.0) if glyph != "死" else Vector2(5.0, 9.0))
	entered.emit(glyph)


func _leave(fell: bool) -> void:
	if not _here:
		return
	_here = false
	if fell:
		beaten[_glyph] = beaten.get(_glyph, 0) + 1
	if _entering:
		_entering = false
		settled.emit(_glyph)
	left.emit(_glyph, fell)


func _draw_arrival() -> void:
	var there := _age >= 0.0 and _age < GONE
	var blow: float = _age - LANDING[_glyph]
	_mark.visible = there
	_mark.material_override.set_shader_parameter(&"age", _age)
	# 將 and 龍 come down in it, 死 breaks out of the ground with it.
	var power := smoothstep(0.0, .12, _age) * exp(-maxf(0.0, blow) * 3.5)
	_column.visible = there and power > .01
	_column.material_override.set_shader_parameter(&"power", power * (.9 if _glyph == "死" else 1.1))
	_column.material_override.set_shader_parameter(&"slim", lerpf(.55, 1.0, exp(-maxf(0.0, blow) * 5.0)))
	_column.material_override.set_shader_parameter(&"flow", _age * (1.1 if _glyph == "死" else -1.4))
	_burst.visible = there and blow > 0.0
	_burst.material_override.set_shader_parameter(&"age", maxf(0.0, blow))
	if blow >= 0.0 and not _landed:
		_landed = true
		_app.shake.kick(1.0)
