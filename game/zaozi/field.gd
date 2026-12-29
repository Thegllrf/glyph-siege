extends Node3D
## The picture of a fight: two boards that face each other, a core behind each. It only plays back what
## fight.gd has already decided. One plain chassis for all, the character on it is what counts.

signal cue(id: String)
signal number(at: Vector3, text: String, color: Color, big: bool)

const Words := preload("res://zaozi/words.gd")
const Board := preload("res://zaozi/board.gd")
const Fight := preload("res://zaozi/fight.gd")
const Core := preload("res://keep/core.gd")
const Say := preload("res://tongue/say.gd")
const SERIF := preload("res://fonts/serif.otf") # The bare font: a solid text needs outlines only.
const PITCH := Vector2(1.78, 3.0) # From cell to cell.
const FRONT := 2.1 # The middle to the first column.
const CORE := 12.8
const LEAN := -0.42 # The characters lean back, towards the camera.
const LEAD := 3.0 # A shot leaves this many ticks before it hits.
const SHOTS := 48
const OURS := Color("66f2cd")
const THEIRS := Color("ff5a44")
const HELD := {"stun": "呆", "root": "困", "jail": "囚"}

var cores: Array[Node3D] = []
var clock := 0.0 # In ticks, like the fight.
var _events: Array = []
var _sent := 0 # Events whose shot has left.
var _done := 0
var _machines := [[], []] # Per side and unit: {node, body, sign, kick, home, light} or {} for a single piece.
var _shots: Array[Dictionary] = []
var _free: Array[MeshInstance3D] = []
var _skins := {}
var _guests := Node3D.new()
var _camera := Camera3D.new()
var _last_hp := [0, 0]
var _joining := 0.0
var _parts: Array[Dictionary] = [] # Pieces that fly together at the start.


func _ready() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("0b1517")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("b9cdd0")
	environment.ambient_light_energy = 0.55
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -28, 0)
	sun.light_energy = 1.25
	sun.light_color = Color("fff0d8")
	add_child(sun)
	_camera.fov = 34
	_camera.position = Vector3(0, 24.0, 16.4)
	add_child(_camera)
	_camera.look_at(Vector3(0, 0, 0.35))
	add_child(_guests)
	_lay_ground()
	for s in 2:
		var core := Core.new()
		core.position = Vector3(CORE * (-1 if s == 0 else 1), 0.02, 0)
		add_child(core)
		core.scale = Vector3.ONE * 0.86
		core.tint(OURS if s == 0 else THEIRS)
		cores.append(core)
	var ball := SphereMesh.new()
	ball.radius = 0.2
	ball.height = 0.4
	ball.radial_segments = 12
	ball.rings = 6
	for i in SHOTS:
		var shot := MeshInstance3D.new()
		shot.mesh = ball
		shot.hide()
		add_child(shot)
		_free.append(shot)


## Dark slate with the lines of an exercise book, one sheet per side.
func _lay_ground() -> void:
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(60, 40)
	_add(floor_mesh, _plain(Color("101c1f")), Vector3(0, -0.06, 0), self)
	var sheet := BoxMesh.new()
	sheet.size = Vector3(PITCH.x * Board.WIDTH + 0.3, 0.06, PITCH.y * Board.HEIGHT + 0.3)
	var long := BoxMesh.new()
	long.size = Vector3(PITCH.x * Board.WIDTH, 0.02, 0.05)
	var short := BoxMesh.new()
	short.size = Vector3(0.05, 0.02, PITCH.y * Board.HEIGHT)
	var dash := BoxMesh.new()
	dash.size = Vector3(PITCH.x * Board.WIDTH, 0.014, 0.018)
	var rung := BoxMesh.new()
	rung.size = Vector3(0.018, 0.014, PITCH.y * Board.HEIGHT)
	for s in 2:
		var side := -1.0 if s == 0 else 1.0
		var middle := side * (FRONT + PITCH.x * (Board.WIDTH - 1) * 0.5)
		_add(sheet, _plain(Color("1c2b2d")), Vector3(middle, -0.03, 0), self)
		var line := _plain(Color("5f8f86") if s == 0 else Color("a05a4c"))
		var faint := _plain(Color("33504c") if s == 0 else Color("573630"))
		for y in Board.HEIGHT + 1:
			_add(long, line, Vector3(middle, 0.01, (y - Board.HEIGHT * 0.5) * PITCH.y), self)
			if y < Board.HEIGHT:
				_add(dash, faint, Vector3(middle, 0.006, (y + 0.5 - Board.HEIGHT * 0.5) * PITCH.y), self)
		for x in Board.WIDTH + 1:
			_add(short, line, Vector3(middle + (x - Board.WIDTH * 0.5) * PITCH.x, 0.01, 0), self)
			if x < Board.WIDTH:
				_add(rung, faint, Vector3(middle + (x + 0.5 - Board.WIDTH * 0.5) * PITCH.x, 0.006, 0), self)


func _add(mesh: Mesh, skin: Material, at: Vector3, parent: Node3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = skin
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


## One material per colour and glow, shared by everything that looks like this.
func _plain(color: Color, glow := 0.0) -> StandardMaterial3D:
	var key := color.to_html() + str(glow)
	if not _skins.has(key):
		var skin := StandardMaterial3D.new()
		skin.albedo_color = color
		skin.roughness = 0.6
		if glow > 0.0:
			skin.emission_enabled = true
			skin.emission = color
			skin.emission_energy_multiplier = glow
		_skins[key] = skin
	return _skins[key]


## The place of a cell. The other board is no mirror of ours: left stays left, or its characters would be wrong.
static func spot(s: int, cell: int) -> Vector3:
	var middle := (FRONT + PITCH.x * (Board.WIDTH - 1) * 0.5) * (-1 if s == 0 else 1)
	var place := Vector2(cell % Board.WIDTH, cell / Board.WIDTH) - Vector2(Board.WIDTH - 1, Board.HEIGHT - 1) * 0.5
	return Vector3(middle + place.x * PITCH.x, 0, place.y * PITCH.y)


## Sets up both sides at the beginning of a fight.
func open(result: Dictionary) -> void:
	for old in _guests.get_children():
		old.queue_free()
	settle()
	_parts.clear()
	_events = result.events
	_sent = 0
	_done = 0
	clock = 0.0
	_joining = 0.0
	for s in 2:
		var list := []
		for unit: Dictionary in result.sides[s].units:
			list.append(_build(s, unit))
		_machines[s] = list
		cores[s].begin()
		cores[s].max_hp = result.sides[s].health
		cores[s].hp = result.sides[s].health
		_last_hp[s] = result.sides[s].health
	show()
	_camera.make_current()


func _solid(text: String, high: float, color: Color, glow: float) -> MeshInstance3D:
	var mesh := TextMesh.new()
	mesh.font = SERIF
	mesh.text = text
	mesh.font_size = 48
	mesh.pixel_size = high / 48.0
	mesh.depth = high * 0.16
	mesh.curve_step = 3.0
	var solid := MeshInstance3D.new()
	solid.mesh = mesh
	solid.material_override = _plain(color, glow)
	solid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return solid


func _build(s: int, unit: Dictionary) -> Dictionary:
	var middle := Vector3.ZERO
	for cell: int in unit.cells:
		middle += spot(s, cell) / unit.cells.size()
	if unit.cells.size() == 3:
		# Between the two that share a row, or it would cover what stands beside the third.
		var last: bool = unit.cells[1] / Board.WIDTH == unit.cells[2] / Board.WIDTH
		var pair := (spot(s, unit.cells[1]) + spot(s, unit.cells[2 if last else 0])) * 0.5
		middle = Vector3(pair.x, 0, maxf(middle.z, pair.z))
	var color := Words.color(unit.element)
	if unit.word == "":
		# A piece alone lies flat, at the back of its cell: what stands in front would cover the middle.
		var flat := _solid(unit.piece, 1.0, color.darkened(0.45), 0.0)
		flat.rotation.x = -PI * 0.5
		flat.position = middle + Vector3(0, 0.1, -0.7)
		_guests.add_child(flat)
		return {}
	# No larger, or it would cover the characters around it.
	var high: float = [0.0, 1.8, 2.05, 2.5][unit.cells.size()]
	var node := Node3D.new()
	node.position = middle
	_guests.add_child(node)
	var trim := _plain(OURS if s == 0 else THEIRS, 0.9)
	var wide := high * 0.72
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var hull := _add(box, _plain(Color("2b3a40")), Vector3(0, 0.3, 0), node)
	hull.scale = Vector3(wide, 0.26, 0.95)
	for side: float in [-1.0, 1.0]:
		var track := _add(box, _plain(Color("161e22")), Vector3(side * wide * 0.56, 0.2, 0), node)
		track.scale = Vector3(0.24, 0.4, 1.15)
		var strip := _add(box, trim, Vector3(side * wide * 0.56, 0.42, 0), node)
		strip.scale = Vector3(0.08, 0.05, 0.9)
	var body := Node3D.new()
	body.position = Vector3(0, 0.5, 0.05)
	body.rotation.x = LEAN
	node.add_child(body)
	var spine := _add(box, _plain(Color("2b3a40")), Vector3(0, high * 0.4, -high * 0.14), body)
	spine.scale = Vector3(wide * 0.34, high * 0.8, 0.16)
	var written := _solid(unit.word, high, color, 0.18)
	written.position = Vector3(0, high * 0.5, 0)
	body.add_child(written)
	# The pieces come from their own cells and become the character.
	if unit.piece.length() > 1:
		body.hide()
		for k: int in unit.piece.length():
			var cell: int = unit.cells[mini(k, unit.cells.size() - 1)]
			var part := _solid(unit.piece[k], 1.1, color, 0.18)
			part.rotation.x = LEAN
			_guests.add_child(part)
			var above := 1.6 if unit.cells.size() == 1 and k == 1 else 0.6
			_parts.append({"node": part, "from": spot(s, cell) + Vector3(0, above, 0), "to": middle + Vector3(0, 0.5 + high * 0.45, 0), "body": body})
	return {"node": node, "body": body, "word": written, "kick": 0.0, "home": middle, "high": high, "color": color, "held": 0.0, "mark": null}


## Lets the pieces fly together. True when they are done and the fight may begin.
func assemble(delta: float) -> bool:
	if _parts.is_empty():
		return true
	_joining += delta
	var way := clampf((_joining - 0.35) / 0.4, 0.0, 1.0)
	for part in _parts:
		part.node.position = part.from.lerp(part.to, ease(way, 2.4))
		part.node.scale = Vector3.ONE * lerpf(1.0, 0.75, way)
	if way >= 1.0:
		for part in _parts:
			part.node.queue_free()
			part.body.show()
		_parts.clear()
		for list: Array in _machines:
			for machine: Dictionary in list:
				if machine:
					machine.kick = 1.0
		cue.emit("evolve")
		return true
	return false


## Plays on by some ticks. True when everything has happened.
func advance(ticks: float, delta: float) -> bool:
	clock += ticks
	while _sent < _events.size() and _events[_sent].t <= clock + LEAD:
		_launch(_events[_sent])
		_sent += 1
	while _done < _events.size() and _events[_done].t <= clock:
		_happen(_events[_done])
		_done += 1
	_animate(ticks, delta)
	return _done >= _events.size()


## The state of both cores after the last event that has happened: {hp, shield}.
func state() -> Dictionary:
	for i in range(_done - 1, -1, -1):
		if _events[i].has("hp"):
			return _events[i]
	return {}


## Straight to the end, without the picture of what is left out.
func skip() -> void:
	assemble(99.0)
	settle()
	_sent = _events.size()
	_done = _events.size()
	if _events:
		clock = _events.back().t
		_follow_cores(state())


## Nothing is in the air any more.
func settle() -> void:
	for shot in _shots:
		_put_away(shot)
	_shots.clear()


func _machine(event: Dictionary) -> Dictionary:
	return _machines[event.side][event.unit] if event.unit >= 0 else {}


func _launch(event: Dictionary) -> void:
	var machine := _machine(event)
	if not machine:
		return
	match event.kind:
		"act":
			machine.kick = 1.0
		"hit", "miss", "burn", "stun", "root", "jail":
			if _free.is_empty():
				return
			var goal: Vector3 = cores[1 - event.side].position + Vector3(0, 0.8, 0)
			if event.has("target"):
				goal = _machines[1 - event.side][event.target].home + Vector3(0, 1.0, 0)
			var shot: MeshInstance3D = _free.pop_back()
			var heavy: bool = event.kind == "hit" and event.amount >= 14
			shot.material_override = _plain(Color("ff8a3c") if event.kind == "burn" else machine.color, 2.0)
			shot.scale = Vector3.ONE * (1.7 if heavy else 1.0)
			shot.show()
			var start: Vector3 = machine.home + Vector3(0, 0.5 + machine.high * 0.5, 0)
			_shots.append({"node": shot, "from": start, "to": goal, "age": 0.0, "arc": 2.6 if event.kind == "burn" or heavy else 1.0})
			shot.position = start


func _put_away(shot: Dictionary) -> void:
	shot.node.hide()
	_free.append(shot.node)


func _happen(event: Dictionary) -> void:
	var side: int = event.side
	var ours := cores[side].position + Vector3(0, 1.2, 0)
	var theirs := cores[1 - side].position + Vector3(0, 1.2, 0)
	var machine := _machine(event)
	match event.kind:
		"hit":
			number.emit(theirs, str(event.amount), Words.color(_element(machine)), event.amount >= 14)
			cue.emit("cannon" if event.amount >= 14 else "thrust")
		"thorns":
			number.emit(theirs, Say.put("还 %d", event.amount), Color("8ad8ff"), false)
		"miss":
			number.emit(theirs, Say.of("闪开"), Color.WHITE, false)
		"scorch":
			number.emit(theirs, Say.put("烧 %d", event.amount), Color("ff8a3c"), false)
		"heal":
			number.emit(ours, "+%d" % event.amount, Color("7dff9a"), false)
		"shield":
			number.emit(ours, Say.put("盾 %d", event.amount), Color("f0c88a"), false)
		"ward":
			number.emit(ours, Say.of("仙人护命"), Color.WHITE, true)
			cue.emit("core_low")
		"storm":
			for core in cores:
				number.emit(core.position + Vector3(0, 1.2, 0), Say.put("失衡 %d", event.amount), Color("d8a0ff"), false)
			cue.emit("core_hit")
		"stun", "root", "jail":
			var other: Dictionary = _machines[1 - side][event.target]
			_free_machine(other)
			other.held = float(event.amount)
			# On the bow of the chassis: the character itself stays free.
			other.mark = _solid(HELD[event.kind], 0.8, Color.WHITE, 0.8)
			other.mark.position = Vector3(0, 0.4, 0.8)
			other.mark.rotation.x = LEAN
			other.node.add_child(other.mark)
			cue.emit("ram_clang")
		"free", "rush": # Nobody who is held is hurried, except by the light, which frees him.
			if machine:
				_free_machine(machine)
		"soak":
			for other: Dictionary in _machines[1 - side]:
				if other:
					other.kick = maxf(other.kick, 0.5)
	if event.has("hp"):
		_follow_cores(event)


func _element(machine: Dictionary) -> String:
	for element: String in Words.ELEMENTS:
		if machine and machine.color == Words.color(element):
			return element
	return "金"


func _free_machine(machine: Dictionary) -> void:
	machine.held = 0.0
	if is_instance_valid(machine.mark):
		machine.mark.queue_free()
	machine.mark = null


func _follow_cores(event: Dictionary) -> void:
	if not event.has("hp"):
		return
	for s in 2:
		var hp: int = event.hp[s]
		if hp < _last_hp[s]:
			cores[s].hurt(_last_hp[s] - hp)
		elif hp > _last_hp[s]:
			cores[s].repair(hp - _last_hp[s])
		_last_hp[s] = hp


func _animate(ticks: float, delta: float) -> void:
	for i in range(_shots.size() - 1, -1, -1):
		var shot := _shots[i]
		shot.age += ticks / LEAD
		if shot.age >= 1.0:
			_put_away(shot)
			_shots.remove_at(i)
			continue
		shot.node.position = shot.from.lerp(shot.to, shot.age) + Vector3(0, sin(shot.age * PI) * shot.arc, 0)
	for s in 2:
		for machine: Dictionary in _machines[s]:
			if not machine:
				continue
			machine.kick = maxf(0.0, machine.kick - delta * 4.0)
			var push := sin(machine.kick * PI) * 0.35 * (1 if s == 0 else -1)
			machine.node.position = machine.home + Vector3(push, 0, 0)
			machine.body.scale = Vector3.ONE * (1.0 + 0.12 * sin(machine.kick * PI))
			if machine.held > 0.0:
				machine.held -= ticks
				machine.body.position.x = sin(clock * 5.0) * 0.05


## Where a point of the field is on the screen.
func on_screen(at: Vector3) -> Vector2:
	return _camera.unproject_position(at)
