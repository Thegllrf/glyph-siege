extends "res://touch/page.gd"
## The shop between two rounds and the look at the items in a fight, on three leaves instead of one page.
## See bazaar/panel.gd: it holds the state, and its functions say no when something cannot be done.

const Wheel := preload("res://five/wheel.gd")
const Intel := preload("res://bazaar/intel/rounds.gd")
const LEAVES := {"cards": "字铺", "five": "五行", "gear": "机甲", "brief": "战策"}
const LINE := 30

var _leaf := ""
var _item := -1 # The item that shows what it does.
var _yard: Control
var _state: Dictionary


func _open() -> bool:
	var now: bool = _app.siege != null and _app.siege.bazaar.is_visible_in_tree()
	if now and not visible:
		_yard = _app.siege.bazaar
		_leaf = "cards" if _yard._state.shopping else "gear"
		_item = -1
	return now


func _moving() -> bool:
	return not _yard._beats.is_empty()


func _paint() -> void:
	_state = _yard._state
	_veil(0.97)
	var shopping: bool = _state.shopping
	var keys := ["cards", "five", "gear"] if shopping else ["gear", "five", "brief"]
	var tab := 236.0 if far() else 212.0
	for i in 3:
		var box := Rect2(_left + i * tab, 16, tab - 12, 104)
		_boxes[keys[i]] = box
		var now: bool = _leaf == keys[i]
		_plate(box, BRASS if now else Color("1e2a2a"), BRASS if now else HAIR)
		_text(LEAVES[keys[i]], box.get_center().x, 84, 46, INK if now else BRASS, 0.5, true, box.size.x - 16)
	var number := maxi(1, _state.round)
	_text(Say.put("第 %d 回合守住了" if shopping else "第 %d 回合", number), _left + 28 + tab * 3, 80, 34, FADED, 0.0, false, _right - _left - tab * 3 - 364, 80)
	var poor: float = _yard._beat("poor")
	_text(Say.put("%d 文", _state.wallet), _right + sin(poor * 22.0) * 8.0 * poor, 88, 60, BRASS.lerp(LOSS, minf(1.0, poor * 2.0)), 1.0, false, _room(310))
	match _leaf:
		"cards": _cards()
		"five": _five()
		"gear": _gear()
		"brief": _brief()
	var y := _low - 124
	var go := Rect2(_right - 380, y, 380, 124)
	_button("go", go, "", true)
	if shopping and far():
		_text("迎战", go.get_center().x, y + 64, 54, INK, 0.5, true, 344)
		_text(Say.put("第 %d 回合", _state.round + 1), go.get_center().x, y + 104, 32, INK, 0.5, false, 344)
	elif shopping:
		_text("迎战", go.position.x + 34, go.get_center().y + 24, 66, INK, 0.0, true, 190)
		_text(Say.put("第 %d 回合", _state.round + 1), go.end.x - 24, go.get_center().y + 12, 32, INK, 1.0, false, _room(150))
	else:
		_text("返回战斗", go.get_center().x, go.get_center().y + 22, 60, INK, 0.5, true, 350, 110)
	var room := go.position.x - _left - 24
	if _leaf == "cards":
		var usable: bool = _yard._rollable()
		_button("reroll", Rect2(go.position.x - 344, y, 320, 124), Say.put("换一批  %d 文", _state.reroll_price) if _state.reroll_price else "免费换一批", false, usable and _state.wallet >= _state.reroll_price, 40)
		room -= 344
	var words: String = _state.message.replace("\n", " ").strip_edges() if shopping else "回合结束后才能买卖"
	if _leaf == "gear" and _item >= 0 and _item < _state.owned.size():
		var item: Dictionary = _state.owned[_item]
		var signs := ["：", "；"] if Say.code in READS else [": ", "; "]
		words = "%s ×%d%s%s" % [Say.of(item.title), item.count, signs[0], signs[1].join(item.get("lines", []).map(func(line: Dictionary) -> String: return Say.of(line.text)))]
	elif _leaf == "five" and shopping and not words:
		words = "令牌留着加属性，卖掉换钱"
	draw_rect(Rect2(_left, y + 14, 6, 96), BRASS)
	_lines(words, _left + 24, y + (44 if far() else 52), 32, PAPER.lerp(BRASS, _yard._beat("message")), room - 24, 0.0, 120)


# ---- Offers ----

func _cards() -> void:
	var wide := (_right - _left - 3 * 18.0) / 4.0
	for i in mini(4, _state.offers.size()):
		var shake: float = _yard._beat("no Buy%d" % i)
		_card(i, _state.offers[i], Rect2(_left + i * (wide + 18) + sin(shake * 25.0) * 9.0 * shake, 138, wide, _low - 124 - 18 - 138))


func _card(i: int, offer: Dictionary, box: Rect2) -> void:
	var tier: Dictionary = _yard.TIERS[clampi(offer.tier, 0, 3)]
	var tone: Color = tier.tone
	_plate(box, tier.base, BRASS if offer.locked else tier.edge, 20, 2.0 + offer.tier * 0.7)
	var faint := 0.35 if offer.sold else 1.0
	var a := box.position
	# Names are longer than a character: the great one moves aside for them.
	var middle := box.get_center().x + (20 if far() else 0)
	var beside := _room(middle - a.x - 78)
	_text(Say.word(tier.name), a.x + 22, a.y + 48, 36, Color(tone, faint), 0.0, true, beside)
	if offer.max:
		_text("%d / %d" % [offer.owned, offer.max], a.x + 22, a.y + 90, SMALL, Color(FADED, faint))
	elif offer.owned:
		_text(Say.put("已有 %d", offer.owned), a.x + 22, a.y + 90, SMALL, Color(FADED, faint), 0.0, false, beside)
	if offer.get("arm", false):
		_text("副武器", a.x + 22, a.y + 132, SMALL, Color(JADE, faint), 0.0, false, beside, 60)
	if far():
		_text(offer.glyph, middle, a.y + 122, 104, Color(tone, faint), 0.5, true)
	else:
		_text(offer.glyph, middle, a.y + 134, 124, Color(tone, faint), 0.5, true)
	_text(offer.title, box.get_center().x, a.y + 194, 42, Color(PAPER, faint), 0.5, true, _room(box.size.x - 24))
	if not offer.sold:
		var lock := Rect2(box.end.x - 112, a.y + 8, 104, 104)
		_boxes["lock%d" % i] = lock
		_padlock(lock.get_center(), offer.locked)
	var y := a.y + 240
	var changes: Array = offer.get("changes", [])
	var px := 38 if offer.lines.size() + changes.filter(func(change: String) -> bool: return change != "").size() < 4 else LINE
	if Say.code != "zh" and not offer.sold:
		_effects(offer.lines, changes, Rect2(a.x + 22, a.y + 208, box.size.x - 40, box.size.y - 208 - KEY - 22))
	for k in offer.lines.size():
		if offer.sold or Say.code != "zh":
			break
		var line: Dictionary = offer.lines[k]
		y = _lines(line.text.replace("\n", " "), a.x + 22, y, px, PAPER if line.good else LOSS, box.size.x - 40) + 4
		if k < changes.size() and changes[k] and y < box.end.y - 118:
			_text(changes[k], a.x + 22, y - 6, px, GAIN if line.good else LOSS)
			y += px * 1.3
	var short: int = offer.price - _state.wallet
	var price := Rect2(a.x + 14, box.end.y - 14 - KEY, box.size.x - 28, KEY)
	if offer.sold:
		_text("已售", box.get_center().x, a.y + 330, 76, CINNABAR.lightened(0.25), 0.5, true, box.size.x - 30)
		return
	_button("buy%d" % i, price, "", short <= 0)
	_text(Say.put("%d 文", offer.price), price.position.x + 26, price.get_center().y + 16, 46, INK if short <= 0 else LOSS, 0.0, false, _room(price.size.x * 0.5))
	_text(Say.word("买") if short <= 0 else Say.put("差 %d", short), price.end.x - 26, price.get_center().y + 15, 42 if short <= 0 else 32, INK if short <= 0 else LOSS, 1.0, short <= 0, _room(price.size.x * 0.5 - 60), 90)


## What a translated offer does: all lines in one size, the largest in which they fit.
func _effects(lines: Array, changes: Array, box: Rect2) -> void:
	var font := get_theme_default_font()
	var px := 36
	var rows := [] # Text and colour.
	while true:
		rows.clear()
		for k in lines.size():
			for row in broken(font, Say.of(lines[k].text.replace("\n", " ")), px, box.size.x, 0.0 if px == LEAST else px * PITCH * 4.0)[1]:
				rows.append([row, PAPER if lines[k].good else LOSS])
			if k < changes.size() and changes[k]:
				rows.append([Say.of(changes[k]), GAIN if lines[k].good else LOSS])
		if rows.size() * px * PITCH <= box.size.y or px <= LEAST:
			break
		px -= 2
	for i in rows.size():
		write(self, font, rows[i][0], box.position + Vector2(0, px + i * px * PITCH), px, rows[i][1], 0.0, box.size.x)


func _padlock(at: Vector2, locked: bool) -> void:
	_plate(Rect2(at - Vector2(38, 38), Vector2(76, 76)), BRASS if locked else Color("1e2a2a"), BRASS if locked else HAIR, 10)
	var ink := INK if locked else FADED
	draw_rect(Rect2(at + Vector2(-19, -3), Vector2(38, 28)), ink)
	var hinge := at + Vector2(0 if locked else 10, -5)
	draw_arc(hinge, 13, PI, TAU, 16, ink, 5.5, true)
	if not locked:
		draw_line(hinge + Vector2(-13, 0), hinge + Vector2(-13, 6), ink, 5.5)


# ---- Tokens ----

func _five() -> void:
	var held: Array = _state.stock
	var fate := Wheel.read(held)
	var title: String = Wheel.title(fate) if fate.kind else "命格：同一种攒满十枚就定下来"
	_text(title, _left, 172, 40, LOSS if fate.kind == Wheel.CLASH else PAPER, 0.0, true, _right - _left)
	if fate.kind:
		_text(Wheel.effect(fate), _right, 170, 32, BRASS, 1.0, false, _right - _left - (280.0 if Say.code == "zh" else _wide(title, 40, true) + 40), 72)
	var stats := Wheel.stats_of(held)
	var wide := (_right - _left - 4 * 16.0) / 5.0
	var shopping: bool = _state.shopping
	for i in 5:
		var box := Rect2(_left + i * (wide + 16), 196, wide, _low - 124 - 18 - 196)
		var tint: Color = _yard.TINT[i].lerp(PAPER, 0.18)
		var leads: bool = i == fate.lead or i == fate.second or fate.kind == Wheel.WHOLE
		_plate(box, PLATE.lerp(tint, 0.12) if leads else PLATE, tint if leads else HAIR)
		var x := box.get_center().x
		var y := box.position.y
		_text(Wheel.GLYPHS[i], box.position.x + 20, y + 70, 62, tint, 0.0, true)
		_text(str(held[i]), box.end.x - 20, y + 68, 58, PAPER.lerp(BRASS, _yard._beat("stock%d" % i)) if held[i] else FADED, 1.0)
		if far():
			_text(Say.word(Wheel.GLYPHS[i]), box.position.x + 90, y + 62, 32, tint, 0.0, false, wide - 118 - _wide(str(held[i]), 58))
		_text("%s %s" % [Say.of(Wheel.SHORT[i]), Wheel.amount(i, stats)], x, y + 110, 32, tint, 0.5, false, _room(wide - 24))
		if not shopping:
			_lines(Wheel.gift(i), box.position.x + 20, y + 170, SMALL, PAPER, wide - 36, 0.0, 90)
			_lines(Say.put("命中%s", Wheel.TOUCHES[i]), box.position.x + 20, y + 270, SMALL, FADED, wide - 36, 0.0, 100)
			_text(Say.put("生%s  克%s", [Wheel.GLYPHS[Wheel.FEEDS[i]], Wheel.GLYPHS[Wheel.BEATS[i]]]), box.position.x + 20, y + (410 if far() else 380), 34, tint, 0.0, false, wide - 36, 84)
			continue
		var high := minf(KEY, (box.size.y - 130 - 24) / 3.0)
		var half := (wide - 36) * 0.5
		var some: bool = held[i] > 0
		var row := func(k: int) -> float: return y + 126 + k * (high + 9)
		_button("sell%d" % i, Rect2(box.position.x + 14, row.call(0), half, high), Say.put("卖 %d", _state.prices[i]), false, some, 34)
		_button("all%d" % i, Rect2(box.position.x + 22 + half, row.call(0), half, high), "全卖", false, some, 34)
		_button("turn%d" % i, Rect2(box.position.x + 14, row.call(1), wide - 28, high), Say.put("化%s  %d 文", [Wheel.GLYPHS[Wheel.FEEDS[i]], _state.turn_price]), false, some and _state.wallet >= _state.turn_price, 34)
		var called: bool = _state.called == i
		_button("call%d" % i, Rect2(box.position.x + 14, row.call(2), wide - 28, high), "已引来" if called else Say.put("引敌  %d 文", _state.call_price), called, called or _state.called < 0 and _state.wallet >= _state.call_price, 34)


# ---- Items and values ----

func _gear() -> void:
	var half := (_right - _left) * 0.46
	_text(Say.put("已有道具  %d 种", _state.owned.size()), _left, 172, 36, PAPER, 0.0, true, half)
	var top := 190.0
	var room := _low - 124 - 18 - top
	var side := KEY
	while side > 64.0 and floori((half + 10) / (side + 10)) * floori((room + 10) / (side + 10)) < _state.owned.size():
		side -= 4.0
	var many := floori((half + 10) / (side + 10))
	for i in _state.owned.size():
		var item: Dictionary = _state.owned[i]
		var tier: Dictionary = _yard.TIERS[clampi(item.tier, 0, 3)]
		var box := Rect2(_left + (i % many) * (side + 10), top + (i / many) * (side + 10), side, side)
		_boxes["item%d" % i] = box
		_plate(box, tier.base, PAPER if i == _item else tier.edge, 10, 4.0 if i == _item else 2.0)
		_text(item.glyph, box.get_center().x, box.get_center().y + side * 0.2, roundi(side * 0.58), tier.tone, 0.5, true)
		if item.count > 1:
			_text(str(item.count), box.end.x - 8, box.end.y - 8, SMALL, PAPER, 1.0)
	if _state.owned.is_empty():
		_text("还没有道具", _left, 250, 34, FADED)
	var x := _left + half + 40
	var column := (_right - x - 30) * 0.5
	_text("机甲属性", x, 172, 36, PAPER, 0.0, true)
	var rows: Array = _state.sheet
	var per := ceili(rows.size() / 2.0)
	var pitch := room / per
	for i in rows.size():
		var row: Dictionary = rows[i]
		var at := Vector2(x + (i / per) * (column + 30), top + (i % per) * pitch)
		if i % per % 2 == 0:
			draw_rect(Rect2(at, Vector2(column, pitch)), PLATE)
		var plain: bool = _yard._is_zero(row.value)
		_text(row.name, at.x + 12, at.y + pitch * 0.5 + 11, SMALL, FADED, 0.0, false, _room(column - 40 - _wide(row.value, 32)), pitch)
		_text(row.value, at.x + column - 12, at.y + pitch * 0.5 + 12, 32, Color("7d8882") if plain else PAPER if row.good else LOSS, 1.0)


# ---- What this round brings ----

func _brief() -> void:
	var data: Dictionary = Intel.page(maxi(1, _state.round))
	var middle := Vector2(_left + 220, 430)
	draw_circle(middle, 190, PLATE, true, -1, true)
	for r: float in [190.0, 172.0]:
		draw_circle(middle, r, Color(BRASS, 0.7), false, 2.5, true)
	_text(data.glyph, middle.x, middle.y + 78, 216, PAPER, 0.5, true)
	_text(data.threat, middle.x, middle.y + 250, 36, BRASS, 0.5, true, 430, 90)
	var x := _left + 470
	_text(data.title, x, 206, 60, PAPER, 0.0, true, _right - x)
	for i in 3:
		var y := 290.0 + i * 150
		_text(["敌情", "应对", "要诀"][i], x, y, 34, [LOSS, JADE, BRASS][i], 0.0, true)
		_lines([data.tell, data.tactic, data.secondary][i], x, y + 52, 38, PAPER, _right - x, 0.0, 96)


func _act(key: String) -> void:
	if LEAVES.has(key):
		_leaf = key
		return
	var i := int(key.right(1))
	match key.rstrip("0123456789"):
		"go": _yard._close()
		"reroll": _yard._reroll()
		"buy": _yard._buy(i)
		"lock": _yard._lock(i)
		"sell": _yard._sell(i, false)
		"all": _yard._sell(i, true)
		"turn": _yard._turn_over(i)
		"call": _yard._call_in(i)
		"item": _item = int(key.trim_prefix("item"))
