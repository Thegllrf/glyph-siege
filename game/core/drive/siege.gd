extends Node
## Owns the core, the breaks between the rounds with their shop, and everything that was bought there.
signal resumed()
signal noted() # In a break, after everything that was done there. See last/keeper.gd.
signal cue(id: String)
## A unit of its own craft, or a giant when it lies on the board.
signal felled(at: Vector3, glyph: String, strength: float)

enum Step { FIGHT, LEVEL, SHOP, GIFT }
const Elements := preload("res://phases/elements.gd")
const Wing := preload("res://ally/wing.gd")
const Catalog := preload("res://items/catalog.gd")
const Sheet := preload("res://core/drive/sheet.gd")
const Tiers := preload("res://round/tiers.gd")
const Say := preload("res://tongue/say.gd")
const Options := preload("res://setup/options.gd")
const Book := preload("res://strokes/book.gd")
const MAX_WINGS := 4
const MOST_STRIKES := 3 # Of the breath. Items can bring more.
## These stats are given out once, when they are bought.
const ONCE: Array[String] = ["heal", "max_hp", "life", "core_max", "core_heal", "edict"]
## An exploding enemy can set off the next one, a few in each step so that it can be seen.
const BURSTS := 2
const Giant := preload("res://giant/giant.gd")
const Boss := preload("res://boss/general.gd")
const Dragon := preload("res://dragon/dragon.gd")
const GIANT_ROUND := 5
const BOSS_ROUND := 10 # The victory. Tiers.lord tells who comes in every fifth round.
const GUEST_DELAY := 6.0
const GIANT_HEALTH := 90
const BOSS_HEALTH := 260
const DRAGON_HEALTH := 330 # Three times as much in round 15.
const GIANT_STRIKE := 6
const GIANT_WORTH := 10
const GIANT_STEP := 0.83
## Who it is, its health in its first round, and what is said when it comes, falls and changes.
const LORDS := {
	"死": [Giant, GIANT_HEALTH, "巨型「死」正走向太极核心！", "巨型「死」已倒下！", []],
	"將": [Boss, BOSS_HEALTH, "敌将「將」亲自出战！", "敌将已倒下！", ["將軍！离开亮起的线路", "敌将狂怒，从火环的缺口穿过去"]],
	"龍": [Dragon, DRAGON_HEALTH, "「龍」破云而下！", "「龍」已坠落！", ["龙身要缠住核心，打断发亮的龙节", "龙息将至，绕开火扇或贴近龙身"]],
}
const RECOIL := 3.2 # Metres that a hit on the mech clears around it.
const SIEGE_GROWTH := 0.25 # Added share of the damage to the core for every round held.
const REPAIR := 3 # Health that the mech gets back in every break.
const FALL_SECONDS := 3.0 # The player watches the boss fall before the report or the shop opens.

var tier := 0
var step := Step.FIGHT
var keep := preload("res://keep/core.gd").new()
var bar := preload("res://keep/bar.gd").new()
var edict := preload("res://edict/edict.gd").new()
var prep := preload("res://prep/panel.gd").new()
var track := preload("res://level/track.gd").new()
var meter := preload("res://level/bar.gd").new()
var wings: Array[Node3D] = []
var bag := preload("res://items/bag.gd").new()
var stall := preload("res://items/stall.gd").new()
var bazaar := preload("res://bazaar/panel.gd").new()
var escort := preload("res://core/drive/escort.gd").new()
var _given := {}
var _most := {} # The highest that every stat of ONCE has been.
var _message := ""
var _spoken := Say.code # The language of the message, which is kept in the file of the siege too.
var _bursts: Array[Vector3] = []
var _weapon: Node3D
var _guest_at := INF
var _guest: Node3D
var _free_at := INF # The clock at which a fallen giant lets the round end.
var boss_bar := preload("res://core/drive/boss_bar.gd").new()
var _recoil := false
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

func setup(pilot: Node3D, weapon: Node3D, run: CanvasLayer, forge: Node, waves: Node3D, overlay: CanvasLayer) -> void:
	_pilot = pilot
	_weapon = weapon
	_run = run
	_forge = forge
	_waves = waves
	tier = Options.tier
	waves.tier = tier
	Giant.Plating.parts() # Builds the shared meshes now and not in the middle of a round.
	add_child(pops)
	pops.hero = pilot
	add_child(barrage)
	barrage.setup(pilot)
	barrage.locked.connect(_locked)
	barrage.struck.connect(_shelled)
	add_child(keep)
	keep.begin()
	keep.struck.connect(_core_struck)
	keep.fallen.connect(run.lose_core)
	keep.fallen.connect(cue.emit.bind("core_lost"))
	keep.grown.connect(func(level: int) -> void: run.announce(Say.put("太极核心升至 %d 级", level)))
	waves.keep = keep
	waves.keep_hit.connect(func(amount: int) -> void: keep.hurt(roundi(amount * (1.0 + _run.held * SIEGE_GROWTH) * Tiers.late(_run.held + 1))))
	forge.touch.mended.connect(keep.repair)
	forge.charged.connect(func() -> void:
		keep.feed(keep.next_qi()) # A full breath raises the core by a level too.
		if edict.charges < MOST_STRIKES:
			_arm(1))
	forge.track = track
	forge.bag = bag
	bag.wheel = forge.wheel
	forge.drop_every = Tiers.LEVELS[tier].drop
	forge.tier = tier
	_chance.seed = randi()
	stall.setup(bag, _chance)
	bag.changed.connect(_equip)
	waves.spawned.connect(_watch)
	run.hurt_feedback.connect(func(_blocked: bool) -> void: _recoil = true)
	run.overran.connect(_overtime)
	add_child(escort)
	escort.setup(pilot, keep, waves)
	escort.cue.connect(cue.emit)
	escort.sent.connect(func(body: Node3D, glyph: String) -> void:
		_watch(body)
		body.destroyed.connect(func() -> void: felled.emit(body.global_position, glyph, 1.6), CONNECT_ONE_SHOT)
		body.destroyed.connect(forge.on_kill.bind(body), CONNECT_ONE_SHOT))
	waves.enemy_down.connect(track.gain.bind(1))
	track.levelled.connect(func(level: int) -> void:
		run.announce(Say.put("升到 %d 级，回合结束后选强化", level))
		cue.emit("level_up"))
	forge.tuned.connect(func(index: int) -> void: keep.tint(Elements.COLORS[index]))
	keep.tint(Elements.COLORS[forge.active])
	add_child(edict)
	edict.spent.connect(func(left: int) -> void: forge.strikes = left)
	edict.landed.connect(func(_kills: int) -> void:
		forge.touch.wave(edict.global_position, edict.RADIUS)
		cue.emit("edict_strike"))
	_arm(1)
	overlay.add_child(bar)
	bar.watch(keep)
	overlay.add_child(meter)
	meter.watch(track)
	overlay.add_child(boss_bar)
	overlay.add_child(prep)
	prep.chosen.connect(_learn)
	prep.skipped.connect(_learn.bind(0))
	overlay.add_child(bazaar)
	bazaar.sell.connect(_sell)
	bazaar.buy.connect(_buy)
	bazaar.lock.connect(_lock)
	bazaar.reroll.connect(_reroll)
	bazaar.turn.connect(_turn)
	bazaar.call_in.connect(_call)
	bag.lasting = Book.gifts()

func _physics_process(_delta: float) -> void:
	if not _run or _run.finished:
		return
	if _recoil:
		_recoil = false
		_weapon.burst(_pilot.global_position, RECOIL, 1 + int(_weapon.damage))
	for i in mini(BURSTS, _bursts.size()):
		_weapon.burst(_bursts.pop_front())
	if _run.elapsed >= _free_at:
		_free_at = INF
		_run.bound = false
	if _run.elapsed >= _guest_at:
		_guest_at = INF
		_send_giant()
	elif is_instance_valid(giant) and giant.alive and not giant is Dragon and _run.elapsed >= _step_at:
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
	var glyph := Tiers.lord(_run.held + 1)
	var lord: Array = LORDS[glyph]
	if not is_instance_valid(_guest):
		_raise_guest()
	giant = _guest
	_guest = null
	_run.bound = true
	_free_at = INF
	if lord[4]:
		giant.pilot = _pilot
		giant.swept.connect(_giant_swept)
		giant.cue.connect(cue.emit)
		giant.enraged.connect(func(stage: int) -> void: _run.announce(lord[4][clampi(stage, 1, 2) - 1]))
	if giant is Boss:
		giant.summon.connect(escort.summon)
	# From the side away from the player, not from behind the low camera and not under the panels.
	giant.global_position = Vector3(-11.0 if _pilot.global_position.x > 0 else 11.0, 0, -1.0 if glyph == "死" else 1.0)
	_pilot.register_foe(giant)
	giant.contact.connect(_giant_strike)
	giant.destroyed.connect(_giant_down.bind(lord[3]))
	giant.toppled.connect(func(at: Vector3) -> void: felled.emit(at, glyph, 3.0))
	giant.deploy(keep)
	boss_bar.follow(giant, glyph)
	_run.announce(lord[2])
	cue.emit("core_low")

## Built during the break before its round, because that takes a tenth of a second.
func _raise_guest() -> void:
	var lord: Array = LORDS[Tiers.lord(_run.held + 1)]
	_guest = lord[0].new()
	_guest.max_hp = roundi(lord[1] * Tiers.giant(_run.held + 1, tier))
	add_child(_guest)

## A blow that reached the mech but not the core.
func _giant_swept() -> void:
	if giant.strikes(_pilot.global_position):
		_waves.player_hit.emit(1)

func _giant_strike() -> void:
	cue.emit("giant_strike")
	keep.hurt(GIANT_STRIKE)
	if giant.strikes(_pilot.global_position):
		_waves.player_hit.emit(1)

## The time is over and the great enemy still stands. Nobody else comes, only it has to fall now.
func _overtime() -> void:
	_waves.dry_up()
	escort.stop()
	if _free_at < INF: # It is falling already.
		return
	_run.announce(Say.put("时间到！击倒「%s」才能过关", Tiers.lord(_run.held + 1)))
	cue.emit("core_low")

func _giant_down(words: String) -> void:
	_free_at = _run.elapsed + FALL_SECONDS
	cue.emit("giant_fall")
	_run.announce(words)
	track.gain(GIANT_WORTH)
	_waves.enemy_down.emit()
	if _run.held + 1 == BOSS_ROUND:
		_run.settled = true
		_waves.halt()
		escort.stop()
		barrage.reset()
		barrage.set_physics_process(false)
		get_tree().create_timer(FALL_SECONDS, false, true).timeout.connect(_run.win_siege)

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
	boss_bar.visible = enabled and is_instance_valid(giant) and giant.hp > 0
	bar.visible = enabled
	meter.visible = enabled

func release() -> bool:
	var released: bool = edict.release(_pilot.global_position)
	if released:
		cue.emit("edict_charge")
	elif edict.charges == 0:
		_run.announce("气还没攒满，击破敌人来攒")
	return released

## Everything that a round brings: enemies, repairs and the units with a craft of their own.
func begin() -> void:
	var number: int = _run.held + 1
	var seconds: float = _run.Schedule.seconds(number)
	_waves.invite.callv(_forge.guests())
	_waves.begin_round(number, seconds)
	escort.begin(Tiers.craft(number, tier), seconds)
	escort._round = number + Tiers.LEVELS[tier].early # Their health grows with it.
	edict.damage = edict.DAMAGE + number / 2
	_run.hp = mini(_run.max_hp, _run.hp + (REPAIR if number > 1 else 0) + int(bag.stat("mend")))
	_run.shields = maxi(_run.shields, int(bag.stat("shield")))
	keep.repair(int(bag.stat("core_mend")))
	_arm(int(bag.stat("edict_round")))
	_guest_at = _run.elapsed + GUEST_DELAY if number % GIANT_ROUND == 0 else INF

## Who has practised every stroke of 永 begins with one item out of three. False without that.
func welcome() -> bool:
	if Book.plain or not Book.is_whole():
		return false
	step = Step.GIFT
	_hand = Book.Strokes.hand(bag, _chance)
	prep.present(prep.GIFT, 1, _hand, INF)
	return true

func intermission() -> void:
	escort.stop()
	barrage.reset()
	barrage.set_physics_process(true) # The victory stopped it.
	edict.recall()
	if is_instance_valid(giant):
		giant.retire()
	giant = null
	_free_at = INF
	_run.bound = false
	_struck_at = -1.0 # The clock may have gone back.
	_step_at = 0.0
	if (_run.held + 1) % GIANT_ROUND == 0:
		_raise_guest()
	_forge.restock(_run.held)
	_forge.credit(int(bag.stat("income")))
	stall.open(_run.held)
	_message = _greeting()
	_next()

func _greeting() -> String:
	return Say.put("第 %d 回合守住了。令牌留着加属性，卖掉换道具。", _run.held)

## The language changed on the settings page, over a page of the break.
func _retell() -> void:
	var page: Control = {Step.LEVEL: prep, Step.SHOP: bazaar}.get(step)
	if page:
		for offer: Dictionary in stall.offers: # Its lines were written when it was dealt.
			offer.lines = Catalog.lines(offer.id, offer.owned)
		var seen := page.visible
		reopen()
		page.visible = seen

## First the levels that were reached in the fight, then the shop.
func _next() -> void:
	if track.pending > 0:
		step = Step.LEVEL
		_hand = track.deal(_chance, _run.hp < _run.max_hp, keep.hp < keep.max_hp)
	else:
		prep.close()
		step = Step.SHOP
	reopen()

## The page of the break. Also of a game that goes on after a while, see last/state.gd.
func reopen() -> void:
	if step == Step.LEVEL:
		_hand = track.faces(_hand)
		prep.present(prep.LEVEL, track.level - track.pending + 1, _hand, INF)
		noted.emit()
	else:
		if _spoken != Say.code:
			_message = _greeting()
		_show()

func _learn(index: int) -> void:
	if step == Step.GIFT:
		bag.add(_hand[index].id)
		prep.close()
		step = Step.FIGHT
		cue.emit("evolve")
		resumed.emit()
		return
	if step != Step.LEVEL:
		return
	var card: Dictionary = _hand[index]
	var before := {}
	for stat: String in ["heal", "core_heal", "edict"]:
		before[stat] = track.bonus(stat)
	track.take(card.id)
	_run.hp = mini(_run.max_hp, _run.hp + int(track.bonus("heal") - before.heal))
	keep.repair(int(track.bonus("core_heal") - before.core_heal))
	_arm(int(track.bonus("edict") - before.edict))
	_forge.apply()
	cue.emit("start")
	_next()

func _arm(orders: int) -> void:
	if orders > 0:
		edict.charges += orders
		_forge.strikes = edict.charges

## The pause menu covers the pages of the break and gives them back.
func cover(hidden: bool) -> void:
	if step in [Step.LEVEL, Step.GIFT]:
		prep.visible = not hidden
	elif step == Step.SHOP:
		bazaar.visible = not hidden

## The same page as in the break, but only to look at.
func look() -> void:
	_message = Say.of("战斗已暂停。回合结束后才能买卖。")
	_show()

func _show() -> void:
	_spoken = Say.code
	_run.balance = _forge.wallet
	var owned: Array = bag.owned()
	for item: Dictionary in owned:
		item.lines = Catalog.effect(item.id, item.count) # The effect of one, for the hint under the mouse.
	bazaar.present({
		"round": _run.held + int(step == Step.FIGHT), "rounds": _run.Schedule.count(),
		"wallet": _forge.wallet, "stock": _forge.stock.duplicate(), "prices": _forge.prices(),
		"turn_price": _forge.wheel.turn_price(), "call_price": _forge.wheel.call_price(), "called": _forge.wheel.called,
		"offers": stall.offers, "reroll_price": stall.reroll_price(), "owned": owned,
		"sheet": Sheet.rows(bag, _run, _forge), "message": _message, "shopping": step == Step.SHOP,
	})
	if step == Step.SHOP:
		noted.emit()

func leave() -> void:
	bazaar.close()
	if step == Step.SHOP:
		step = Step.FIGHT
		resumed.emit()

func _sell(index: int, all: bool) -> void:
	if step != Step.SHOP:
		return
	var earned: int = _forge.trade(index, all)
	_message = Say.put("卖出「%s」  +%d 文", [_forge.ELEMENTS[index], earned]) if earned else Say.put("没有可出售的「%s」", _forge.ELEMENTS[index])
	cue.emit("coin" if earned else "hit")
	_show()

func _turn(index: int) -> void:
	if step != Step.SHOP:
		return
	var from: String = _forge.ELEMENTS[index]
	var to: String = _forge.ELEMENTS[_forge.Wheel.FEEDS[index]]
	var before: int = _forge.stock[index]
	var price: int = _forge.turn(index)
	if price < 0:
		_message = Say.put("还差 %d 文", _forge.wheel.turn_price() - _forge.wallet) if before else Say.put("没有「%s」可以转化", from)
	else:
		_message = Say.put("%d 枚%s化成了%s  −%d 文", [before - _forge.stock[index], from, to, price])
	cue.emit("hit" if price < 0 else "evolve")
	_show()

func _call(index: int) -> void:
	if step != Step.SHOP:
		return
	var price: int = _forge.call_in(index)
	if price >= 0:
		_message = Say.put("下回合会来更多「%s」敌人，掉的也多是%s  −%d 文", [_forge.ELEMENTS[index], _forge.ELEMENTS[index], price])
	elif _forge.wheel.called >= 0:
		_message = Say.of("每次歇战只能引一种敌人")
	else:
		_message = Say.put("还差 %d 文", _forge.wheel.call_price() - _forge.wallet)
	cue.emit("hit" if price < 0 else "coin")
	_show()

func _buy(index: int) -> void:
	if step != Step.SHOP or index >= stall.offers.size():
		return
	var offer: Dictionary = stall.offers[index].duplicate()
	var paid: int = stall.buy(index, _forge.wallet)
	if paid < 0:
		_message = Say.of("已经卖出了") if offer.sold else Say.put("还差 %d 文，可以先卖出五行", offer.price - _forge.wallet)
		cue.emit("hit")
	else:
		_forge.pay(paid)
		_message = Say.put("「%s」已装上  −%d 文", [offer.title, paid])
		cue.emit("evolve")
	_show()

func _reroll() -> void:
	if step != Step.SHOP:
		return
	var paid: int = stall.reroll(_forge.wallet)
	if paid < 0:
		_message = Say.put("还差 %d 文才能换货", stall.reroll_price() - _forge.wallet)
		cue.emit("hit")
	else:
		_forge.pay(paid)
		_message = Say.put("换了一批新货  −%d 文", paid) if paid else Say.of("换了一批新货，这次免费")
		cue.emit("coin")
	_show()

func _lock(index: int) -> void:
	if step == Step.SHOP:
		stall.toggle_lock(index)
		_show()

## Applies what the bag gained since the last time, and everything that is always on.
func _equip() -> void:
	var gain := {}
	var fresh := {} # The part above the most that there ever was. Only that heals: tokens come and go.
	for stat: String in ONCE:
		var total := int(bag.stat(stat))
		gain[stat] = total - int(_given.get(stat, 0))
		_given[stat] = total
		fresh[stat] = maxi(0, total - int(_most.get(stat, 0)))
		_most[stat] = maxi(total, int(_most.get(stat, 0)))
	_run.max_hp = maxi(1, _run.base_hp + int(bag.stat("max_hp")))
	_run.hp = clampi(_run.hp + fresh.max_hp + maxi(0, gain.heal), 1, _run.max_hp)
	_run.lives += maxi(0, gain.life)
	_run.dodge = bag.stat("dodge")
	var core: int = keep.hp
	keep.grow(gain.core_max)
	keep.hp = mini(keep.hp, core + fresh.core_max)
	keep.repair(gain.core_heal)
	keep.guard = bag.stat("core_guard")
	_arm(gain.edict)
	while wings.size() < mini(MAX_WINGS, int(bag.stat("wing"))):
		_launch()
	for wing in wings:
		wing.damage = maxi(1, 1 + int(bag.stat("wing_damage")))
	_forge.apply()

func _watch(body: Node3D, _glyph := "") -> void:
	body.destroyed.connect(_fell.bind(body), CONNECT_ONE_SHOT)

func _fell(body: Node3D) -> void:
	var odds := bag.stat("burst")
	if odds > 0.0 and _bursts.size() < 24 and randf() < odds:
		_bursts.append(body.global_position)

func _launch() -> void:
	var wing := Wing.new()
	add_child(wing)
	wing.setup(_pilot, keep)
	wing.shot.connect(func(_from: Vector3, _to: Vector3) -> void: cue.emit("wing_shot"))
	wing.guard = not wings.is_empty()
	wings.append(wing)
