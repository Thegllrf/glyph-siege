extends Node
signal gathered(amount: int)
signal tuned(index: int)
## Owns a single run's inventory. All clocks below use the gameplay clock.
const ELEMENTS := ["金","木","水","火","土"]
const HOTKEYS := [KEY_Z,KEY_X,KEY_C,KEY_V,KEY_B]
const PRICES := [18,16,20,14,22]
const SKILLS := ["锐刃  伤害 +1 · 6 秒","回春  恢复 1 点耐久 · 冷却 30 秒","轻身  移速 +30% · 8 秒","急射  射击间隔减半 · 5 秒","壁垒  抵消下次伤害"]
const COST := 3
const TIMERS := [6.,30.,8.,5.,0.]
const POWER_PRICE := 120
const Wheel := preload("res://five/wheel.gd")
const COIN := 5 # The drop of an enemy without an element.
const COIN_WORTH := 14
const CHARGE := 60 # Kills for one great strike.
const STRIKE_RADIUS := 6.0

var stock := [0,0,0,0,0]
var wallet := 0
var active := 0
var sales := [0,0,0,0,0]
var forged := 0
var springs := 0
var repairs := 0 # In this round. Without a limit, standing still and repairing wins.
var track: RefCounted # The levels and items of the siege, null in the other modes.
var bag: RefCounted:
	set(value):
		bag = value
		wheel = Wheel.new()
		stock = wheel.held
		bag.wheel = wheel
		wheel.changed.connect(_turned)
		_weapon.edge = Wheel.COUNTER
		_weapon.element = ""
## The rules of the elements in the siege, null in the other modes: tokens are attributes there.
var wheel: RefCounted
var charge := 0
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
var belt := preload("res://phases/belt.gd").new()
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
	charge = mini(CHARGE, charge + 1)
	if _defeats % drop_every == 0:
		var index := (_defeats / drop_every - 1) % 5
		if foe.get("element"):
			index = ELEMENTS.find(foe.element)
		elif wheel:
			index = COIN
		_drops.drop(foe.global_position, index, 1)

func _collect(index:int, amount:int) -> void:
	if _run.finished or get_tree().paused or index < 0 or index > COIN or amount <= 0:
		return
	if index == COIN:
		credit(amount * COIN_WORTH)
		return
	if wheel:
		wheel.gain(index, amount)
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
	if index < 0 or index >= 5 or get_tree().paused or _run.finished or wheel:
		return
	active = index
	_weapon.element = ELEMENTS[active]
	_aura.tune(active)
	_refresh()
	tuned.emit(active)

## Other tokens: other attributes, and perhaps another element that leads.
func _turned() -> void:
	var fate: Dictionary = wheel.fate()
	_weapon.element = ELEMENTS[fate.lead] if fate.lead >= 0 else ""
	if fate.lead >= 0 and fate.lead != active:
		active = fate.lead
		_aura.tune(active)
		tuned.emit(active)
	_refresh()

func _strike() -> bool:
	if charge < CHARGE:
		_run.announce("气还没有攒满")
		return false
	charge = 0
	_weapon.burst(_pilot.global_position, STRIKE_RADIUS, 2 + 2 * int(_weapon.damage))
	_run.announce("大招 · %s" % Wheel.title(wheel.fate()))
	return true

func _live(i:int) -> bool:
	return _until[i] > _run.elapsed

func cast() -> bool:
	if _run.finished or get_tree().paused:
		return false
	if wheel:
		return _strike()
	if stock[active] < COST:
		_run.announce("%s不足  ·  同属性拾取可得双份" % ELEMENTS[active])
		return false
	if active == 1 and _live(1):
		_run.announce("回春还需 %d 秒" % ceili(_until[1] - _run.elapsed))
		return false
	if _live(active) or (active == 4 and _run.shields > 0):
		_run.announce("效果仍在持续")
		return false
	if active == 1 and _run.hp >= _run.max_hp:
		_run.announce("耐久已满")
		return false
	stock[active] -= COST
	_until[active] = _run.elapsed + TIMERS[active]
	if active == 1:
		_run.hp += 1
	if active == 4:
		_run.shields += 1
	apply()
	_aura.tune(active)
	_run.announce(SKILLS[active])
	_refresh()
	return true

func apply() -> void:
	# Rebuild from base values so expiring buffs never erase upgrades.
	_weapon.damage = (1. + forged + int(_live(0)) + _bonus("damage")) * maxf(.2, 1. + _item("damage"))
	_weapon.crit = _item("crit")
	_weapon.pierce = maxi(0, int(_item("pierce")))
	_weapon.blast = maxf(-.5, _item("blast"))
	_weapon.counter = maxf(0., _item("counter"))
	_pilot.fire_interval = _base_period * pow(.90,springs) * (.5 if _live(3) else 1.) * (1. - _bonus("interval")) / maxf(.3, 1. + _item("rate"))
	_pilot.move_speed = _speed * (1.3 if _live(2) else 1.) * maxf(.4, 1. + _bonus("speed") + _item("speed"))
	_drops.magnet = maxf(1., _drops.MAGNET_RADIUS + _bonus("magnet") + _item("magnet"))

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
	if wheel:
		wheel.restock()
	repairs = 0

func prices() -> Array:
	var result := []
	for i in 5:
		result.append(wheel.price(i) if wheel else maxi(least, PRICES[(i+_stage*2)%5]-int(discount*sales[i])))
	return result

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
		open_shop("没有可出售的「%s」" % ELEMENTS[index])
		return
	var value := trade(index)
	open_shop("售出一枚「%s」  +%d 文" % [ELEMENTS[index],value])

## Sells one token, or all of this element. Returns what they brought.
func trade(index:int, all := false) -> int:
	var earned: int = wheel.sell(index, all) if wheel else 0
	while not wheel and stock[index] > 0:
		earned += prices()[index]
		stock[index] -= 1
		sales[index] += 1
		if not all:
			break
	wallet += earned
	return earned

func pay(amount:int) -> void:
	wallet -= amount
	_run.balance = wallet

func buy(index:int) -> void:
	if not panel.visible or _run.finished or index<0 or index>=3:
		return
	var offer: Dictionary = offers()[index]
	if not offer.enabled:
		open_shop(offer.status)
		return
	if wallet < offer.price:
		open_shop("还差 %d 文，可出售左侧五行补足" % (offer.price-wallet))
		return
	wallet -= offer.price
	match index:
		0: forged += 1
		1: springs += 1
		2:
			_run.hp += 1
			repairs += 1
	apply()
	open_shop("「%s」已生效  −%d 文" % [offer.title,offer.price])

func close_shop() -> void:
	panel.hide()
	belt.show()
	_refresh()

func _refresh() -> void:
	_run.balance = wallet
	belt.refresh(active,stock.duplicate(),wallet)
	_hint()

func _hint() -> void:
	var label: String = SKILLS[active]
	if wheel:
		label = "空格   大招    气 %d / %d    %s" % [charge,CHARGE,Wheel.title(wheel.fate())]
	elif _live(active):
		label = "%s%s  ·  剩余 %d 秒" % [label.left(2),"冷却" if active==1 else "中",ceili(_until[active] - _run.elapsed)]
	elif active==4 and _run.shields>0:
		label = "壁垒生效中"
	else:
		label = "空格   %s    消耗 %d %s" % [label,COST,ELEMENTS[active]]
	if _run.skill_hint != label:
		_run.skill_hint = label
		_run.get_node("HUD").queue_redraw()
