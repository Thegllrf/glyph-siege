extends Node
## Owns the core, the pause between two rounds and everything that is deployed there.
signal resumed()

enum Step { FIGHT, TRADE, UPGRADE, DEPLOY }
const Elements := preload("res://phases/elements.gd")
const Wing := preload("res://ally/wing.gd")
const TRADE_SECONDS := 40.0
const CARD_SECONDS := 25.0
const MAX_LIVES := 1
const MAX_WINGS := 2

var step := Step.FIGHT
var keep := preload("res://keep/core.gd").new()
var bar := preload("res://keep/bar.gd").new()
var edict := preload("res://edict/edict.gd").new()
var tile := preload("res://edict/tile.gd").new()
var prep := preload("res://prep/panel.gd").new()
var wings: Array[Node3D] = []
var _pilot: Node3D
var _run: CanvasLayer
var _forge: Node

func setup(pilot: Node3D, run: CanvasLayer, forge: Node, waves: Node3D, overlay: CanvasLayer) -> void:
	_pilot = pilot
	_run = run
	_forge = forge
	add_child(keep)
	keep.begin()
	keep.fallen.connect(run.lose_core)
	keep.grown.connect(func(level: int) -> void: run.announce("太极核心升至 %d 级" % level))
	waves.keep = keep
	waves.keep_hit.connect(keep.hurt)
	forge.gathered.connect(keep.feed)
	forge.tuned.connect(func(index: int) -> void: keep.tint(Elements.COLORS[index]))
	keep.tint(Elements.COLORS[forge.active])
	add_child(edict)
	edict.charges = 1
	edict.spent.connect(tile.show_charges)
	overlay.add_child(bar)
	bar.watch(keep)
	overlay.add_child(tile)
	tile.show_charges(edict.charges)
	overlay.add_child(prep)
	prep.chosen.connect(_choose)
	prep.skipped.connect(advance)

func show_hud(enabled: bool) -> void:
	bar.visible = enabled
	tile.visible = enabled

func release() -> bool:
	return edict.release(_pilot.global_position)

func intermission() -> void:
	step = Step.TRADE
	_forge.restock(_run.held)
	_forge.open_shop("第 %d 回合守住了。卖出五行，换取强化。" % _run.held)
	prep.present_header(_run.held, TRADE_SECONDS)

## Leaves the current step without a choice.
func advance() -> void:
	match step:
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
