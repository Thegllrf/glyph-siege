extends Node
signal gathered(amount: int)
signal tuned(index: int)
## Owns a single run's inventory. All clocks below use the gameplay clock.
const Say := preload("res://tongue/say.gd")
const ELEMENTS := ["金","木","水","火","土"]
const HOTKEYS := [KEY_Z,KEY_X,KEY_C,KEY_V,KEY_B]
const PRICES := [18,16,20,14,22]
const SKILLS := ["锐刃  伤害 +1 · 6 秒","回春  恢复 1 点耐久 · 冷却 30 秒","轻身  移速 +30% · 8 秒","急射  射击间隔减半 · 5 秒","壁垒  抵消下次伤害"]
const NAMES := ["锐刃","回春","轻身","急射","壁垒"]
const COST := 3
const TIMERS := [6.,30.,8.,5.,0.]
const POWER_PRICE := 120

var stock := [0,0,0,0,0]
var wallet := 0
var active := 0
var sales := [0,0,0,0,0]
var forged := 0
var springs := 0
var repairs := 0 # In this round. Without a limit, standing still and repairing wins.
var track: RefCounted # The levels and items of the siege, null in the other modes.
var bag: RefCounted
## The siege sells far more tokens in one break.
var discount := 2.0 # For each one sold.
var least := 6
var drop_every := 5 # Kills for one token.
var _until := [0.,0.,0.,0.,0.]
var _defeats := 0
var _stage := 0
var _last_tick := -1
var _base_period := .0
var _speed := .0
var _pilot: Node3D
var _weapon: Node3D
var _run: CanvasLayer
var _drops := preload("res://stock/drops.gd").new()
var _aura := preload("res://phases/aura.gd").new()
var belt: Control = preload("res://phases/belt.gd").new()
var panel := preload("res://workshop/panel.gd").new()

func setup(pilot:Node3D, weapon:Node3D, run:CanvasLayer, overlay:CanvasLayer) -> void:
	_pilot = pilot
	_weapon = weapon
	_run = run
	_base_period = pilot.fire_interval
	_speed = pilot.move_speed
	add_child(_drops)
	_drops.setup(pilot)
	_drops.collected.connect(_collect)
	pilot.add_child(_aura)
	pilot.get_node("Seal").hide()
	overlay.add_child(belt)
	overlay.add_child(panel)
	panel.hide()
	panel.sell.connect(sell)
	panel.buy.connect(buy)
	tune(0)
	_refresh()

func on_kill(foe: Node3D) -> void:
	if _run.finished:
		return
	_defeats += 1
	if _defeats % drop_every == 0:
		var index := (_defeats / drop_every - 1) % 5
		if foe.get("element"):
			index = ELEMENTS.find(foe.element)
		_drops.drop(foe.global_position, index, 1)

func _collect(index:int, amount:int) -> void:
	if _run.finished or get_tree().paused or index < 0 or index >= 5 or amount <= 0:
		return
	var gained := amount * (2 if active == index else 1)
	stock[index] += gained
	_refresh()
	gathered.emit(gained)

func credit(amount:int) -> void:
	if amount > 0 and not _run.finished:
		wallet += amount
		_refresh()

func tune(index:int) -> void:
	if index < 0 or index >= 5 or get_tree().paused or _run.finished:
		return
	active = index
	_weapon.element = ELEMENTS[active]
	_aura.tune(active)
	_refresh()
	tuned.emit(active)

func _live(i:int) -> bool:
	return _until[i] > _run.elapsed

func cast() -> bool:
	if _run.finished or get_tree().paused:
		return false
	if stock[active] < COST:
		_run.announce(Say.put("%s不足  ·  同属性拾取可得双份", ELEMENTS[active]))
		return false
	if active == 1 and _live(1):
		_run.announce(Say.put("回春还需 %d 秒", ceili(_until[1] - _run.elapsed)))
		return false
	if _live(active) or (active == 4 and _run.shields > 0):
		_run.announce(Say.of("效果仍在持续"))
		return false
	if active == 1 and _run.hp >= _run.max_hp:
		_run.announce(Say.of("耐久已满"))
		return false
	stock[active] -= COST
	_until[active] = _run.elapsed + TIMERS[active]
	if active == 1:
		_run.hp += 1
	if active == 4:
		_run.shields += 1
	apply()
	_aura.tune(active)
	_run.announce(Say.of(SKILLS[active]))
	_refresh()
	return true

func apply() -> void:
	var now := worth()
	for stat: String in ["damage","crit","pierce","blast","counter"]:
		_weapon.set(stat, now[stat])
	_pilot.fire_interval = now.interval
	_pilot.move_speed = now.speed
	_drops.magnet = now.magnet

## The values of the mech, rebuilt from the base so that expiring buffs never erase upgrades. `card` and `item`
## come on top of the levels and the items: what would they be with one more of these?
func worth(card := {}, item := {}) -> Dictionary:
	var level := func(stat:String) -> float: return _bonus(stat) + card.get(stat, 0.)
	var goods := func(stat:String) -> float: return _item(stat) + item.get(stat, 0.)
	return {
		"damage": (1. + forged + int(_live(0)) + level.call("damage")) * maxf(.2, 1. + goods.call("damage")),
		"crit": goods.call("crit"),
		"pierce": maxi(0, int(goods.call("pierce"))),
		"blast": maxf(-.5, goods.call("blast")),
		"counter": maxf(0., goods.call("counter")),
		"interval": _base_period * pow(.90,springs) * (.5 if _live(3) else 1.) * (1. - level.call("interval")) / maxf(.3, 1. + goods.call("rate")),
		"speed": _speed * (1.3 if _live(2) else 1.) * maxf(.4, 1. + level.call("speed") + goods.call("speed")),
		"magnet": maxf(1., _drops.MAGNET_RADIUS + level.call("magnet") + goods.call("magnet")),
	}

func _bonus(stat:String) -> float:
	return track.bonus(stat) if track else 0.

func _item(stat:String) -> float:
	return bag.stat(stat) if bag else 0.

## Another mech has another rate of fire.
func rebase(period:float) -> void:
	_base_period = period
	apply()

func _physics_process(_delta:float) -> void:
	if not _run or _run.finished or get_tree().paused:
		return
	var tick := int(_run.elapsed*10.)
	if tick == _last_tick:
		return
	_last_tick = tick
	for index in [0,2,3]:
		if _until[index] > 0.0 and not _live(index):
			_until[index] = 0.0
			apply()
			_refresh()
	if tick % 10 == 0:
		_hint()

func restock(stage:int) -> void:
	_stage = stage
	sales.fill(0)
	repairs = 0

func prices() -> Array:
	var result := []
	for i in 5:
		result.append(maxi(least, PRICES[(i+_stage*2)%5]-int(discount*sales[i])))
	return result

## In Chinese: the panel compares the status, and translates what it shows.
func offers() -> Array:
	var repair: bool = _run.hp < _run.max_hp
	return [
		{"title":"精锻","detail":"本局每次命中伤害 +1","price":POWER_PRICE,"enabled":forged<1,"status":"已满级" if forged else "0 / 1"},
		{"title":"机簧","detail":"本局射击间隔缩短 10%","price":60+springs*25,"enabled":springs<3,"status":"已满级" if springs==3 else "%d / 3" % springs},
		{"title":"补甲","detail":"恢复 1 点耐久，每局一次","price":30,"enabled":repair and repairs<1,"status":"本局已修" if repairs else ("%d / 5" % _run.hp if repair else "耐久已满")}
	]

func open_shop(message: String = "每售一枚，同类收购价下调 2 文，本局不会回升。") -> void:
	belt.hide()
	_run.balance = wallet
	panel.present(stock.duplicate(),prices(),wallet,offers(),message)

func sell(index:int) -> void:
	if not panel.visible or _run.finished or index<0 or index>=5:
		return
	if stock[index] <= 0:
		open_shop(Say.put("没有可出售的「%s」", ELEMENTS[index]))
		return
	var value := trade(index)
	open_shop(Say.put("售出一枚「%s」  +%d 文", [ELEMENTS[index],value]))

## Sells one token, or all of this element. Returns what they brought.
func trade(index:int, all := false) -> int:
	var earned := 0
	while stock[index] > 0:
		earned += prices()[index]
		stock[index] -= 1
		sales[index] += 1
		if not all:
			break
	wallet += earned
	_refresh()
	return earned

func pay(amount:int) -> void:
	wallet -= amount
	_refresh()

func buy(index:int) -> void:
	if not panel.visible or _run.finished or index<0 or index>=3:
		return
	var offer: Dictionary = offers()[index]
	if not offer.enabled:
		open_shop(offer.status)
		return
	if wallet < offer.price:
		open_shop(Say.put("还差 %d 文，可出售左侧五行补足", offer.price-wallet))
		return
	wallet -= offer.price
	match index:
		0: forged += 1
		1: springs += 1
		2:
			_run.hp += 1
			repairs += 1
	apply()
	open_shop(Say.put("「%s」已生效  −%d 文", [offer.title,offer.price]))

func close_shop() -> void:
	panel.hide()
	belt.show()
	_refresh()

func _refresh() -> void:
	_run.balance = wallet
	belt.refresh(active,stock.duplicate(),wallet)
	_hint()

func _hint() -> void:
	var label: String
	if _live(active):
		label = Say.put("%s冷却  ·  剩余 %d 秒" if active==1 else "%s中  ·  剩余 %d 秒", [NAMES[active],ceili(_until[active] - _run.elapsed)])
	elif active==4 and _run.shields>0:
		label = Say.of("壁垒生效中")
	else:
		label = Say.put("空格   %s    消耗 %d %s", [SKILLS[active],COST,ELEMENTS[active]])
	if _run.skill_hint != label:
		_run.skill_hint = label
		_run.get_node("HUD").queue_redraw()
