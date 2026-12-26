extends Node3D

enum Mode { TITLE, RUNNING, PAUSED, CHOICE, RESULT, LEAVING }
const Arena := preload("res://core/arena.gd")
const Menu := preload("res://core/menu.gd")
const Effects := preload("res://core/sfx.gd")
const PILOT := "res://pilot/pilot.tscn"
const WEAPON := "res://shot/weapon.tscn"
const WAVES := "res://wave/director.tscn"
const ROUND := "res://round/run.tscn"
const FACTORY := "res://glyph/factory.gd"

static var pending_duration := 0
static var muted := false
static var selected := "弓"

var mode := Mode.TITLE
var duration := 0
var arena := Arena.new()
var menu := Menu.new()
var sfx := Effects.new()
var pilot: Node3D
var weapon: Node3D
var waves: Node3D
var run: CanvasLayer
var factory: Script
var chassis: Node3D
var evolved := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	arena.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(arena)
	add_child(sfx)
	var overlay := CanvasLayer.new()
	overlay.layer = 20
	add_child(overlay)
	overlay.add_child(menu)
	menu.select.connect(_action)
	menu.muted = muted
	sfx.muted = muted
	if pending_duration != 0:
		var seconds := pending_duration
		pending_duration = 0
		start(seconds)
	else:
		arena.showroom()
		_select_chassis(selected)

func _select_chassis(glyph: String) -> void:
	if mode != Mode.TITLE or not glyph in Menu.GLYPHS:
		return
	selected = glyph
	menu.selected = Menu.GLYPHS.find(glyph)
	menu.queue_redraw()
	arena.preview(glyph,load(FACTORY))

func start(seconds: int) -> void:
	if mode != Mode.TITLE or seconds not in [60,180]:
		return
	for path in [PILOT,WEAPON,WAVES,ROUND,FACTORY]:
		if not ResourceLoader.exists(path):
			OS.alert("尚未合入战斗模块，缺少文件 " + path,"汉字机甲")
			return
	duration = seconds
	mode = Mode.RUNNING
	menu.hide()
	arena.deploy()
	factory = load(FACTORY)
	pilot = load(PILOT).instantiate()
	weapon = load(WEAPON).instantiate()
	waves = load(WAVES).instantiate()
	run = load(ROUND).instantiate()
	# World nodes pause as one. Input, menus and the result screen remain live.
	arena.add_child(pilot)
	arena.add_child(weapon)
	arena.add_child(waves)
	add_child(run)
	run.chassis = selected
	weapon.configure(selected)
	pilot.fire_interval = {"弓":0.36,"光":0.39,"火":0.56}[selected]
	chassis = factory.make(selected)
	pilot.add_child(chassis)
	pilot.connect("fire",_fire)
	weapon.discharged.connect(_discharge)
	waves.connect("spawned",_spawn)
	waves.connect("player_hit",run.hurt)
	waves.connect("enemy_down",run.add_kill)
	run.connect("evolved",_evolve)
	run.connect("ended",_end)
	run.connect("retry",_reload.bind(seconds))
	run.connect("menu_requested",_reload.bind(0))
	run.connect("hurt_feedback",func(blocked: bool): sfx.cue("start" if blocked else "hit"))
	run.connect("offer",_offer)
	run.connect("picked",_pick)
	run.begin(seconds)
	waves.start(pilot,seconds)
	sfx.cue("start")

func _discharge(piercing: bool) -> void:
	sfx.cue("cannon" if selected=="火" else ("pierce" if piercing else "bolt"))

func _fire(origin: Vector3, direction: Vector3) -> void:
	if mode == Mode.RUNNING:
		weapon.shoot(origin,direction)

func _spawn(body: Node3D, glyph: String) -> void:
	body.add_child(factory.make(glyph))

func _evolve() -> void:
	if mode != Mode.RUNNING or evolved:
		return
	evolved = true
	if selected == "弓":
		chassis.queue_free()
		chassis = factory.make("引")
		pilot.add_child(chassis)
	pilot.set_evolved()
	weapon.upgrade()
	chassis.scale = Vector3(.63,1.25,.8)
	chassis.create_tween().tween_property(chassis,"scale",Vector3.ONE,.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	sfx.cue("evolve")

func _offer() -> void:
	if mode != Mode.RUNNING:
		return
	mode = Mode.CHOICE
	get_tree().paused = true
	sfx.cue("start")

func _pick(kind: String) -> void:
	if mode != Mode.CHOICE:
		return
	match kind:
		"speed": pilot.fire_interval *= .75
		"power": weapon.damage += 1
		"shield": pass # Managed by the round, including consumption.
		_: return
	mode = Mode.RUNNING
	get_tree().paused = false
	sfx.cue("evolve")

func _end(won: bool) -> void:
	mode = Mode.RESULT
	get_tree().paused = true
	sfx.cue("evolve" if won else "end")

func _reload(seconds: int) -> void:
	if mode == Mode.LEAVING:
		return
	mode = Mode.LEAVING
	pending_duration = seconds
	# Deferring keeps the current HUD valid until it finishes emitting its signal.
	_swap.call_deferred()

func _swap() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _action(action: String) -> void:
	if action in Menu.GLYPHS:
		_select_chassis(action)
		sfx.cue("start")
		return
	match action:
		"short": start(60)
		"long": start(180)
		"pause":
			if mode == Mode.RUNNING:
				mode = Mode.PAUSED
				get_tree().paused = true
				menu.set_view(true)
		"resume":
			if mode == Mode.PAUSED:
				menu.hide()
				get_tree().paused = false
				mode = Mode.RUNNING
		"retry": _reload(duration)
		"menu": _reload(0)
		"sound":
			muted = not muted
			menu.muted = muted
			sfx.muted = muted
			menu.queue_redraw()
			sfx.cue("start")
		"exit": get_tree().quit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and mode == Mode.RUNNING:
		_action("pause")

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.keycode
	if key == KEY_M:
		_action("sound")
	elif mode == Mode.TITLE:
		if key in [KEY_ENTER,KEY_KP_ENTER,KEY_1]:
			start(60)
		elif key == KEY_2:
			start(180)
		elif key in [KEY_Q,KEY_E]:
			_action(Menu.GLYPHS[posmod(menu.selected + (1 if key==KEY_E else -1),3)])
	elif key in [KEY_ESCAPE,KEY_P]:
		if mode == Mode.RESULT:
			_reload(0)
		elif mode in [Mode.PAUSED,Mode.RUNNING]:
			_action("resume" if mode == Mode.PAUSED else "pause")
	elif key == KEY_R and mode in [Mode.PAUSED,Mode.RESULT]:
		_reload(duration)
	elif key == KEY_H and mode == Mode.PAUSED:
		_reload(0)
