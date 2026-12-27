extends RefCounted
## What each machine of the army is doing, for the compatibility renderer. It draws them one by one, and a browser
## has room for the instance variables of 64 things only. So there every machine gets a material of its own that
## names a row in one small texture. Forward+ keeps the instance variables and draws a crowd at once.

const ROWS := 512

static var alone := RenderingServer.get_current_rendering_method() == "gl_compatibility"
static var _table: Image
static var _sheet: ImageTexture
static var _changed := false
static var _rows := 1  # The first one stays at rest, for models without a mount.
static var _spare := {}  # Mesh -> materials whose machine is gone.


## For the few others that are many of one material: the shader has the value as OWN.
static func set_apart(view: GeometryInstance3D) -> void:
	if alone:
		view.material_override = (view.material_override if view.material_override else view.mesh.surface_get_material(0)).duplicate()


static func tell(view: GeometryInstance3D, what: StringName, value: Variant) -> void:
	if alone:
		view.material_override.set_shader_parameter(what, value)
	else:
		view.set_instance_shader_parameter(what, value)


static func sheet() -> ImageTexture:
	if not _sheet:
		_table = Image.create_empty(2, ROWS, false, Image.FORMAT_RGBAF)
		_table.fill_rect(Rect2i(0, 0, 1, ROWS), Color(0, 0, 0, 0))
		_table.fill_rect(Rect2i(1, 0, 1, ROWS), Color(1, 0, 0, 0))
		_sheet = ImageTexture.create_from_image(_table)
		RenderingServer.frame_pre_draw.connect(_publish)
	return _sheet


## Its row. 0: it does not need one.
static func enlist(body: MeshInstance3D) -> int:
	if not alone:
		return 0
	var spare: Array = _spare.get_or_add(body.mesh, [])
	if spare.is_empty():
		if _rows == ROWS:
			return 0
		var skin: ShaderMaterial = body.mesh.surface_get_material(0).duplicate()
		skin.set_shader_parameter(&"slot", _rows)
		_rows += 1
		spare.append(skin)
	body.material_override = spare.pop_back()
	return body.material_override.get_shader_parameter(&"slot")


static func dismiss(body: MeshInstance3D) -> void:
	_spare[body.mesh].append(body.material_override)
	body.material_override = null


static func note(row: int, column: int, value: Color) -> void:
	_table.set_pixel(column, row, value)
	_changed = true


static func _publish() -> void:
	if _changed:
		_changed = false
		_sheet.update(_table)
