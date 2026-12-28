extends RefCounted
## What the player holds, drawn like tiles at the lower edge: the tail with its end on the right, and an empty square for
## what is still missing. Everything that lies outside of the picture and is waited for gets a badge at its edge.

const Letters := preload("res://trial/train/letters.gd")
const BIG := 104.0
const SMALL := 58.0
const NIGHT := Color("0a1314")
const LINE := Color("c8674c")


static func paint(page: Control, box: Rect2, rules: Node3D) -> void:
	var whole: bool = not rules.merged.is_empty() # Three of a kind, for a moment before they are gone.
	var cars: Array = rules.tail + rules.merged
	var last: String = cars[-1].kind if cars else ""
	var need: int = cars.size() - rules.tail.size() if whole else rules._need(last) if last else 3
	var same := 0
	while same < cars.size() and same < (need if whole else need - 1) and cars[cars.size() - 1 - same].kind == last:
		same += 1
	var before := mini(cars.size() - same, 6)
	var wide := before * (SMALL + 6.0) + (10.0 if before else 0.0) + need * (BIG + 8.0)
	var at := Vector2(box.get_center().x - wide * 0.5, box.end.y - BIG)
	page.draw_rect(Rect2(at - Vector2(14, 12), Vector2(wide + 20, BIG + 24)), Color(NIGHT, 0.72))
	var delta: float = page.get_process_delta_time()
	var flying: Array = []
	for i in before:
		var car: Object = cars[cars.size() - same - before + i]
		_seat(page, car, Rect2(at + Vector2(0, BIG - SMALL), Vector2.ONE * SMALL), 0.75, delta, flying)
		at.x += SMALL + 6.0
	at.x += 10.0 if before else 0.0
	var beat := 0.5 + 0.5 * sin(rules.app.run.clock * 6.0)
	for i in need:
		var tile := Rect2(at, Vector2.ONE * BIG)
		at.x += BIG + 8.0
		var next := i == same and same == need - 1 # Only this one is missing.
		if i < same:
			var car: Object = cars[cars.size() - same + i]
			if car.fly < 1.0:
				page.square(tile, Color(NIGHT, 0.9), Color(page.GOLD, 0.9))
			_seat(page, car, tile, 1.0, delta, flying)
			if whole and cars[-1].fly >= 1.0:
				page.draw_rect(tile.grow(8.0), Color(page.GOLD, 0.9), false, 8.0)
				page.draw_rect(tile, Color(Color.WHITE, clampf(rules.merged_for * 2.4, 0.0, 0.7)))
			continue
		if next:
			page.draw_rect(tile.grow(4.0 + 5.0 * beat), Color(page.GOLD, 0.35))
		page.square(tile, Color(NIGHT, 0.9), Color(page.GOLD, 0.9) if next else Color(LINE, 0.55))
		if last:
			page.glyph(tile.get_center(), last, BIG * 0.78, Color(Letters.LOOKS[last][1], 0.30 + 0.45 * beat if next else 0.16))
	for car: Object in cars:
		if car.jolt > 0.0: # Over the squares that take its place.
			_covered(page, car)
	_loss(page, rules)
	_shelf(page, rules)
	_edges(page, rules)
	for car: Object in flying:
		_flight(page, rules, car)


## Its square in the strip. One that was covered up shrinks and gets a jolt; one that is still on its way is not there yet.
static func _seat(page: Control, car: Object, goal: Rect2, strength: float, delta: float, flying: Array) -> void:
	if car.fly < 1.0 or not car.tile.has_area():
		car.tile = goal
	if car.fly < 1.0:
		flying.append(car)
		return
	var share := 1.0 - exp(-10.0 * delta)
	car.tile = Rect2(car.tile.position.lerp(goal.position, share), car.tile.size.lerp(goal.size, share))
	if car.jolt == 0.0:
		_tile(page, car.tile, car.kind, strength)


static func _covered(page: Control, car: Object) -> void:
	var shown: Rect2 = car.tile
	shown.position.x += sin(car.jolt * 26.0) * 12.0 * car.jolt
	_tile(page, shown, car.kind, 0.75 + 0.25 * car.jolt)
	page.draw_rect(shown.grow(4.0), Color(page.BAD, car.jolt), false, 6.0)


## A bright copy on its way from the board to its square.
static func _flight(page: Control, rules: Node3D, car: Object) -> void:
	var from: Vector2 = _seen(rules, car.taken + Vector3.UP)
	var t: float = car.fly * car.fly
	var middle := from.lerp(car.tile.get_center(), t)
	var side := lerpf(74.0, car.tile.size.x, t)
	page.draw_line(from.lerp(middle, 0.45), middle, Color(Letters.LOOKS[car.kind][1], 0.75), side * 0.4)
	var box := Rect2(middle - Vector2.ONE * side * 0.5, Vector2.ONE * side)
	page.draw_rect(box.grow(9.0), Color(page.GOLD, 0.55))
	_tile(page, box, car.kind, 1.0)


## What a hit has just taken, red, and how long the scattered ones still lie there.
static func _loss(page: Control, rules: Node3D) -> void:
	var left: float = rules.lost_for / 0.6
	for car: Object in rules.lost:
		if car.tile.has_area():
			var box: Rect2 = car.tile
			box.position += Vector2(sin(left * 30.0) * 8.0, (1.0 - left) * 26.0)
			page.draw_rect(box.grow(5.0), Color(page.BAD, 0.9 * left))
			page.glyph(box.get_center(), car.kind, box.size.x * 0.84, Color(Color.WHITE, left))
	for car: Object in rules.lying:
		if car.spilt and car.age >= 0.0:
			var spot := _seen(rules, car.spot + Vector3(0, 1.9, 0))
			page.outlined(Rect2(spot - Vector2(40, 30), Vector2(80, 60)), str(ceili(car.left)), 44, page.BAD if car.left < 2.0 else page.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	if rules.greats.is_empty() and rules.tail.size() <= 1: # Nearly nothing left.
		var beat := 0.5 + 0.5 * sin(rules.app.run.clock * 7.0)
		page.draw_rect(Rect2(Vector2.ZERO, page.size), Color(page.BAD, 0.25 + 0.45 * beat), false, 44.0)


static func _seen(rules: Node3D, spot: Vector3) -> Vector2:
	return rules.app.pilot.get_node("Camera").unproject_position(spot)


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
		if rules.broke == kind:
			page.draw_rect(box.grow(6.0), Color(page.BAD, 0.9 * rules.lost_for / 0.6))
		page.glyph(box.get_center(), Letters.GREAT[kind], 52, Color(Letters.LOOKS[kind][1], 1.0 if level else 0.16))
		for k in level:
			page.draw_circle(Vector2(box.get_center().x + (k - (level - 1) * 0.5) * 18.0, box.end.y + 12), 6.0, page.GOLD)
		i += 1


## The nearest one that is waited for, when it is outside of the picture.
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
	var here: Vector3 = rules.app.pilot.global_position
	var goal := Vector3.INF
	for spot: Vector3 in spots:
		if not camera.is_position_behind(spot) and Rect2(Vector2.ZERO, page.size).grow(-20).has_point(_seen(rules, spot + Vector3.UP)):
			return # One of them is in the picture.
		if spot.distance_to(here) < goal.distance_to(here):
			goal = spot
	if not goal.is_finite():
		return
	var way := Vector2(goal.x - here.x, goal.z - here.z) if camera.is_position_behind(goal) else _seen(rules, goal + Vector3.UP) - page.size * 0.5
	var place := edge_place(page.size, way, page.Touch.edges())
	var dir := way.normalized()
	page.draw_circle(place, 40, Color(NIGHT, 0.85))
	page.draw_arc(place, 40, 0, TAU, 40, page.GOLD, 4.0, true)
	page.glyph(place, want, 50, Letters.LOOKS[want][1])
	page.draw_colored_polygon(PackedVector2Array([place + dir * 66, place + dir * 46 + dir.orthogonal() * 16, place + dir * 46 - dir.orthogonal() * 16]), page.GOLD)


## Where on the edge of the picture something lies in the direction `way`: as near to it as strip, radar, clock, shelf and pause allow.
static func edge_place(size: Vector2, way: Vector2, notch := Vector4.ZERO) -> Vector2:
	var frame := Rect2(Vector2(notch.x, notch.y), size - Vector2(notch.x + notch.z, notch.y + notch.w)).grow(-70.0)
	var half := frame.size * 0.5
	var share := minf(half.x / maxf(absf(way.x), 0.001), half.y / maxf(absf(way.y), 0.001))
	var ideal := frame.get_center() + way * share
	var taken := kept_free(size, notch)
	var best := ideal
	var least := INF
	var steps := ceili((frame.size.x + frame.size.y) * 2.0 / 20.0)
	for i in steps + 1:
		var spot := ideal
		if i: # Once around the frame.
			var along := (frame.size.x + frame.size.y) * 2.0 * i / steps
			if along < frame.size.x:
				spot = frame.position + Vector2(along, 0)
			elif along < frame.size.x + frame.size.y:
				spot = frame.position + Vector2(frame.size.x, along - frame.size.x)
			elif along < frame.size.x * 2.0 + frame.size.y:
				spot = frame.end - Vector2(along - frame.size.x - frame.size.y, 0)
			else:
				spot = Vector2(frame.position.x, frame.end.y - (along - frame.size.x * 2.0 - frame.size.y))
		if spot.distance_to(ideal) < least and not taken.any(func(box: Rect2) -> bool: return box.grow(68.0).has_point(spot)):
			least = spot.distance_to(ideal)
			best = spot
	return best


## Strip, radar, clock, shelf and pause.
static func kept_free(size: Vector2, notch := Vector4.ZERO) -> Array[Rect2]:
	return [Rect2(size.x * 0.5 - 390, size.y - notch.w - 130, 780, 130), Rect2(size.x - notch.z - 235, size.y - notch.w - 255, 235, 255),
		Rect2(size.x * 0.5 - 150, 16, 300, 66), Rect2(notch.x + 24, 22, 370, 84), Rect2(size.x - notch.z - 126, 20, 104, 104)]
