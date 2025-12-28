extends RefCounted
## What the player holds, drawn like tiles at the lower edge: the tail with its end on the right, and an empty square for
## what is still missing. Everything that lies outside of the picture and is waited for gets a badge at its edge.

const Letters := preload("res://trial/train/letters.gd")
const BIG := 104.0
const SMALL := 58.0
const NIGHT := Color("0a1314")
const LINE := Color("c8674c")


static func paint(page: Control, box: Rect2, rules: Node3D) -> void:
	var tail: Array = rules.tail
	var last: String = tail[-1].kind if tail else ""
	var need: int = rules._need(last) if last else 3
	var same := 0
	while same < tail.size() and same < need - 1 and tail[tail.size() - 1 - same].kind == last:
		same += 1
	var before := mini(tail.size() - same, 6)
	var wide := before * (SMALL + 6.0) + (10.0 if before else 0.0) + need * (BIG + 8.0)
	var at := Vector2(box.get_center().x - wide * 0.5, box.end.y - BIG)
	page.draw_rect(Rect2(at - Vector2(14, 12), Vector2(wide + 20, BIG + 24)), Color(NIGHT, 0.72))
	for i in before:
		var car: Object = tail[tail.size() - same - before + i]
		_tile(page, Rect2(at + Vector2(0, BIG - SMALL), Vector2.ONE * SMALL), car.kind, 0.75)
		at.x += SMALL + 6.0
	at.x += 10.0 if before else 0.0
	var beat := 0.5 + 0.5 * sin(rules.app.run.clock * 6.0)
	for i in need:
		var tile := Rect2(at, Vector2.ONE * BIG)
		at.x += BIG + 8.0
		if i < same:
			_tile(page, tile, last, 1.0)
			continue
		var next := i == same and same == need - 1 # Only this one is missing.
		if next:
			page.draw_rect(tile.grow(4.0 + 5.0 * beat), Color(page.GOLD, 0.35))
		page.square(tile, Color(NIGHT, 0.9), Color(page.GOLD, 0.9) if next else Color(LINE, 0.55))
		if last:
			page.glyph(tile.get_center(), last, BIG * 0.78, Color(Letters.LOOKS[last][1], 0.30 + 0.45 * beat if next else 0.16))
	_shelf(page, rules)
	_edges(page, rules)


static func _tile(page: Control, box: Rect2, kind: String, strength: float) -> void:
	page.draw_rect(box, Color(Color("f3e8cd"), strength))
	page.draw_rect(box, Color(Letters.LOOKS[kind][0], strength), false, 5.0)
	page.glyph(box.get_center(), kind, box.size.x * 0.84, Color(page.INKS[kind], strength))


## The five great ones in the upper corner: which are there, how strong, which are still missing.
static func _shelf(page: Control, rules: Node3D) -> void:
	var left: float = page.Touch.edges().x + 24.0
	var i := 0
	for kind: String in Letters.GREAT:
		var box := Rect2(left + i * 74.0, 22, 66, 66)
		var level: int = rules._level(kind)
		page.draw_rect(box, Color(NIGHT, 0.75))
		page.draw_rect(box, Color(Letters.LOOKS[kind][1], 0.9 if level else 0.18), false, 2.0)
		page.glyph(box.get_center(), Letters.GREAT[kind], 52, Color(Letters.LOOKS[kind][1], 1.0 if level else 0.16))
		for k in level:
			page.draw_circle(Vector2(box.get_center().x + (k - (level - 1) * 0.5) * 18.0, box.end.y + 12), 6.0, page.GOLD)
		i += 1


static func _edges(page: Control, rules: Node3D) -> void:
	var want: String = rules.wanted()
	if want == "":
		return
	var spots: Array = rules.lying.filter(func(car: Object) -> bool: return car.kind == want).map(func(car: Object) -> Vector3: return car.spot)
	if spots.is_empty():
		for body: Node3D in rules.carriers:
			if rules.carriers[body] == want and body.alive:
				spots.append(body.global_position)
	var camera: Camera3D = rules.app.pilot.get_node("Camera")
	var frame := Rect2(Vector2.ZERO, page.size).grow_individual(-90, -170, -90, -190)
	for spot: Vector3 in spots:
		var at := camera.unproject_position(spot + Vector3.UP)
		if Rect2(Vector2.ZERO, page.size).grow(-20).has_point(at) and not camera.is_position_behind(spot):
			continue
		var middle: Vector2 = page.size * 0.5
		var way := at - middle
		if camera.is_position_behind(spot):
			way = -way
		var share := minf(frame.size.x * 0.5 / maxf(absf(way.x), 1.0), frame.size.y * 0.5 / maxf(absf(way.y), 1.0))
		var place := frame.get_center() + way * share
		var dir := way.normalized()
		page.draw_circle(place, 40, Color(NIGHT, 0.8))
		page.draw_arc(place, 40, 0, TAU, 40, page.GOLD, 4.0, true)
		page.glyph(place, want, 50, Letters.LOOKS[want][1])
		page.draw_colored_polygon(PackedVector2Array([place + dir * 66, place + dir * 46 + dir.orthogonal() * 16, place + dir * 46 - dir.orthogonal() * 16]), page.GOLD)
