extends Node3D
## The taiji core in the centre of the board: enemies strike it, collected elements feed it.
## It has no collision and stays almost flat, because pilots walk over it at y = 0.

signal struck(amount: int, left: int)
signal fallen()
signal grown(level: int)

const RADIUS := 1.7
const START_HEALTH := 60
const LEVEL_HEALTH := 15
const FIRST_QI := 8
const QI_STEP := 6
const DANGER := 1.0 / 3.0

const STRIKE_TIME := 0.42
const RISE_TIME := 1.1
const BREAK_TIME := 0.9
const SHARDS := 13
const BASE := -0.24
# Inner radius, outer radius, height. The inlay lies below the shadows of the units (0.026) and
# the rim below the dash warnings (0.076), so both stay visible on the core.
const TIERS := [[0.0, 1.3, 0.014], [1.3, 1.36, 0.05], [1.36, 1.58, 0.07], [1.58, RADIUS, 0.035]]

var hp := START_HEALTH
var max_hp := START_HEALTH
var level := 1
var qi := 0
var guard := 0.0 # Share of the damage that it does not take.
var _debt := 0.0

var _down := false
var _time := 0.0
var _strike := 0.0
var _rise := 0.0
var _wreck := 0.0
var _life := 1.0
var _color := Color("15cab2")
var _body := ShaderMaterial.new()
var _ring := ShaderMaterial.new()
var _veil := ShaderMaterial.new()
var _shell := ShaderMaterial.new()
var _curtain: MeshInstance3D
var _dome: MeshInstance3D
var _light := OmniLight3D.new()


func _init() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_light)


func _ready() -> void:
	var seeds := PackedVector2Array()
	for i in SHARDS:
		seeds.append(Vector2.from_angle(i * 2.39996) * 1.62 * sqrt((i + 0.4) / SHARDS))
	_body.shader = preload("res://keep/body.gdshader")
	_body.set_shader_parameter(&"seeds", seeds)
	_part(_disc(seeds), _body).extra_cull_margin = 0.5
	_ring.shader = preload("res://keep/ring.gdshader")
	var plane := PlaneMesh.new()
	plane.size = Vector2(5.6, 5.6)
	_part(plane, _ring).position.y = 0.004
	_veil.shader = preload("res://keep/veil.gdshader")
	var tube := CylinderMesh.new()
	tube.top_radius = 1.47
	tube.bottom_radius = 1.47
	tube.height = 1.0
	tube.cap_top = false
	tube.cap_bottom = false
	tube.rings = 1
	_curtain = _part(tube, _veil)
	_shell.shader = preload("res://keep/dome.gdshader")
	var half := SphereMesh.new()
	half.is_hemisphere = true
	half.radius = 1.9
	half.height = 1.35
	half.radial_segments = 48
	half.rings = 12
	_dome = _part(half, _shell)
	_light.position.y = 0.8
	_light.omni_range = 4.4
	_light.light_specular = 0.2
	tint(_color)
	_paint()


func begin() -> void:
	hp = START_HEALTH
	max_hp = START_HEALTH
	level = 1
	qi = 0
	guard = 0.0
	_debt = 0.0
	_down = false
	_time = 0.0
	_strike = 0.0
	_rise = 0.0
	_wreck = 0.0
	_life = 1.0
	set_process(true)
	_paint()


func next_qi() -> int:
	return FIRST_QI + QI_STEP * (level - 1)


func hurt(amount: int) -> void:
	if amount <= 0 or hp == 0:
		return
	# Guarded parts of a point add up, so that small strikes are reduced too.
	_debt += amount * (1.0 - guard)
	var loss := mini(floori(_debt + 0.0001), hp)
	_debt = maxf(0.0, _debt - loss)
	hp -= loss
	_strike = 1.0
	if hp == 0:
		# The run may pause in this very frame, so the break has to show at once.
		_wreck = 0.45
		_life = 0.0
	_paint()
	struck.emit(loss, hp)
	if hp == 0 and not _down:
		_down = true
		fallen.emit()


func repair(amount: int) -> void:
	if amount > 0 and hp > 0:
		hp = mini(max_hp, hp + amount)


func grow(amount: int) -> void:
	max_hp = maxi(1, max_hp + amount)
	hp = clampi(hp + maxi(0, amount), mini(hp, 1), max_hp)


func feed(amount: int) -> void:
	if amount <= 0 or hp == 0:
		return
	qi += amount
	while hp > 0 and qi >= next_qi():
		qi -= next_qi()
		level += 1
		max_hp += LEVEL_HEALTH
		hp += LEVEL_HEALTH
		_rise = 1.0
		grown.emit(level)


## The colour belongs to the caller and survives begin().
func tint(color: Color) -> void:
	_color = color
	for skin: ShaderMaterial in [_body, _ring, _veil, _shell]:
		skin.set_shader_parameter(&"tint", color)
	_light.light_color = color


func _process(delta: float) -> void:
	_strike = maxf(0.0, _strike - delta / STRIKE_TIME)
	if hp > 0:
		_time += delta
		_rise = maxf(0.0, _rise - delta / RISE_TIME)
		_life = move_toward(_life, float(hp) / max_hp, delta * 1.5)
	else:
		_wreck = minf(1.0, _wreck + delta / BREAK_TIME)
		if _wreck == 1.0 and _strike == 0.0:
			set_process(false)
	_paint()


func _paint() -> void:
	if not is_node_ready():
		return
	var alive := hp > 0
	var share := float(hp) / max_hp
	var wound := 0.0
	if share < DANGER:
		wound = 1.0 - 0.5 * share / DANGER
	var beat := 0.5 + 0.5 * sin(_time * 7.0)
	var surge := sin(PI * sqrt(1.0 - _rise)) if _rise > 0.0 else 0.0
	_body.set_shader_parameter(&"elapsed", _time)
	_body.set_shader_parameter(&"strike", _strike)
	_body.set_shader_parameter(&"wound", wound)
	_body.set_shader_parameter(&"wreck", 1.0 - (1.0 - _wreck) * (1.0 - _wreck))
	_body.set_shader_parameter(&"surge", surge)
	_ring.set_shader_parameter(&"elapsed", _time)
	_ring.set_shader_parameter(&"strike", _strike)
	_ring.set_shader_parameter(&"wound", wound)
	_ring.set_shader_parameter(&"life", _life)
	_ring.set_shader_parameter(&"rise", 1.0 - _rise)
	_curtain.visible = alive
	if alive:
		var tall := 0.42 + 2.0 * surge - 0.12 * wound * beat
		_curtain.scale.y = tall
		_curtain.position.y = 0.07 + tall * 0.5
		_veil.set_shader_parameter(&"elapsed", _time)
		_veil.set_shader_parameter(&"wound", wound)
		_veil.set_shader_parameter(&"power", 0.5 + 0.25 * surge)
	_dome.visible = alive and _strike > 0.0
	if _dome.visible:
		_shell.set_shader_parameter(&"strike", _strike)
	_light.visible = alive
	_light.light_energy = 0.7 + 1.0 * surge + 0.8 * _strike - 0.45 * wound * beat


func _part(mesh: Mesh, skin: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = skin
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)
	return piece


## One surface, already cut along the lines where it will break. UV2 holds the centre of each
## shard, so the shader can move the pieces apart without a node per piece.
func _disc(seeds: PackedVector2Array) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for own in seeds:
		tool.set_uv2(own)
		var cell := _circle(RADIUS)
		for other in seeds:
			if other != own:
				var out := (other - own).normalized() * 4.0
				var mid := (own + other) * 0.5
				var side := out.orthogonal()
				cell = Geometry2D.intersect_polygons(cell,
					PackedVector2Array([mid + side, mid + side - out, mid - side - out, mid - side]))[0]
		for tier: Array in TIERS:
			for area in Geometry2D.intersect_polygons(cell, _circle(tier[1])):
				if tier[0] == 0.0:
					_slab(tool, area, tier[2])
					continue
				for part in Geometry2D.clip_polygons(area, _circle(tier[0])):
					_slab(tool, part, tier[2])
	return tool.commit()


func _circle(radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 96:
		points.append(Vector2.from_angle(i * TAU / 96) * radius)
	return points


func _slab(tool: SurfaceTool, area: PackedVector2Array, top: float) -> void:
	var points := Geometry2D.triangulate_polygon(area)
	for i in range(0, points.size(), 3):
		_face(tool, area[points[i]], area[points[i + 1]], area[points[i + 2]], top)
	var turn := 1.0 if Geometry2D.is_polygon_clockwise(area) else -1.0
	for i in area.size():
		var a := area[i]
		var b := area[(i + 1) % area.size()]
		var out := (b - a).orthogonal().normalized() * turn
		tool.set_normal(Vector3(out.x, 0, out.y))
		var loop := [Vector3(a.x, top, a.y), Vector3(b.x, top, b.y), Vector3(b.x, BASE, b.y), Vector3(a.x, BASE, a.y)]
		for corner: int in ([0, 1, 2, 0, 2, 3] if turn > 0.0 else [0, 2, 1, 0, 3, 2]):
			tool.add_vertex(loop[corner])


func _face(tool: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, top: float) -> void:
	if (b - a).cross(c - a) < 0.0:
		var swap := b
		b = c
		c = swap
	tool.set_normal(Vector3.UP)
	for p in [a, b, c]:
		tool.add_vertex(Vector3(p.x, top, p.y))
