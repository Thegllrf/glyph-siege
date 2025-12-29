extends Node3D
## 试玩: short games with rules of their own, about three minutes long, with the board, the mechs and the enemies of
## the siege. core/main.gd opens this scene from the title and gets the screen back with `leave()`.
## The rules are one script in a folder of their own, see rules.gd. README.md tells how it all hangs together.
## Nothing here may be called siege, forge or menu: audio/ears.gd listens to what has these names.

enum Mode { RUNNING, CARDS, PAUSED, RESULT, LEAVING }
const Board := preload("res://wave/board.gd")
const Rules := preload("res://trial/rules.gd")
const State := preload("res://trial/state.gd")
const Tally := preload("res://trial/tally.gd")
const Page := preload("res://trial/page.gd")
const Arena := preload("res://core/arena.gd")
const Stage := preload("res://fx/stage.gd")
const Effects := preload("res://core/sfx.gd")
const Names := preload("res://core/names.gd")
const Say := preload("res://tongue/say.gd")
const Options := preload("res://setup/options.gd")
const Touch := preload("res://touch/touch.gd")
const Relief := preload("res://core/drive/relief.gd")
const Web := preload("res://web/bridge.gd")
const Factory := preload("res://glyph/factory.gd")
const Giant := preload("res://giant/giant.gd")
const Boss := preload("res://boss/general.gd")
const MAIN := "res://core/main.gd"
const TITLE := "res://core/main.tscn"
const INTERVALS := {"車": 0.285, "馬": 0.21, "炮": 0.39, "象": 0.39}
const TOUGH := {"象": 4}
const SPAN := 7.0 # Metres that 車, 馬 and 炮 reach: whoever falls has been seen before.
const EDGE := 20.0 # The board is twice as large as in the siege: room for blows that hit many.
const PERCH := 1.16
const BLOOD := Color("ff5338")
const JADE := Color("66f2cd")
const FALL := 2.6 # Seconds in which a great enemy falls before the stage ends.
## What can be played: its rules, its name and one line for the title.
const KINDS := {
	"write": {"rules": "res://trial/write/write.gd", "name": "边走边写", "line": "扛着偏旁去碰，写成的字替你打"},
	"train": {"rules": "res://trial/train/train.gd", "name": "一字长蛇", "line": "收字接成长队，三个相同并成大字"},
}

static var kind := "write"
static var mech := "車"

var mode := Mode.RUNNING
var arena := Arena.new()
var sfx := Effects.new()
var overlay := CanvasLayer.new()
var page: Page
var run := State.new()
var pilot: Node3D
var weapon: Node3D
var waves: Node3D
var keep: Node3D # None in rules without a core.
var chassis: Node3D
var factory: Script = Factory
var shatter: Node3D
var shake: Node
var rules: Rules
var strikes := preload("res://trial/strikes.gd").new() # Blows that hit many.
var radar := preload("res://core/drive/radar.gd").new()
var bar := preload("res://core/drive/boss_bar.gd").new()
var lord: Node3D # 死 or 將 while it stands.
var evolved := false
var cards: Array = []
var notice := ""
var notice_time := 0.0
var _plans: Array = []
var _fallen_for := -1.0
var _before := Mode.RUNNING # The pause.
var _alarmed := false


func _init() -> void:
	Board.edge = EDGE


func _ready() -> void:
	get_window().title = Say.of(Names.TITLE) + " " + Say.of(Names.SUBTITLE)
	process_mode = PROCESS_MODE_ALWAYS
	Options.load_once()
	if Touch.on:
		Touch.widen(get_window())
		Relief.apply(get_viewport())
	Web.listen(self)
	arena.process_mode = PROCESS_MODE_PAUSABLE
	add_child(arena)
	sfx.muted = load(MAIN).muted
	add_child(sfx)
	Options.route(sfx)
	overlay.layer = 20
	add_child(overlay)
	arena.deploy()
	if DisplayServer.get_name() != "headless":
		var horizon := preload("res://core/drive/horizon.gd").new()
		arena.add_child(horizon)
		horizon.open(arena.environment)
		if not get_tree().get_script(): # A script that plays or measures wants the full picture.
			add_child(Relief.new())
	pilot = preload("res://pilot/pilot.tscn").instantiate()
	weapon = preload("res://shot/weapon.tscn").instantiate()
	waves = preload("res://wave/director.tscn").instantiate()
	rules = load(KINDS[kind].rules).new()
	rules.app = self
	_plans = rules.stages()
	pilot.position = Vector3(-3.6, 0, 3.6) if rules.has_core() else Vector3.ZERO
	for part: Node in [pilot, weapon, waves, run]:
		arena.add_child(part)
	run.chassis = mech
	run.max_hp += TOUGH.get(mech, 0)
	run.hp = run.max_hp
	weapon.configure(mech)
	weapon.crowd = true
	weapon.span = SPAN
	pilot.perch = PERCH
	pilot.fire_interval = INTERVALS[mech]
	pilot.reach = weapon.reach
	pilot.guide = weapon.guide
	chassis = factory.make(mech)
	pilot.add_child(chassis)
	pilot.configure_view(mech, chassis, true)
	chassis.brace(weapon.braces())
	pilot.fire.connect(_fire)
	weapon.discharged.connect(func(piercing: bool) -> void:
		sfx.cue({"炮": "cannon", "車": "slash", "象": "stamp"}.get(mech, "pierce" if piercing else "thrust")))
	weapon.exploded.connect(func(radius: float) -> void: shake.kick(radius * 0.08))
	shatter = preload("res://fx/shatter.gd").new()
	arena.add_child(shatter)
	shake = preload("res://fx/shake.gd").new()
	pilot.get_node("Camera").add_child(shake)
	shake.enabled = Options.values.shake == 1
	run.hurt_feedback.connect(func(blocked: bool) -> void:
		sfx.cue("start" if blocked else "hit")
		shake.kick(0.2 if blocked else 0.7))
	run.ended.connect(_end)
	waves.rounds = _plans
	waves.visits = []
	waves.grouped = true
	waves.spawned.connect(_spawn)
	waves.player_hit.connect(func(amount: int) -> void:
		if mode == Mode.RUNNING and not run.finished and run.invulnerable <= 0.0 and not rules.hit(amount):
			run.hurt(amount))
	waves.enemy_down.connect(func() -> void: run.kills += 1)
	if rules.has_core():
		keep = preload("res://keep/core.gd").new()
		arena.add_child(keep)
		keep.begin()
		keep.struck.connect(_core_struck)
		keep.fallen.connect(func() -> void:
			sfx.cue("core_lost")
			run.finish(false))
		waves.keep = keep
		waves.keep_hit.connect(keep.hurt)
	radar.hint = not Touch.on
	overlay.add_child(radar)
	radar.pilot = pilot
	radar.keep = keep
	overlay.add_child(bar)
	page = Page.new()
	page.app = self
	overlay.add_child(page)
	strikes.app = self
	arena.add_child(strikes)
	arena.add_child(rules)
	rules.setup()
	waves.start(pilot, 9999)
	_begin(1)


## A stage begins. The board is empty.
func _begin(number: int) -> void:
	run.number = number
	run.left = _plans[number - 1].seconds
	run.bound = false
	_fallen_for = -1.0
	mode = Mode.RUNNING
	get_tree().paused = false
	waves.begin_round(number, run.left)
	arena.mood(clampi(number * 2 - 1, 1, 10), 0.0 if number == 1 else 4.0)
	rules.begin(number)
	sfx.cue("round_start")
	_play("fight", "battle")


func _physics_process(delta: float) -> void:
	if mode != Mode.RUNNING or run.finished:
		return
	run.pass_time(delta)
	notice_time = maxf(0.0, notice_time - delta)
	rules.step(delta)
	if run.finished or mode != Mode.RUNNING:
		return
	if _fallen_for >= 0.0:
		_fallen_for += delta
		if _fallen_for >= FALL:
			run.bound = false
	if run.left <= 0.0 and run.bound:
		waves.dry_up()
	elif run.left <= 0.0:
		_over()


## The stage is won.
func _over() -> void:
	waves.halt()
	rules.finish(run.number)
	if run.number == _plans.size():
		run.finish(true)
		return
	sfx.cue("round_won")
	cards = rules.offer(run.number)
	if cards.is_empty():
		_begin(run.number + 1)
		return
	mode = Mode.CARDS
	get_tree().paused = true
	_play("fight", "calm")
	page.open()


func choose(index: int) -> void:
	if mode != Mode.CARDS or index >= cards.size():
		return
	var card: Dictionary = cards[index]
	card.take.call()
	cards = []
	sfx.cue("buy")
	_begin(run.number + 1)


## A great enemy: "死" or "將". It walks to `goal`, and the stage lasts until it is down.
func send(glyph: String, health: int, goal: Node3D) -> void:
	lord = (Giant if glyph == "死" else Boss).new()
	lord.max_hp = health
	arena.add_child(lord)
	run.bound = true
	if glyph == "將":
		lord.pilot = pilot
		lord.swept.connect(func() -> void:
			if lord.strikes(pilot.global_position):
				waves.player_hit.emit(1))
		lord.cue.connect(sfx.cue)
	lord.global_position = Vector3(-11.0 if pilot.global_position.x > 0 else 11.0, 0, -1.0)
	pilot.register_foe(lord)
	lord.contact.connect(func() -> void:
		sfx.cue("giant_strike")
		if keep:
			keep.hurt(6)
		if lord.strikes(pilot.global_position):
			waves.player_hit.emit(1))
	lord.destroyed.connect(func() -> void:
		_fallen_for = 0.0
		run.kills += 1
		sfx.cue("giant_fall")
		waves.dry_up())
	lord.toppled.connect(func(at: Vector3) -> void:
		sfx.cue("shatter")
		shatter.burst(at, glyph, 3.0)
		shake.kick(1.0))
	lord.deploy(goal)
	bar.follow(lord, glyph)
	sfx.cue("core_low")
	_play("boss", "walk" if glyph == "死" else "hymn")


## The mech gets its second weapon.
func evolve() -> void:
	if evolved:
		return
	evolved = true
	chassis.empower()
	pilot.set_evolved()
	weapon.upgrade()
	chassis.brace(weapon.braces())
	sfx.cue("evolve")


## One line in the upper middle for a moment. The page translates it, unless a value was put in with Say.put.
func tell(words: String, seconds := 2.4) -> void:
	notice = words
	notice_time = seconds


func _fire(origin: Vector3, direction: Vector3) -> void:
	if mode == Mode.RUNNING:
		chassis.recoil(direction)
		Stage.of(arena).gunner = chassis
		var side := (1 if chassis.swinging == 1 else -1) if mech == "車" else 0
		weapon.shoot(origin, direction, chassis.muzzle(chassis.swinging), side)
		chassis.brace(weapon.braces())


func _spawn(body: Node3D, glyph: String) -> void:
	var nameplate: String = {"口": "尸", "甲": "死"}.get(glyph, glyph)
	var model: Node3D = factory.make(nameplate)
	body.add_child(model)
	pilot.register_foe(model)
	body.destroyed.connect(func() -> void:
		sfx.cue("shatter")
		shatter.burst(body.global_position, nameplate, 1.0), CONNECT_ONE_SHOT)


func _core_struck(_amount: int, left: int) -> void:
	arena.pulse(BLOOD)
	var low: bool = left * 3 <= keep.max_hp
	sfx.cue("core_low" if low and not _alarmed else "core_hit")
	if low and not _alarmed:
		tell("太极核心告急！")
	_alarmed = low


func _end(won: bool) -> void:
	Tally.add(kind, won)
	Web.ended(kind, mech, 0, won, run.number, run.kills, run.clock)
	mode = Mode.RESULT
	if lord:
		bar.hide()
	get_tree().paused = true
	sfx.cue("evolve" if won else "end")
	_play("win" if won else "defeat", "calm" if won else "")
	page.open()
	if Web.result:
		Web.stand("report")


## The music looks at the main scene for what to play, and this scene has nothing of what it looks for.
func _play(part: String, state: String) -> void:
	sfx.score.part = part
	sfx.score.state = state


## The words that web/bridge.gd knows from the main scene, and those of the pages here.
func _action(what: String) -> void:
	match what:
		"pause":
			if mode in [Mode.RUNNING, Mode.CARDS]:
				_before = mode
				mode = Mode.PAUSED
				get_tree().paused = true
				page.open()
				Web.stand("pause")
		"resume":
			if mode == Mode.PAUSED:
				Web.stand("")
				mode = _before
				get_tree().paused = mode == Mode.CARDS
		"again":
			_go("")
		"leave":
			_go(TITLE)
		"hall":
			Web.hall()
		"sound":
			sfx.muted = not sfx.muted
			load(MAIN).muted = sfx.muted


func _go(scene: String) -> void:
	if mode == Mode.LEAVING:
		return
	mode = Mode.LEAVING
	Web.leave()
	# Deferred, because this comes from a page that will be freed.
	(func() -> void:
		get_tree().paused = false
		if scene:
			get_tree().change_scene_to_file(scene)
		else:
			get_tree().reload_current_scene()).call_deferred()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and mode == Mode.RUNNING:
		_action("pause")


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.keycode
	var card := maxi([KEY_1, KEY_2, KEY_3].find(key), [KEY_KP_1, KEY_KP_2, KEY_KP_3].find(key))
	if key == KEY_M:
		_action("sound")
	elif key == KEY_F and mode == Mode.RUNNING:
		pilot.switch_view()
	elif key in [KEY_ESCAPE, KEY_P]:
		if mode == Mode.RESULT:
			page.leave()
		else:
			_action("resume" if mode == Mode.PAUSED else "pause")
	elif card >= 0 and mode == Mode.CARDS:
		choose(card)
	elif mode == Mode.PAUSED and key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_action("resume")
	elif mode == Mode.PAUSED and key == KEY_H:
		_action("leave")
	elif key == KEY_R and mode in [Mode.PAUSED, Mode.RESULT] or mode == Mode.RESULT and key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		page.again()
	else:
		return
	get_viewport().set_input_as_handled()
