extends Node3D
## Draws everything that 边走边写 adds to the board, anew in every frame and from pools: what lies on the ground is two
## MultiMeshes, one under the crowd and one over it, every character a node that is used again. So nobody has to
## remember what must be shown or hidden.

enum { PAPER, GOAL, ARROW, CLOCK, REACH, WAVE, GROUND, HERE } # As in sheet.gdshaderinc.
enum { SOLID, OVER, LABEL } # Lit like a thing; over everybody; over everybody but the mech.
const ABOVE := [PAPER, GOAL, ARROW, HERE] # No crowd hides these.
const TOP := 20 # Over every fire and flood.
const SERIF := preload("res://fonts/serif.otf") # The bare fonts: a solid text needs outlines only.
const SANS := preload("res://fonts/sans.ttf")
const Say := preload("res://tongue/say.gd")
const SHEETS := 160
const LEAN := -0.76 # Characters lean back so far that the view from above meets them straight.
const DARK := Color("04100f")
## The solid characters: deeper than the colours of the elements on the pages, or the light makes them all white.
const DYES := {"木": Color("18b04c"), "水": Color("1f7bf0"), "火": Color("f2481a"), "土": Color("c8791c"), "金": Color("f0b010")}
const FOOT := 0.55 # Height of the pedestal.

var now := 0.0
var _sheets: Array[MultiMeshInstance3D] = [] # Under and over the crowd.
var _stones: Array[MeshInstance3D] = []
var _laid := 0
var _count := [0, 0]
var _pool := {} # Text -> the nodes that show it.
var _used := {} # Text -> how many of them in this frame.
var _meshes := {}
var _paints := {}


func _init() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(2, 2)
	for shader: Shader in [preload("res://trial/write/sheet.gdshader"), preload("res://trial/write/sheet_over.gdshader")]:
		var skin := ShaderMaterial.new()
		skin.shader = shader
		skin.render_priority = -4 if _sheets.is_empty() else TOP # Under the warnings of the enemies, or over all.
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.use_custom_data = true
		many.mesh = plane
		many.instance_count = SHEETS
		many.visible_instance_count = 0
		many.custom_aabb = AABB(Vector3(-40, -1, -40), Vector3(80, 4, 80))
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = skin
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_sheets.append(node)


func begin(delta: float) -> void:
	now += delta
	_count = [0, 0]
	_laid = 0
	for text: String in _used:
		_used[text] = 0


func end() -> void:
	for i in 2:
		_sheets[i].multimesh.visible_instance_count = _count[i]
		_sheets[i].material_override.set_shader_parameter(&"now", now)
	for i in range(_laid, _stones.size()):
		_stones[i].hide()
	for text: String in _pool:
		var nodes: Array = _pool[text]
		for i in range(_used.get(text, 0), nodes.size()):
			nodes[i].hide()


## A sheet on the ground, `half` metres to each side. `turn` in radians: 0 points up on the screen.
func sheet(kind: int, at: Vector2, half: float, color: Color, value := 0.0, strength := 1.0, turn := 0.0) -> void:
	var layer := int(kind in ABOVE)
	var i: int = _count[layer]
	if i >= SHEETS:
		return
	var many := _sheets[layer].multimesh
	var flat := Basis(Vector3.UP, -turn).scaled(Vector3(half, 1, half))
	many.set_instance_transform(i, Transform3D(flat, Vector3(at.x, 0.03 + 0.004 * kind, at.y)))
	many.set_instance_color(i, color.srgb_to_linear())
	many.set_instance_custom_data(i, Color(kind, value, strength, fposmod(at.x * 0.37 + at.y * 0.61, 1.0)))
	_count[layer] += 1


## A standing character, `high` metres tall, its foot at `at`. `stretch`: how much taller and thinner, for a blow.
## An element gives it full colour and a body, without one it is a part: pale, and nothing hides it.
func solid(text: String, at: Vector3, high: float, color: Color, stretch := 1.0, turn := 0.0, element := "") -> void:
	var node := _take(text)
	_dye(node, DYES[element] if element else color, SOLID if element else OVER)
	var size := Vector3(high / stretch, high * stretch, high)
	node.transform = Transform3D(Basis.from_euler(Vector3(LEAN, 0, turn)).scaled_local(size), at + Vector3(0, high * stretch * 0.40, 0))


## Written flat on the ground, or a little above it.
func flat(text: String, at: Vector2, high: float, color: Color, up := 0.07, thick := 0.1) -> void:
	var node := _take(text)
	_dye(node, color, LABEL)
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
	stone_.material_override = _paint(DYES[element].darkened(0.72), SOLID)
	stone_.transform = Transform3D(Basis(Vector3.UP, PI / 8.0).scaled(Vector3(half, FOOT, half)), at + Vector3(0, FOOT * 0.5, 0))
	stone_.show()


func _take(text: String) -> GeometryInstance3D:
	var nodes: Array = _pool.get_or_add(text, [])
	var used: int = _used.get(text, 0)
	_used[text] = used + 1
	if used == nodes.size():
		var node: GeometryInstance3D = _print(text) if _is_print(text) else MeshInstance3D.new()
		if node is MeshInstance3D:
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


# ---- Words of other languages ----
# The outlines of many of their letters cross, and of those no TextMesh can be made: the letter would be missing. So
# they are printed. The characters themselves stay solid.

func _is_print(text: String) -> bool:
	return Say.code != "zh" and text.length() > 1


func _print(text: String) -> Label3D:
	var made := Label3D.new()
	made.font = Say.THEME.default_font
	made.text = text
	made.font_size = 96
	made.pixel_size = 1.0 / 96.0
	made.outline_size = 18
	made.outline_modulate = DARK
	made.no_depth_test = true
	made.render_priority = TOP + 2
	made.outline_render_priority = TOP + 1
	made.line_spacing = -24.0
	return made


func _dye(node: GeometryInstance3D, color: Color, way: int) -> void:
	if node is Label3D:
		node.modulate = color
	else:
		node.material_override = _paint(color, way)


## How wide a text is, in metres.
func wide(text: String, high: float) -> float:
	return (Say.THEME.default_font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x / 96.0 if _is_print(text) else _mesh(text).get_aabb().size.x) * high


## A text for a place that is `room` metres wide: a little smaller or on two lines if it has to be. Gives [text, high].
func label(text: String, high: float, room: float) -> Array:
	if wide(text, high) > room * 1.25:
		for share: float in [0.55, 0.65, 0.75, 0.85]:
			var rows := Say.rows(Say.THEME.default_font, text, 96, wide(text, 96.0) * share)
			if rows.size() == 2:
				text = "\n".join(rows)
				break
	return [text, minf(high, room / maxf(wide(text, 1.0), 0.01))]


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


## One material per colour and way. All have a dark rim, or they would drown in the crowd.
func _paint(color: Color, way: int) -> StandardMaterial3D:
	var key := color.to_html() + str(way)
	if not _paints.has(key):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = color
		paint.disable_fog = true
		var rim := StandardMaterial3D.new()
		rim.albedo_color = DARK
		rim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rim.cull_mode = BaseMaterial3D.CULL_FRONT
		rim.grow = true
		rim.grow_amount = 0.035
		if way == SOLID:
			paint.disable_fog = false
			paint.roughness = 0.5
			paint.emission_enabled = true
			paint.emission = color
			paint.emission_energy_multiplier = 0.3
		else:
			paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rim.disable_fog = true
			rim.grow_amount = 0.05
			_lift(rim, TOP + 1, way == LABEL)
			_lift(paint, TOP + 2, way == LABEL)
		paint.next_pass = rim
		_paints[key] = paint
	return _paints[key]


func _lift(paint: StandardMaterial3D, order: int, spares: bool) -> void:
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.no_depth_test = true
	paint.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	paint.render_priority = order
	if spares: # As in sheet_over.gdshader.
		paint.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
		paint.stencil_flags = BaseMaterial3D.STENCIL_FLAG_READ
		paint.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_NOT_EQUAL
		paint.stencil_reference = 1
