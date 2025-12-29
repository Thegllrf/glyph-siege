extends RefCounted
## The five elements of one run. Tokens that are held are attributes, tokens that are sold are
## money, and their proportion decides the 命格. Rules only: the caller applies `stats`.
## Order everywhere 金 木 水 火 土, as in phases/elements.gd.

signal changed()

const Say := preload("res://tongue/say.gd")
enum { NONE, SINGLE, FLOW, CLASH, WHOLE }
const GLYPHS := ["金", "木", "水", "火", "土"]
## 相生: the element that each one feeds. 相克: the one that it beats. Every pair is one or the other.
const FEEDS := [2, 3, 1, 4, 0]
const BEATS := [1, 4, 3, 0, 2]
## The pair that begins with this element, such as 木生火.
const FLOWS := ["寒锋", "薪火", "春汛", "熔岩", "开山"]
## What some of the hits do, for the texts. See touch.gd.
const TOUCHES := ["弹向下一个敌人", "修补核心", "冻住敌人", "引燃周围", "震退敌人"]
const FLOW_TOUCHES := ["连弹两个并冻住", "引燃周围，兼修核心", "冻住一群，兼修核心", "引燃一片并震开", "震退敌人，再弹三个"]

## What one token gives, with the stat keys of the items.
const GIVES := [["damage", 0.02], ["max_hp", 0.2], ["speed", 0.01], ["rate", 0.02], ["core_max", 3.0]]
const NAMES := ["伤害", "机体耐久", "移速", "射速", "核心耐久"]
const SHORT := ["伤害", "耐久", "移速", "射速", "核心"]
## Between the parts of a sentence.
const COMMAS := {"zh": "，", "zh-Hant": "，", "ja": "、"}
const WHOLE_NUMBERS := ["max_hp", "core_max"]
const FORMED := 10
const STRONG := 30
## Factor on the attributes that a 命格 touches, from 10 tokens and from 30 on.
const FACTORS := {SINGLE: [1.3, 1.4], FLOW: [1.2, 1.3], CLASH: [0.8, 0.8], WHOLE: [1.25, 1.6]}
## More damage to enemies of the element that the leading one beats.
const COUNTER := 1.3
## Share of the hits that touch: with 10 tokens and with 30.
const ODDS := {NONE: [0.0, 0.0], SINGLE: [0.3, 0.42], FLOW: [0.2, 0.3], CLASH: [0.12, 0.12], WHOLE: [0.4, 0.6]}

## Of a token. It grows with every round held, as the prices of the shop do, and every one sold in a
## break takes a share off the next one, down to the least.
const PRICE := 13
const PRICE_STEP := 4
const FALL := 0.05
const LEAST := 0.5
## The two services of the shop. One turns tokens into the element that they feed, the other calls
## the enemies of an element for the next round.
const TURN := 3
const TURN_PRICE := 10
const TURN_STEP := 5
const CALL_PRICE := 30
const CALL_STEP := 6
const CALL_SHARE := 0.6

var held: Array[int] = [0, 0, 0, 0, 0]
var called := -1 # The element that was called for the next round.
var bonus := 0 # Added to the price of every token, from items.
var _sold: Array[int] = [0, 0, 0, 0, 0] # In this break.
var _turned := 0
var _round := 0


func gain(index: int, amount := 1) -> void:
	if _known(index) and amount > 0:
		held[index] += amount
		changed.emit()


## A new break: the prices recover, and nobody is called any more.
func restock(round_number := 0) -> void:
	_sold.fill(0)
	_turned = 0
	_round = round_number
	called = -1


## For the next token of this element. Each one sold in a break makes the next one cheaper.
func price(index: int) -> int:
	return roundi((PRICE + PRICE_STEP * _round) * maxf(LEAST, 1.0 - FALL * _sold[index])) + bonus


## Sells one token, or all of this element. Returns what they brought.
func sell(index: int, all := false) -> int:
	var earned := 0
	if not _known(index):
		return 0
	while held[index] > 0:
		earned += price(index)
		held[index] -= 1
		_sold[index] += 1
		if not all:
			break
	if earned > 0:
		changed.emit()
	return earned


## Turns up to `amount` tokens into the element that they feed, 木 into 火. Returns how many.
func turn(index: int, amount: int) -> int:
	if not _known(index):
		return 0
	var moved := clampi(amount, 0, held[index])
	if moved > 0:
		held[index] -= moved
		held[FEEDS[index]] += moved
		changed.emit()
	return moved


## What the next turn costs in this break, and how many tokens it takes.
func turn_price() -> int:
	return TURN_PRICE + TURN_STEP * _turned


## Turns up to three tokens for money. Returns how many.
func pay_turn(index: int) -> int:
	var moved := turn(index, TURN)
	_turned += int(moved > 0)
	return moved


func call_price() -> int:
	return CALL_PRICE + CALL_STEP * _round


## Once in a break.
func call_in(index: int) -> bool:
	if not _known(index) or called >= 0:
		return false
	called = index
	return true


func fate() -> Dictionary:
	return read(held)


func stats() -> Dictionary:
	return stats_of(held)


## The 命格 of any five counts, so that the shop can also show what a sale would change.
## `lead` and `second` are -1 when there is none; `strong` from 30 tokens on.
static func read(counts: Array) -> Dictionary:
	var total: int = counts.reduce(func(sum: int, each: int) -> int: return sum + each, 0)
	var result := {"kind": NONE, "strong": total >= STRONG, "lead": -1, "second": -1}
	if total < FORMED:
		return result
	var sorted := counts.duplicate()
	sorted.sort()
	var most: int = sorted[4]
	var next: int = sorted[3]
	if most * 10 <= total * 3 and sorted[0] * 10 >= total:
		result.kind = WHOLE
	elif most >= next * 2 and most * 10 >= total * 4:
		result.kind = SINGLE
		result.lead = counts.find(most)
	else:
		_pair(counts, most, next, result)
	return result


## With equal counts 相生 goes first. Then the fed element leads, and in 相冲 the one that beats.
static func _pair(counts: Array, most: int, next: int, result: Dictionary) -> void:
	for table: Array in [FEEDS, BEATS]:
		for from in 5:
			var to: int = table[from]
			var low := mini(counts[from], counts[to])
			if low != next or maxi(counts[from], counts[to]) != most:
				continue
			var first: bool = counts[from] > counts[to] or (most == next and table == BEATS)
			result.kind = FLOW if table == FEEDS else CLASH
			result.lead = from if first else to
			result.second = to if first else from
			return


static func stats_of(counts: Array) -> Dictionary:
	var fate := read(counts)
	var result := {}
	for i in 5:
		var factor := 1.0
		if fate.kind == WHOLE or i == fate.lead or (fate.kind == FLOW and i == fate.second):
			factor = FACTORS[fate.kind][int(fate.strong)]
		var key: String = GIVES[i][0]
		var value := snappedf(counts[i] * GIVES[i][1] * factor, 0.001)
		result[key] = floorf(value) if key in WHOLE_NUMBERS else value
	return result


## Factor on the damage to an enemy of this element, "" for one without.
static func against(fate: Dictionary, element: String) -> float:
	return COUNTER if fate.lead >= 0 and GLYPHS[BEATS[fate.lead]] == element else 1.0


static func odds(fate: Dictionary) -> float:
	return ODDS[fate.kind][int(fate.strong)]


## Of a pair, the one that feeds or beats the other.
static func source(fate: Dictionary) -> int:
	return fate.lead if (FEEDS if fate.kind == FLOW else BEATS)[fate.lead] == fate.second else fate.second


## One line on what it does, for the shop.
static func effect(fate: Dictionary) -> String:
	var share := roundi(odds(fate) * 100.0)
	match fate.kind:
		SINGLE:
			return Say.put("%s +%d%%，%d%% 的命中%s", [GLYPHS[fate.lead], _extra(fate), share, TOUCHES[fate.lead]])
		FLOW:
			var from := source(fate)
			return Say.put("%s%s +%d%%，%d%% 的命中%s", [GLYPHS[from], GLYPHS[FEEDS[from]], _extra(fate), share, FLOW_TOUCHES[from]])
		CLASH:
			return Say.put("%s −%d%%，%d%% 的命中%s", [GLYPHS[fate.lead], -_extra(fate), share, TOUCHES[fate.lead]])
		WHOLE:
			return Say.put("全部 +%d%%，%d%% 的命中轮流带五行效果", [_extra(fate), share])
	return Say.put("攒满 %d 枚令牌后，按比例定下命格", FORMED)


static func _extra(fate: Dictionary) -> int:
	return roundi((FACTORS[fate.kind][int(fate.strong)] - 1.0) * 100.0)


## What another mix of tokens would change, in one line.
static func outcome(before: Array, after: Array) -> String:
	var old := stats_of(before)
	var new := stats_of(after)
	var to := title(read(after))
	var parts: Array[String] = [Say.of("命格不变") if to == title(read(before)) else Say.put("命格变成「%s」", to)]
	var moved := range(5).filter(func(i: int) -> bool: return amount(i, old) != amount(i, new))
	for i: int in moved: # The line of the shop has no room for more than two with both values.
		parts.append("%s %s → %s" % [Say.of(NAMES[i]), amount(i, old), amount(i, new)] if moved.size() < 3 else "%s %s" % [Say.of(SHORT[i]), amount(i, new)])
	return COMMAS.get(Say.code, ", ").join(parts)


## What one token gives, such as "每枚伤害 +2%".
static func gift(index: int) -> String:
	var give: Array = GIVES[index]
	if give[0] == "max_hp":
		return Say.put("每 %d 枚%s +1", [roundi(1.0 / give[1]), NAMES[index]])
	return Say.put("每枚%s +%s", [NAMES[index], str(int(give[1])) if give[0] in WHOLE_NUMBERS else "%d%%" % roundi(give[1] * 100.0)])


## What the tokens of one element give, short: "+26%", "+3".
static func amount(index: int, stats: Dictionary) -> String:
	var key: String = GIVES[index][0]
	return "+%d" % stats[key] if key in WHOLE_NUMBERS else "+%d%%" % roundi(stats[key] * 100.0)


static func title(fate: Dictionary) -> String:
	match fate.kind:
		SINGLE:
			return Say.put("单行 · %s", GLYPHS[fate.lead])
		FLOW:
			var from := source(fate)
			return Say.put("%s生%s · %s", [GLYPHS[from], GLYPHS[FEEDS[from]], FLOWS[from]])
		CLASH:
			var from := source(fate)
			return Say.put("相冲 · %s克%s", [GLYPHS[from], GLYPHS[BEATS[from]]])
		WHOLE:
			return Say.of("混元")
	return Say.of("未成形")


func _known(index: int) -> bool:
	return index >= 0 and index < 5
