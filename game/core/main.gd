extends Node3D

enum Mode { TITLE, RUNNING, PAUSED, WORKSHOP, PREP, RESULT, LEAVING }
const Arena := preload("res://core/arena.gd")
const Stage := preload("res://fx/stage.gd")
const Menu := preload("res://core/menu.gd")
const Effects := preload("res://core/sfx.gd")
const RarePanel := preload("res://core/rare_panel.gd")
const Names := preload("res://core/names.gd")
const Say := preload("res://tongue/say.gd")
const Receipt := preload("res://loot/receipt.gd")
const Options := preload("res://setup/options.gd")
const Web := preload("res://web/bridge.gd")
const Board := preload("res://wave/board.gd")
const Packs := preload("res://packs/packs.gd")
const Last := preload("res://last/last.gd") # The siege that waits.
const PILOT := "res://pilot/pilot.tscn"
const WEAPON := "res://shot/weapon.tscn"
const WAVES := "res://wave/director.tscn"
const ROUND := "res://round/run.tscn"
const FACTORY := "res://glyph/factory.gd"
const TRIAL := "res://trial/trial" # The scene of the short games and its script.
const ZAOZI := "res://zaozi/zaozi.tscn" # The other mode, a scene of its own. It comes back to this one.

static var pending_duration := 0
static var muted := false
static var selected := "車"
## The siege starts from above: the low view hides whoever comes from behind. F is remembered.
static var overhead := true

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
var scanner := RarePanel.new()
var radar := preload("res://core/drive/radar.gd").new()
var receipt: Node3D
var peck: Node3D # 鸡 changes the camera.
var sight: Control # Aiming by hand.
var packs: Packs # Only in the browser.
const Forge := preload("res://core/drive/forge.gd")
const Purse := preload("res://five/purse.gd")
var forge: Forge
const Siege := preload("res://core/drive/siege.gd")
const SIEGE := preload("res://round/run.gd").SIEGE
var siege: Siege
## What is new in each round.
const NEWS := ["尸群列队逼近，守住太极核心","「刀」加入，看到红线就横移","五行敌人来袭，打倒它们收集令牌","「弩」远远瞄准，红线亮起就躲开",
	"巨型「死」就要来了","「砲」轰击地面，离开落点","「冲」直奔核心，绕到侧面打","五行大军压境","全军出动，守住最后的防线","敌将「將」亲自出战"]
const INTERVALS := {"車":0.39,"馬":0.36,"炮":0.56,"象":0.40}
const SIEGE_INTERVALS := {"車":0.285,"馬":0.21,"炮":0.39,"象":0.39} # Crowds of up to 120, and tokens that raise the rate.
const TOUGH := {"象":4} # More health than the others.
var _tough := 0
const Rack := preload("res://swap/rack.gd")
var rack: Rack
const Growth := preload("res://growth/growth.gd")
var growth: Growth
const Arms := preload("res://arms/arms.gd")
var arms: Arms # The second weapons.
var tiles: Control
var _refused := 0 # How often a key for another mech did nothing.
const Elements := preload("res://phases/elements.gd")
const BLOOD := Color("ff5338") # Enemies without an element.
const JADE := Color("66f2cd")
var shatter: Node3D
var shake: Node
var ended_at := 0
var overlay := CanvasLayer.new()
var arrival: Node3D # Of 死 and 將.
var tally: Node # What this game brings in ink, see strokes/.
var deeds: Node # What happened to 雨, 奶奶 and the others, for the report. Only in the siege.
var ending: Node3D

func _ready() -> void:
	Board.edge = Board.SIEGE # A short game had a larger one.
	_retell()
	process_mode = Node.PROCESS_MODE_ALWAYS
	arena.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(arena)
	add_child(sfx)
	overlay.layer = 20
	add_child(overlay)
	overlay.add_child(radar)
	overlay.add_child(scanner)
	overlay.add_child(menu)
	menu.select.connect(_action)
	if Packs.open():
		packs = Packs.new()
		add_child(packs)
	Options.route(sfx)
	menu.setup.changed.connect(_tuned)
	menu.strokes.page.cue.connect(sfx.cue)
	menu.muted = muted
	sfx.muted = muted
	if pending_duration != 0:
		var seconds := pending_duration
		pending_duration = 0
		start(seconds)
	else:
		arena.showroom()
		_select_chassis(selected)
	if Web.on:
		add_child(Web.new())

## Everything here that is said once, in the language of now.
func _retell() -> void:
	get_window().title = Say.of(Names.TITLE) + " " + Say.of(Names.SUBTITLE)
	if mode == Mode.PAUSED:
		menu.note = _leave_note()

func _select_chassis(glyph: String) -> void:
	if mode != Mode.TITLE or not glyph in Menu.GLYPHS:
		return
	if not Packs.has(glyph):
		Packs.want(glyph)
		Packs.wish = glyph
		return
	Packs.wish = ""
	if packs:
		packs.release()
	selected = glyph
	menu.selected = Menu.GLYPHS.find(glyph)
	menu.queue_redraw()
	arena.preview(glyph,load(FACTORY))

## `last` is a siege that goes on, see last/state.gd.
func start(seconds: int, last := {}) -> void:
	if mode != Mode.TITLE or seconds not in [30,60,SIEGE]:
		return
	for path in [PILOT,WEAPON,WAVES,ROUND,FACTORY]:
		if not ResourceLoader.exists(path):
			OS.alert("尚未合入战斗模块，缺少文件 " + path,Names.FULL)
			return
	if packs and not last and packs.hold(Packs.for_start(seconds,selected),start.bind(seconds)):
		return
	duration = seconds
	if seconds == SIEGE and not last:
		Last.drop() # The title has asked.
	mode = Mode.RUNNING
	menu.hide()
	arena.deploy()
	if DisplayServer.get_name() != "headless":
		var horizon := preload("res://core/drive/horizon.gd").new()
		arena.add_child(horizon)
		horizon.open(arena.environment)
		if not get_tree().get_script(): # A script that plays or measures wants the full picture.
			add_child(preload("res://core/drive/relief.gd").new())
	factory = load(FACTORY)
	pilot = load(PILOT).instantiate()
	weapon = load(WEAPON).instantiate()
	waves = load(WAVES).instantiate()
	run = load(ROUND).instantiate()
	if seconds == SIEGE:
		pilot.position = Vector3(-3.6,0,3.6) # The core stands in the centre.
	# World nodes pause as one. Input, menus and the result screen remain live.
	arena.add_child(pilot)
	arena.add_child(weapon)
	arena.add_child(waves)
	add_child(run)
	run.chassis = selected
	weapon.configure(selected)
	weapon.crowd = seconds == SIEGE
	pilot.fire_interval = _interval(selected)
	pilot.reach = weapon.reach
	pilot.guide = weapon.guide
	chassis = factory.make(selected)
	pilot.add_child(chassis)
	pilot.configure_view(selected, chassis, seconds == 30 or (seconds == SIEGE and overhead))
	radar.pilot = pilot
	pilot.connect("fire",_fire)
	weapon.discharged.connect(_discharge)
	weapon.exploded.connect(func(radius: float) -> void: shake.kick(radius * 0.08))
	shatter = preload("res://fx/shatter.gd").new()
	arena.add_child(shatter)
	shake = preload("res://fx/shake.gd").new()
	pilot.get_node("Camera").add_child(shake)
	shake.enabled = Options.values.shake == 1
	waves.connect("spawned",_spawn)
	waves.connect("player_hit",run.hurt)
	waves.connect("enemy_down",run.add_kill)
	waves.rare_arrived.connect(_rare_arrived)
	waves.rare_left.connect(_rare_left)
	waves.drill_ended.connect(run.finish_drill)
	run.connect("evolved",_evolve)
	run.connect("ended",_end)
	run.connect("retry",_reload.bind(seconds))
	run.connect("menu_requested",_reload.bind(0))
	run.connect("hurt_feedback",func(blocked: bool):
		sfx.cue("start" if blocked else "hit")
		if not blocked:
			shake.kick(0.5))
	run.connect("round_over",_intermission)
	run.begin(seconds)
	_toughen(selected)
	run.hp = run.max_hp
	if seconds != 30:
		forge = Purse.new() if seconds == SIEGE else Forge.new()
		arena.add_child(forge)
		forge.setup(pilot,weapon,run,overlay)
		forge.panel.closed.connect(_close_shop)
	if seconds == SIEGE:
		siege = Siege.new()
		arena.add_child(siege)
		siege.setup(pilot,weapon,run,forge,waves,overlay)
		siege.bazaar.closed.connect(_close_shop)
		siege.cue.connect(sfx.cue)
		siege.felled.connect(_shatter)
		siege.keep.grown.connect(func(_level: int) -> void: arena.pulse(JADE))
		siege.cue.connect(func(id: String) -> void:
			if id in ["core_hit","core_low","core_lost"]:
				arena.pulse(BLOOD))
		weapon.countered.connect(siege.pops.show_at)
		# The first model of a glyph takes several milliseconds to build.
		for glyph in ["金","木","水","火","土","炎","森"]:
			factory.make(glyph).free()
		siege.resumed.connect(_next_round)
		rack = Rack.new()
		arena.add_child(rack)
		rack.setup(pilot,factory,selected)
		rack.adopt(chassis)
		rack.changed.connect(_swapped)
		growth = Growth.new()
		rack.add_child(growth)
		if Packs.has("gear"):
			growth.setup(rack,siege.bag)
		growth.growing.connect(sfx.cue.bind("swap"))
		arms = Arms.new()
		arena.add_child(arms)
		arms.setup(pilot,weapon,siege.bag,rack,forge.touch)
		arms.cue.connect(sfx.cue)
		tiles = preload("res://swap/tiles.gd").new()
		overlay.add_child(tiles)
		tiles.offset_top = 82 # No weapon panel below them.
		tiles.offset_bottom = 82
		radar.keep = siege.keep
	ending = preload("res://finale/ending.gd").new()
	arena.add_child(ending)
	ending.setup(self)
	peck = preload("res://specials/peck.gd").new()
	arena.add_child(peck)
	peck.setup(pilot,run,waves,sfx)
	sight = preload("res://aim/mouse.gd").new(self)
	overlay.add_child(sight)
	tally = preload("res://strokes/tally.gd").new()
	arena.add_child(tally)
	tally.setup(self)
	waves.start(pilot,seconds)
	if siege:
		arrival = preload("res://finale/arrival.gd").new()
		arena.add_child(arrival)
		arrival.setup(self)
		deeds = preload("res://finale/deeds.gd").new()
		arena.add_child(deeds)
		deeds.setup(self)
		if last:
			mode = Mode.PREP
			_flight_ui(false)
			run.hide()
			Last.State.unpack(self,last)
		arena.add_child(preload("res://last/keeper.gd").new(self))
		if last:
			arena.mood(run.held,0.0)
			sfx.cue("start")
			sfx.music(0)
			return
		if siege.welcome(): # First the choice of an item, then _next_round.
			mode = Mode.PREP
			_flight_ui(false)
			get_tree().paused = true
			run.hide()
		else:
			siege.begin()
			Options.begin_round(selected,1)
		arena.mood(1,0.0)
		run.announce(Say.of("第 1 回合  ·  ") + Say.of(NEWS[0])) # Silent while the choice is open.
	sfx.cue("round_start" if siege else "start")
	sfx.music(2 if seconds == 60 else 1)

func _rare_arrived(unit: Node3D, glyph: String, number: int) -> void:
	scanner.track(unit,number)
	unit.cue.connect(sfx.cue)
	unit.changed.connect(_change_form)
	match glyph:
		"奶奶":
			run.announce("奶奶出现了！击破后拾取医药费")
			sfx.cue("coin")
		"熙":
			run.announce("「熙」正在蓄力，留意外甲")
		"雨":
			run.announce("「雨」锁定地面，移出蓝圈")

func _change_form(glyph: String) -> void:
	run.announce("外甲炸裂！追击「区」" if glyph == "区" else "雨壳脱落！避开「鸡」的落点")

func _rare_left(glyph: String, killed: bool, at: Vector3) -> void:
	scanner.clear()
	if not killed:
		run.announce("稀有机体已逃离")
	elif glyph == "奶奶" and not is_instance_valid(receipt):
		lay_ticket(at)
		run.announce("靠近金色票据，拾取医药费")
	elif duration == 30:
		run.announce("已击破「区」" if glyph == "熙" else "已击破「鸡」")

func lay_ticket(at: Vector3) -> void:
	receipt = Receipt.new()
	arena.add_child(receipt)
	receipt.global_position = at
	receipt.collected.connect(_collect, CONNECT_ONE_SHOT)
	receipt.setup(pilot)

func _collect() -> void:
	if mode == Mode.RUNNING:
		var before: int = run.coins
		run.collect_fee()
		if forge and run.coins>before:
			forge.credit(run.coins-before)
			run.announce(Say.put("医药费 +%d 文，已入账", run.coins))
		sfx.cue("coin")

func _discharge(piercing: bool) -> void:
	sfx.cue({"炮": "cannon", "車": "slash", "象": "stamp"}.get(run.chassis, "pierce" if piercing else "thrust"))

func _fire(origin: Vector3, direction: Vector3) -> void:
	if mode == Mode.RUNNING:
		chassis.recoil(direction)
		Stage.of(arena).gunner = chassis
		var side := (1 if chassis.swinging == 1 else -1) if run.chassis == "車" else 0
		weapon.shoot(origin,direction,chassis.muzzle(chassis.swinging),side)
		chassis.brace(weapon.braces())

func _spawn(body: Node3D, glyph: String) -> void:
	# Wave IDs remain compatible with debug tools using the original roster.
	var nameplate: String = {"口":"尸", "甲":"死"}.get(glyph, glyph)
	var model: Node3D = factory.make(nameplate)
	body.add_child(model)
	pilot.register_foe(model)
	body.destroyed.connect(func() -> void: _shatter(body.global_position, nameplate, 1.6 if nameplate in ["死", "炎", "森"] else 1.0), CONNECT_ONE_SHOT)
	if forge:
		body.destroyed.connect(forge.on_kill.bind(body),CONNECT_ONE_SHOT)

## A destroyed enemy breaks into the strokes of its character.
func _shatter(at: Vector3, glyph: String, strength: float) -> void:
	sfx.cue("shatter")
	shatter.burst(at, glyph, strength)
	if strength > 2.0:
		shake.kick(1.0)

func _evolve() -> void:
	if mode != Mode.RUNNING or evolved:
		return
	_empower()
	sfx.cue("evolve")

func _empower() -> void:
	evolved = true
	if rack:
		rack.empower()
	else:
		chassis.empower()
	pilot.set_evolved()
	weapon.upgrade()
	chassis.brace(weapon.braces())

func _interval(glyph: String) -> float:
	return (SIEGE_INTERVALS if duration == SIEGE else INTERVALS)[glyph]

## Changing into 象 makes room for more health, it does not heal.
func _toughen(glyph: String) -> void:
	var more: int = TOUGH.get(glyph,0)
	run.base_hp += more-_tough
	run.max_hp += more-_tough
	run.hp = mini(run.hp,run.max_hp)
	_tough = more

## The other mechs need an item from the shop.
func _change(glyph: String) -> void:
	if siege.bag.count("type") and not Packs.has(glyph):
		run.announce("「%s」%s" % [glyph,Packs.words(glyph)] if Say.code == "zh" else "%s · %s" % [Say.word(glyph),Say.of(Packs.words(glyph))])
	elif siege.bag.count("type"):
		rack.swap(glyph)
	elif glyph != rack.glyph and _refused < 2:
		_refused += 1
		run.announce("要先有「活字印」才能换机甲")

func _swapped(glyph: String) -> void:
	chassis = rack.chassis
	run.chassis = glyph
	_toughen(glyph)
	run.get_node("HUD").queue_redraw()
	weapon.configure(glyph)
	forge.rebase(_interval(glyph))
	pilot.configure_view(glyph,chassis,pilot.wide)
	if evolved:
		weapon.upgrade()
		pilot.set_evolved()
	chassis.brace(weapon.braces())
	sfx.cue("swap")

func _process(_delta: float) -> void:
	if tiles and mode == Mode.RUNNING:
		tiles.show_state(rack.glyph,rack.cooldown,siege.bag.count("type")>0)

func _flight_ui(enabled:bool) -> void:
	radar.visible = enabled
	if forge:
		forge.belt.visible = enabled
	if siege:
		siege.show_hud(enabled)
		tiles.visible = enabled
	scanner.queue_redraw()

func _open_shop() -> void:
	if not forge or mode != Mode.RUNNING:
		return
	mode = Mode.WORKSHOP
	_flight_ui(false)
	get_tree().paused = true
	run.hide()
	if siege:
		siege.look()
	else:
		forge.open_shop()
	sfx.cue("start")

func _close_shop() -> void:
	if mode == Mode.PREP:
		siege.leave()
		return
	if mode != Mode.WORKSHOP:
		return
	if siege:
		siege.leave()
	forge.close_shop()
	get_tree().paused = false
	run.show()
	_flight_ui(true)
	mode = Mode.RUNNING
	sfx.cue("start")

func _intermission(_number: int) -> void:
	waves.halt()
	mode = Mode.PREP
	_flight_ui(false)
	get_tree().paused = true
	run.hide()
	siege.intermission()
	sfx.cue("round_won")
	sfx.music(0)

func _next_round() -> void:
	if packs and packs.hold(Packs.for_round(run.held+1),_next_round):
		return
	get_tree().paused = false
	run.show()
	_flight_ui(true)
	mode = Mode.RUNNING
	siege.begin()
	Options.begin_round(selected,run.held+1)
	arena.mood(run.held+1,6.0)
	var news: String = NEWS[run.held] if run.held < NEWS.size() else siege.Tiers.news(run.held+1)
	if siege.bag.count("type") and not tiles.open: # Bought just now.
		news = "按 1 到 4 换机甲"
	run.announce(Say.put("第 %d 回合开始  ·  %s",[run.held+1,news]))
	sfx.cue("round_start")
	sfx.music(1 + mini(2,run.held/3))

func _end(won: bool) -> void:
	mode = Mode.RESULT
	if siege:
		Last.drop() # Before anything is counted or paid.
		Web.ended("siege",run.chassis,siege.tier,won or run.endless,run.held,run.kills,run.elapsed-run.skipped)
	ended_at = Time.get_ticks_msec()
	scanner.clear()
	waves.clear_rare()
	if is_instance_valid(receipt):
		receipt.queue_free()
	_flight_ui(false)
	if siege:
		overlay.add_child(preload("res://setup/result.gd").new(Options.finish(won)))
	get_tree().paused = true
	ending.begin(won)
	sfx.music(-1)
	if not run.core_lost:
		sfx.cue("evolve" if won else "end")

## The siege that waits goes on in its shop.
func _go_on() -> void:
	var last := Last.look()
	if mode != Mode.TITLE or last.is_empty():
		return
	if packs and packs.hold([last.mech] + Packs.FIELDS[last.tier] + Packs.for_round(last.held+1),_go_on):
		return
	Options.tier = last.tier
	overhead = last.values.pilot.wide
	selected = last.mech
	start(SIEGE,last)

## A new siege. Asks before the one that waits has to go.
func _fresh() -> void:
	if mode != Mode.TITLE or Last.look().is_empty():
		start(SIEGE)
	elif not has_node("Ask"):
		var ask := Menu.Ask.new()
		ask.answered.connect(func(what: String) -> void:
			if what == "last":
				_go_on()
			elif what:
				start(SIEGE))
		add_child(ask)

func _leave_note() -> String:
	if not siege or not Last.open():
		return ""
	return Say.put("返回主菜单以后，可以从第 %d 回合前的铺子继续。重新开始就没有了。",Last.look().held+1) if Last.look() else Say.of("第 1 回合打完才有存档，现在返回就没有这一局了。")

## Deferred like _swap: the button that was pressed goes with this scene.
func _open_zaozi() -> void:
	if mode == Mode.TITLE:
		mode = Mode.LEAVING
		get_tree().change_scene_to_file.call_deferred(ZAOZI)

## A short game, "write" or "train". Everything that it may show has to be here: its scene has no `packs`.
func _open_trial(kind: String) -> void:
	if mode != Mode.TITLE or packs and packs.hold([selected,"gear","boss"],_open_trial.bind(kind)):
		return
	mode = Mode.LEAVING
	var trial: GDScript = load(TRIAL+".gd")
	trial.kind = kind
	trial.mech = selected
	get_tree().change_scene_to_file.call_deferred(TRIAL+".tscn")

func _reload(seconds: int) -> void:
	if mode == Mode.LEAVING:
		return
	if siege and seconds: # Begun again. On the title it waits.
		Last.drop()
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
		"long": _fresh()
		"last": _go_on()
		"drill": start(30)
		"zaozi": _open_zaozi()
		"write","train": _open_trial(action)
		"pause":
			if mode in [Mode.RUNNING,Mode.PREP] and not (packs and packs.holding()):
				if mode == Mode.PREP:
					siege.cover(true)
				mode = Mode.PAUSED
				get_tree().paused = true
				_flight_ui(false)
				menu.note = _leave_note()
				menu.set_view(true)
		"resume":
			if mode == Mode.PAUSED and siege and siege.step != Siege.Step.FIGHT:
				menu.hide()
				siege.cover(false)
				mode = Mode.PREP
			elif mode == Mode.PAUSED:
				menu.hide()
				_flight_ui(true)
				get_tree().paused = false
				mode = Mode.RUNNING
		"retry": _reload(duration)
		"menu": _reload(0)
		"hall": Web.hall()
		"sound":
			muted = not muted
			menu.muted = muted
			sfx.muted = muted
			menu.queue_redraw()
			sfx.cue("start")
		"exit":
			if Web.on:
				Web.fill(not Web.is_full())
			else:
				get_tree().quit()

## The settings page changed something that the menu cannot reach.
func _tuned(what: String) -> void:
	if is_instance_valid(shake):
		shake.enabled = Options.values.shake == 1
	if what in ["sound","all"]:
		sfx.cue("coin")

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and mode == Mode.RUNNING:
		_action("pause")

# Tab has a built-in focus action, so catch the workshop keys before GUI handling.
func _input(event: InputEvent) -> void:
	if not forge or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.keycode
	var slot := Forge.HOTKEYS.find(key)
	var card := maxi([KEY_1,KEY_2,KEY_3,KEY_4].find(key),[KEY_KP_1,KEY_KP_2,KEY_KP_3,KEY_KP_4].find(key))
	if siege and mode in [Mode.WORKSHOP,Mode.PREP]:
		# The shop reads its own keys.
		if mode == Mode.PREP or key != KEY_ESCAPE:
			return
		_close_shop()
	elif mode == Mode.WORKSHOP:
		if key in [KEY_TAB,KEY_ESCAPE]:
			_close_shop()
		elif slot >= 0:
			forge.sell(slot)
		elif card >= 0:
			forge.buy(card)
		else:
			return
	elif mode == Mode.RUNNING:
		if key == KEY_TAB:
			_open_shop()
		elif slot >= 0:
			forge.tune(slot)
		elif key == KEY_SPACE:
			if siege:
				siege.release()
			elif forge.cast():
				sfx.cue("evolve")
		elif card >= 0 and rack:
			_change(Rack.GLYPHS[card])
		elif key == KEY_G and siege:
			siege.release()
		else:
			return
	else:
		return
	get_viewport().set_input_as_handled()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.keycode
	if key == KEY_M:
		_action("sound")
	elif mode == Mode.TITLE:
		if key in [KEY_1,KEY_KP_1]:
			start(60)
		elif key in [KEY_ENTER,KEY_KP_ENTER] and Last.look():
			_go_on()
		elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_2,KEY_KP_2]:
			_fresh()
		elif key in [KEY_3,KEY_KP_3]:
			start(30)
		elif key in [KEY_4,KEY_KP_4]:
			_open_zaozi()
		elif key in [KEY_6,KEY_KP_6]:
			_open_trial("write")
		elif key in [KEY_7,KEY_KP_7]:
			_open_trial("train")
		elif key in [KEY_Q,KEY_E]:
			_action(Menu.GLYPHS[posmod(menu.selected + (1 if key==KEY_E else -1),Menu.GLYPHS.size())])
	elif key in [KEY_ESCAPE,KEY_P]:
		if mode == Mode.RESULT:
			# A pause pressed just after the end must not skip the report.
			if Time.get_ticks_msec()-ended_at > 600:
				_reload(0)
		elif mode in [Mode.PAUSED,Mode.RUNNING,Mode.PREP]:
			_action("resume" if mode == Mode.PAUSED else "pause")
	elif key == KEY_F and mode == Mode.RUNNING and not peck.holds():
		pilot.switch_view()
		if siege:
			overhead = pilot.wide
	elif key == KEY_R and mode in [Mode.PAUSED,Mode.RESULT]:
		_reload(duration)
	elif key == KEY_H and mode == Mode.PAUSED:
		_reload(0)
