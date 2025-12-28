extends Node3D
## Draws everything that 边走边写 adds to the board, anew in every frame and from pools: what lies on the ground is one
## MultiMesh, every character a node that is used again. So nobody has to remember what must be shown or hidden.

enum { PAPER, GOAL, ARROW, CLOCK, REACH, WAVE, GROUND } # As in sheet.gdshader.
const SERIF := preload("res://fonts/serif.otf") # The bare fonts: a solid text needs outlines only.
const SANS := preload("res://fonts/sans.ttf")
const SHEETS := 160
const LEAN := -0.76 # Characters lean back so far that the view from above meets them straight.
const DARK := Color("04100f")
## The solid characters: deeper than the colours of the elements on the pages, or the light makes them all white.
const DYES := {"木": Color("18b04c"), "水": Color("1f7bf0"), "火": Color("f2481a"), "土": Color("c8791c"), "金": Color("f0b010")}
const FOOT := 0.55 # Height of the pedestal.

var now := 0.0
var _sheets := MultiMeshInstance3D.new()
var _stones: Array[MeshInstance3D] = []
var _laid := 0
var _skin := ShaderMaterial.new()
var _count := 0
var _pool := {} # Text -> the nodes that show it.
var _used := {} # Text -> how many of them in this frame.
var _meshes := {}
var _paints := {}


func _init() -> void:
	_skin.shader = preload("res://trial/write/sheet.gdshader")
	_skin.render_priority = -4 # Under the warnings of the enemies.
	var plane := PlaneMesh.new()
	plane.size = Vector2(2, 2)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = plane
	many.instance_count = SHEETS
	many.visible_instance_count = 0
	many.custom_aabb = AABB(Vector3(-40, -1, -40), Vector3(80, 4, 80))
	_sheets.multimesh = many
	_sheets.material_override = _skin
	_sheets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sheets)


func begin(delta: float) -> void:
	now += delta
	_count = 0
	_laid = 0
	for text: String in _used:
		_used[text] = 0


func end() -> void:
	_sheets.multimesh.visible_instance_count = _count
	_skin.set_shader_parameter(&"now", now)
	for i in range(_laid, _stones.size()):
		_stones[i].hide()
	for text: String in _pool:
		var nodes: Array = _pool[text]
		for i in range(_used.get(text, 0), nodes.size()):
			nodes[i].hide()


## A sheet on the ground, `half` metres to each side. `turn` in radians: 0 points up on the screen.
func sheet(kind: int, at: Vector2, half: float, color: Color, value := 0.0, strength := 1.0, turn := 0.0) -> void:
	if _count >= SHEETS:
		return
	var many := _sheets.multimesh
	var flat := Basis(Vector3.UP, -turn).scaled(Vector3(half, 1, half))
	many.set_instance_transform(_count, Transform3D(flat, Vector3(at.x, 0.03 + 0.004 * kind, at.y)))
	many.set_instance_color(_count, color.srgb_to_linear())
	many.set_instance_custom_data(_count, Color(kind, value, strength, fposmod(at.x * 0.37 + at.y * 0.61, 1.0)))
	_count += 1


## A standing character, `high` metres tall, its foot at `at`. `stretch`: how much taller and thinner, for a blow.
## An element gives it full colour, without one it is pale like the parts.
func solid(text: String, at: Vector3, high: float, color: Color, stretch := 1.0, turn := 0.0, element := "") -> void:
	var node := _take(text)
	node.material_override = _paint(DYES[element] if element else color, true)
	var size := Vector3(high / stretch, high * stretch, high)
	node.transform = Transform3D(Basis.from_euler(Vector3(LEAN, 0, turn)).scaled_local(size), at + Vector3(0, high * stretch * 0.40, 0))


## Written flat on the ground, or a little above it.
func flat(text: String, at: Vector2, high: float, color: Color, up := 0.07, thick := 0.1, stands := false) -> void:
	var node := _take(text)
	node.material_override = _paint(color, stands)
	node.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5).scaled_local(Vector3(high, high, thick)), Vector3(at.x, up, at.y))


## What a written character stands on.
func stone(at: Vector3, half: float, element: String) -> void:
	if _laid == _stones.size():
		var node := MeshInstance3D.new()
		var drum := CylinderMesh.new()
		drum.top_radius = 0.86
		drum.bottom_radius = 1.0
		drum.height = 1.0
		drum.radial_segments = 8
		drum.rings = 1
		node.mesh = drum
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_stones.append(node)
	var stone_ := _stones[_laid]
	_laid += 1
	stone_.material_override = _paint(DYES[element].darkened(0.72), true)
	stone_.transform = Transform3D(Basis(Vector3.UP, PI / 8.0).scaled(Vector3(half, FOOT, half)), at + Vector3(0, FOOT * 0.5, 0))
	stone_.show()


func _take(text: String) -> MeshInstance3D:
	var nodes: Array = _pool.get_or_add(text, [])
	var used: int = _used.get(text, 0)
	_used[text] = used + 1
	if used == nodes.size():
		var node := MeshInstance3D.new()
		node.mesh = _mesh(text)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		nodes.append(node)
	nodes[used].show()
	return nodes[used]


## Makes the bodies of these before the fight, or each one costs a moment when it is first written.
func prepare(texts: Array) -> void:
	for text: String in texts:
		_mesh(text).get_aabb()


## One metre tall.
func _mesh(text: String) -> TextMesh:
	if not _meshes.has(text):
		var mesh := TextMesh.new()
		mesh.font = SERIF if text.length() == 1 else SANS
		mesh.text = text
		mesh.font_size = 48
		mesh.pixel_size = 1.0 / 48.0
		mesh.depth = 0.16
		mesh.curve_step = 3.0
		_meshes[text] = mesh
	return _meshes[text]


## One material per colour. A solid one has a dark rim, or it would drown in the crowd.
func _paint(color: Color, stands: bool) -> StandardMaterial3D:
	var key := color.to_html() + str(stands)
	if not _paints.has(key):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = color
		if stands:
			paint.roughness = 0.5
			paint.emission_enabled = true
			paint.emission = color
			paint.emission_energy_multiplier = 0.3
			var rim := StandardMaterial3D.new()
			rim.albedo_color = DARK
			rim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rim.cull_mode = BaseMaterial3D.CULL_FRONT
			rim.grow = true
			rim.grow_amount = 0.035
			paint.next_pass = rim
		else:
			paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			paint.disable_fog = true
		_paints[key] = paint
	return _paints[key]
