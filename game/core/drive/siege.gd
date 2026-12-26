extends Node
## Owns the core, the pause between two rounds and everything that is deployed there.
signal resumed()
## The caller stops the fight and answers with level_up().
signal levelled()
signal cue(id: String)

enum Step { FIGHT, TRADE, UPGRADE, DEPLOY, LEVEL }
const Elements := preload("res://phases/elements.gd")
const Wing := preload("res://ally/wing.gd")
const TRADE_SECONDS := 40.0
const CARD_SECONDS := 25.0
const LEVEL_SECONDS := 20.0
const MAX_LIVES := 1
const MAX_WINGS := 2
const Giant := preload("res://giant/giant.gd")
const GIANT_AT := 130.0 # In round 3.
const GIANT_STRIKE := 6
const GIANT_WORTH := 10
const GIANT_STEP := 0.83

var step := Step.FIGHT
var fresh := true # The last break was between two rounds.
var keep := preload("res://keep/core.gd").new()
var bar := preload("res://keep/bar.gd").new()
var edict := preload("res://edict/edict.gd").new()
var tile := preload("res://edict/tile.gd").new()
var prep := preload("res://prep/panel.gd").new()
var track := preload("res://level/track.gd").new()
var meter := preload("res://level/bar.gd").new()
var wings: Array[Node3D] = []
var _pilot: Node3D
var _run: CanvasLayer
var _forge: Node
var _hand: Array = []
var _struck_at := -1.0
var _alarmed := false
var _waves: Node3D
var _step_at := 0.0
var _trail := Vector3.ZERO
var giant: Node3D
var pops := preload("res://core/drive/pops.gd").new()
var barrage := preload("res://core/drive/barrage.gd").new()
var _warned := false
var _chance := RandomNumberGenerator.new()

func setup(pilot: Node3D, run: CanvasLayer, forge: Node, waves: Node3D, overlay: CanvasLayer) -> void:
	_pilot = pilot
	_run = run
	_forge = forge
	_waves = waves
	Giant.Plating.parts() # Builds the shared meshes now and not in the middle of round 3.
	add_child(pops)
	add_child(barrage)
	barrage.setup(pilot)
	barrage.locked.connect(_locked)
	barrage.struck.connect(_shelled)
	add_child(keep)
	keep.begin()
	keep.struck.connect(_core_struck)
	keep.fallen.connect(run.lose_core)
	keep.fallen.connect(cue.emit.bind("core_lost"))
	keep.grown.connect(func(level: int) -> void: run.announce("太极核心升至 %d 级" % level))
	waves.keep = keep
	waves.keep_hit.connect(keep.hurt)
	forge.gathered.connect(func(amount: int) -> void: keep.feed(amount + int(track.bonus("qi"))))
	forge.track = track
	_chance.seed = randi()
	waves.enemy_down.connect(track.gain.bind(1))
	track.levelled.connect(func(_level: int) -> void: levelled.emit())
	forge.tuned.connect(func(index: int) -> void: keep.tint(Elements.COLORS[index]))
	keep.tint(Elements.COLORS[forge.active])
	add_child(edict)
	edict.charges = 1
	edict.spent.connect(tile.show_charges)
	edict.landed.connect(func(_kills: int) -> void: cue.emit("edict_strike"))
	overlay.add_child(bar)
	bar.watch(keep)
	overlay.add_child(meter)
	meter.watch(track)
	overlay.add_child(tile)
	tile.show_charges(edict.charges)
	overlay.add_child(prep)
	prep.chosen.connect(_choose)
	prep.skipped.connect(advance)

func _physics_process(_delta: float) -> void:
	if not _run or _run.finished:
		return
	if not giant and _run.elapsed >= GIANT_AT:
		_send_giant()
	elif is_instance_valid(giant) and giant.alive and _run.elapsed >= _step_at:
		if not giant.global_position.is_equal_approx(_trail):
			cue.emit("giant_step")
		_trail = giant.global_position
		_step_at = _run.elapsed + GIANT_STEP

func _locked() -> void:
	cue.emit("edict_charge")
	if not _warned:
		_warned = true
		_run.announce("停留太久，炮击已锁定！离开红圈")

func _shelled(hit: bool) -> void:
	cue.emit("mortar")
	if hit:
		_waves.player_hit.emit(1)

func _send_giant() -> void:
	giant = Giant.new()
	add_child(giant)
	# From the side away from the player, but never from behind the low camera.
	giant.global_position = Vector3(-12.0 if _pilot.global_position.x > 0 else 12.0, 0, -6.0)
	_pilot.register_foe(giant)
	giant.contact.connect(_giant_strike)
	giant.destroyed.connect(_giant_down)
	giant.deploy(keep)
	_run.announce("巨型「死」正走向太极核心！")
	cue.emit("core_low")

func _giant_strike() -> void:
	cue.emit("giant_strike")
	keep.hurt(GIANT_STRIKE)
	if giant.strikes(_pilot.global_position):
		_waves.player_hit.emit(1)

func _giant_down() -> void:
	cue.emit("giant_fall")
	_run.announce("巨型「死」已倒下！")
	track.gain(GIANT_WORTH)
	_waves.enemy_down.emit()

## Many enemies can hit within one second, which should not become noise.
func _core_struck(_amount: int, left: int) -> void:
	var low: bool = left * 3 <= keep.max_hp
	if low and not _alarmed:
		cue.emit("core_low")
		_run.announce("太极核心告急！")
	elif _run.elapsed - _struck_at > 0.4:
		_struck_at = _run.elapsed
		cue.emit("core_hit")
	_alarmed = low

func show_hud(enabled: bool) -> void:
	bar.visible = enabled
	tile.visible = enabled
	meter.visible = enabled

func release() -> bool:
	var released: bool = edict.release(_pilot.global_position)
	if released:
		cue.emit("edict_charge")
	return released

func intermission() -> void:
	fresh = true
	step = Step.TRADE
	_forge.restock(_run.held)
	_forge.open_shop("第 %d 回合守住了。卖出五行，换取强化。" % _run.held)
	prep.present_header(_run.held, TRADE_SECONDS)

func level_up() -> void:
	fresh = false
	step = Step.LEVEL
	_hand = track.deal(_chance, _run.hp < _run.MAX_HP, keep.hp < keep.max_hp)
	prep.present(prep.LEVEL, track.level - track.pending + 1, _hand, LEVEL_SECONDS)

func _learn(index: int) -> void:
	var card: Dictionary = _hand[index]
	var before := {}
	for stat: String in ["heal", "core_heal", "edict"]:
		before[stat] = track.bonus(stat)
	track.take(card.id)
	_run.hp = mini(_run.MAX_HP, _run.hp + int(track.bonus("heal") - before.heal))
	keep.repair(int(track.bonus("core_heal") - before.core_heal))
	var orders := int(track.bonus("edict") - before.edict)
	if orders:
		edict.charges += orders
		tile.show_charges(edict.charges)
	_forge.apply()
	if track.pending > 0:
		level_up()
		return
	step = Step.FIGHT
	prep.close()
	resumed.emit()

## Leaves the current step without a choice.
func advance() -> void:
	match step:
		Step.LEVEL:
			_learn(0) # A level is never lost, also when the time runs out.
		Step.TRADE:
			_forge.close_shop()
			_forge.belt.hide()
			step = Step.UPGRADE
			prep.present(1, _run.held, _upgrades(), CARD_SECONDS)
		Step.UPGRADE:
			step = Step.DEPLOY
			prep.present(2, _run.held, _deployments(), CARD_SECONDS)
		Step.DEPLOY:
			step = Step.FIGHT
			prep.close()
			resumed.emit()

func _choose(index: int) -> void:
	if step == Step.LEVEL:
		_learn(index)
		return
	if step == Step.UPGRADE:
		_run.upgrade(_run.UPGRADES[index])
		_forge.apply()
	elif step == Step.DEPLOY:
		match index:
			0: _run.lives += 1
			1: _launch()
			2:
				edict.charges += 1
				tile.show_charges(edict.charges)
	advance()

func _launch() -> void:
	var wing := Wing.new()
	add_child(wing)
	wing.setup(_pilot, keep)
	wing.shot.connect(func(_from: Vector3, _to: Vector3) -> void: cue.emit("wing_shot"))
	wing.guard = not wings.is_empty()
	wings.append(wing)

func _upgrades() -> Array:
	var status := func(count: int) -> String: return "已强化 %d 次" % count if count else "未强化"
	return [
		{"glyph": "速", "title": "高速装填", "detail": "射击间隔缩短 25%", "status": status.call(_run.boosts.speed), "enabled": true},
		{"glyph": "攻", "title": "破甲弹头", "detail": "每次命中伤害 +1", "status": status.call(_run.boosts.power), "enabled": true},
		{"glyph": "防", "title": "应急护盾", "detail": "抵消下一次伤害", "status": "已有双盾" if _run.reserve_shield else ("已有护盾" if _run.shield else "未持有"), "enabled": not _run.reserve_shield},
	]

func _deployments() -> Array:
	return [
		{"glyph": "命", "title": "备用机甲", "detail": "机体损毁后原地复活一次", "status": "已持有" if _run.lives else "未持有", "enabled": _run.lives < MAX_LIVES},
		{"glyph": "援", "title": "僚机「卒」", "detail": "第一台跟随机甲，第二台驻守核心", "status": "%d / %d" % [wings.size(), MAX_WINGS], "enabled": wings.size() < MAX_WINGS},
		{"glyph": "令", "title": "天令「滅」", "detail": "按 G 重创周围的敌人", "status": "储备 %d" % edict.charges, "enabled": true},
	]
