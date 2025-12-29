extends RefCounted
## Experience and upgrade choices of one run. Rules only: the caller feeds one point for each
## destroyed enemy, opens the choice while `pending` is above 0 and applies the effects.

## Once for each gain that reached a new level, after `level`, `xp` and `pending` are final.
signal levelled(level: int)

const Say := preload("res://tongue/say.gd")
## One or two levels in each of the ten rounds. They are spent when the round is over.
const FIRST_COST := 30
const COST_STEP := 9
const HAND := 3

## `amount` is the effect of one rank. It also fills the number in `detail`, so they cannot differ.
## Cards without `max` are small, have no limit and only fill a hand when the others run out.
const CARDS := {
	"damage": {"stat": "damage", "amount": 0.2, "max": 5, "glyph": "锋", "title": "开锋", "detail": "每次命中伤害 +%s"},
	"interval": {"stat": "interval", "amount": 0.08, "max": 3, "glyph": "弦", "title": "上弦", "detail": "射击间隔缩短 %s"},
	"speed": {"stat": "speed", "amount": 0.08, "max": 3, "glyph": "疾", "title": "疾行", "detail": "移动速度 +%s"},
	"heal": {"stat": "heal", "amount": 2, "max": 3, "glyph": "修", "title": "整修", "detail": "立即恢复 %s 点耐久"},
	"magnet": {"stat": "magnet", "amount": 2, "max": 2, "glyph": "聚", "title": "聚灵", "detail": "令牌吸附距离 +%s 米"},
	"core_heal": {"stat": "core_heal", "amount": 15, "max": 3, "glyph": "固", "title": "固本", "detail": "太极核心恢复 %s 点"},
	"charge": {"stat": "charge", "amount": 0.15, "max": 2, "glyph": "养", "title": "养气", "detail": "大招攒气速度 +%s"},
	"edict": {"stat": "edict", "amount": 1, "max": 2, "glyph": "续", "title": "续令", "detail": "天令「滅」次数 +%s"},
	"brick": {"stat": "core_heal", "amount": 5, "glyph": "砖", "title": "添砖", "detail": "太极核心恢复 %s 点"},
	"glean": {"stat": "magnet", "amount": 0.5, "glyph": "拾", "title": "拾遗", "detail": "令牌吸附距离 +%s 米"},
	"step": {"stat": "speed", "amount": 0.01, "glyph": "步", "title": "碎步", "detail": "移动速度 +%s"},
}
const PERCENT := ["damage", "interval", "speed", "charge"]

var level := 1
var xp := 0
var pending := 0
var _ranks := {}


func next_xp() -> int:
	return FIRST_COST + COST_STEP * (level - 1)


func gain(amount: int) -> void:
	if amount <= 0:
		return
	var before := level
	xp += amount
	while xp >= next_xp():
		xp -= next_xp()
		level += 1
		pending += 1
	if level > before:
		levelled.emit(level)


## Three different cards. The same generator state, ranks and arguments give the same hand.
## Repairs are only offered to a damaged mech or core.
func deal(seed_source: RandomNumberGenerator, hurt: bool, core_hurt := true) -> Array:
	var pool := []
	var spare := []
	for id: String in CARDS:
		var card: Dictionary = CARDS[id]
		if not card.has("max"):
			spare.append(id)
		elif card.stat == "core_heal" and not core_hurt:
			continue
		elif rank(id) < card.max and (hurt or card.stat != "heal"):
			pool.append(id)
	var hand := []
	while hand.size() < HAND:
		var source := spare if pool.is_empty() else pool
		hand.append(_face(source.pop_at(seed_source.randi_range(0, source.size() - 1))))
	return hand


## The same cards with their texts in the language of now: a hand can be kept in a file.
func faces(hand: Array) -> Array:
	return hand.map(func(card: Dictionary) -> Dictionary: return _face(card.id))


## Uses up one pending choice. Ignored without one, for an unknown id and at the maximum rank.
func take(id: String) -> void:
	if pending == 0 or not CARDS.has(id) or rank(id) >= CARDS[id].get("max", INF):
		return
	_ranks[id] = rank(id) + 1
	pending -= 1


func rank(id: String) -> int:
	return _ranks.get(id, 0)


## The sum of all ranks taken, 0 without any. `damage`, `interval`, `speed` and `charge` are shares of the base value
## (0.16 is 16%). For `heal`, `core_heal` and `edict` apply the difference that a `take` makes.
func bonus(stat: String) -> float:
	var total := 0.0
	for id: String in _ranks:
		if CARDS[id].stat == stat:
			total += CARDS[id].amount * _ranks[id]
	return total


## Its texts are in the language of now, `faces` makes them anew.
func _face(id: String) -> Dictionary:
	var card: Dictionary = CARDS[id]
	var number := "%d%%" % roundi(card.amount * 100) if card.stat in PERCENT else str(card.amount)
	var status := Say.put("等级 %d / %d", [rank(id), card.max]) if card.has("max") else "不限次数"
	return {"id": id, "glyph": card.glyph, "title": card.title, "detail": Say.put(card.detail, number), "status": status, "enabled": true}
