extends RefCounted
## The characters that drive behind the mech. As with every machine here the strokes are the body: each one is a beam of
## folded steel, its face in the colour of the element and its rim in our jade, on two wheels. A great character is three
## of them in one frame, as it is written. One mesh for each, all with one ordinary material: a MultiMesh draws those
## that are alike at once, and nothing here takes a place of an `instance uniform`.

const PAINT := preload("res://trial/train/letter.gdshader")
const GREAT := {"木": "森", "火": "焱", "水": "淼", "金": "鑫", "土": "垚"}
const WILD := "活" # Stands for every other one.
## Strokes in a square from -1 to 1: points of (across, up, half width), from the first touch of the brush to the last.
const STROKES := {
	"木": [[[-0.94, 0.40, 0.12], [0.94, 0.40, 0.14]], [[0.0, 1.0, 0.15], [0.0, -1.0, 0.12]],
		[[-0.05, 0.36, 0.15], [-0.42, -0.24, 0.13], [-0.98, -0.72, 0.03]], [[0.05, 0.36, 0.09], [0.44, -0.24, 0.15], [1.0, -0.72, 0.05]]],
	"火": [[[-0.62, 0.56, 0.06], [-0.84, -0.02, 0.15]], [[0.88, 0.60, 0.13], [0.48, 0.06, 0.05]],
		[[0.02, 1.0, 0.15], [-0.02, 0.20, 0.14], [-0.34, -0.48, 0.13], [-0.98, -1.0, 0.03]], [[0.06, 0.10, 0.08], [0.42, -0.50, 0.15], [1.0, -1.0, 0.05]]],
	"水": [[[0.0, 1.0, 0.15], [0.0, -0.96, 0.13], [-0.32, -0.80, 0.03]], [[-0.92, 0.44, 0.11], [-0.28, 0.44, 0.13], [-0.48, -0.16, 0.12], [-1.0, -0.72, 0.03]],
		[[0.92, 0.78, 0.13], [0.24, 0.26, 0.06]], [[0.14, 0.26, 0.08], [0.50, -0.26, 0.15], [1.0, -0.72, 0.05]]],
	"金": [[[0.0, 1.0, 0.12], [-0.44, 0.58, 0.12], [-1.0, 0.28, 0.03]], [[0.0, 1.0, 0.08], [0.46, 0.58, 0.13], [1.0, 0.28, 0.05]],
		[[-0.46, 0.27, 0.09], [0.46, 0.27, 0.09]], [[-0.74, -0.13, 0.09], [0.74, -0.13, 0.09]], [[0.0, 0.30, 0.11], [0.0, -0.86, 0.11]],
		[[-0.60, -0.36, 0.05], [-0.38, -0.66, 0.10]], [[0.60, -0.36, 0.10], [0.38, -0.66, 0.05]], [[-0.98, -0.92, 0.10], [0.98, -0.92, 0.11]]],
	"土": [[[-0.72, 0.28, 0.13], [0.72, 0.28, 0.14]], [[0.0, 1.0, 0.16], [0.0, -0.84, 0.14]], [[-1.0, -0.86, 0.14], [1.0, -0.86, 0.16]]],
	"活": [[[-0.98, 0.92, 0.05], [-0.66, 0.62, 0.11]], [[-1.0, 0.36, 0.05], [-0.70, 0.08, 0.11]], [[-0.98, -0.94, 0.11], [-0.62, -0.26, 0.03]],
		[[0.80, 0.98, 0.10], [-0.14, 0.78, 0.03]], [[-0.42, 0.40, 0.09], [1.0, 0.40, 0.10]], [[0.30, 0.86, 0.10], [0.30, -0.06, 0.10]],
		[[-0.16, -0.12, 0.10], [-0.16, -0.96, 0.10]], [[-0.18, -0.14, 0.09], [0.80, -0.14, 0.10], [0.80, -0.96, 0.10]], [[-0.14, -0.86, 0.09], [0.80, -0.86, 0.09]]],
}
## Face and light. Clearer than the lacquer of the enemies, and without their red.
const LOOKS := {
	"木": [Color("35c437"), Color("a4ff7a")], "火": [Color("ff4a1c"), Color("ffb060")], "水": [Color("1f84ff"), Color("8adcff")],
	"金": [Color("ffc21a"), Color("fff3b0")], "土": [Color("a8793f"), Color("f0d0a0")], "活": [Color("e8e4d4"), Color("ffffff")],
}
const JADE := Color("8ff0cc")
const FLANK := Color("12806a")
const DARK := Color("0a2b29")
const SMALL := 1.7 # Metres, the height of a single one.
const TALL := 3.3 # Of a great one.
const LEAN := deg_to_rad(-36.0) # Towards the view from above.
## Where the three stand in a great one: across, up, and their size.
const SEATS := [Vector3(0.0, 0.50, 0.50), Vector3(-0.50, -0.50, 0.50), Vector3(0.50, -0.50, 0.50)]

static var _meshes := {}
static var _skin: ShaderMaterial
var _made := SurfaceTool.new()
var _at := Transform3D.IDENTITY


static func skin() -> ShaderMaterial:
	if not _skin:
		_skin = ShaderMaterial.new()
		_skin.shader = PAINT
	return _skin


## `kind` is an element, `great` its big character. It stands on the ground and looks along +Z.
static func mesh(kind: String, great := false) -> ArrayMesh:
	var key := kind + ("!" if great else "")
	if not _meshes.has(key):
		_meshes[key] = new()._forge(kind, great)
	return _meshes[key]


## Points down at what the player waits for. Without its shaft it only says: here.
static func arrow(color := Color("ffcf3a"), shaft := true) -> ArrayMesh:
	if not _meshes.has(color):
		var forge := new()
		forge._made.begin(Mesh.PRIMITIVE_TRIANGLES)
		forge._at = Transform3D(Basis(Vector3.RIGHT, LEAN), Vector3.ZERO)
		if shaft:
			forge._beam([Vector3(0, 1.0, 0.16), Vector3(0, 0.45, 0.16)], 0.5, 0.0, 0.2, color, color.lightened(0.6), color.darkened(0.6), 0.7)
		forge._beam([Vector3(0, 0.5, 0.42), Vector3(0, -0.1, 0.02)], 0.5, 0.0, 0.2, color, color.lightened(0.6), color.darkened(0.6), 0.7)
		var mesh := forge._made.commit()
		mesh.surface_set_material(0, skin())
		_meshes[color] = mesh
	return _meshes[color]


## Couples two of them: a metre long along Z.
static func rod() -> ArrayMesh:
	if not _meshes.has("rod"):
		var forge := new()
		forge._made.begin(Mesh.PRIMITIVE_TRIANGLES)
		forge._at = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO)
		forge._beam([Vector3(0, -0.5, 0.075), Vector3(0, 0.5, 0.075)], 1.0, 0.0, 0.08, FLANK, JADE, DARK, 0.7)
		var mesh := forge._made.commit()
		mesh.surface_set_material(0, skin())
		_meshes.rod = mesh
	return _meshes.rod


func _forge(kind: String, great: bool) -> ArrayMesh:
	var half := (TALL if great else SMALL) * 0.5
	var wheel := half * (0.24 if great else 0.30)
	_made.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lean := Basis(Vector3.RIGHT, LEAN)
	_at = Transform3D(lean, Vector3(0, wheel * 0.7, half * 0.25) + lean * Vector3(0, half, 0))
	if great:
		# The frame that makes one machine of three.
		for i in 3:
			_beam([Vector3(0, -0.12, 0.09), Vector3(SEATS[i].x, SEATS[i].y, 0.05)], half, -0.30, 0.10, DARK, DARK, FLANK, 0.0)
		for seat: Vector3 in SEATS:
			_write(kind, half, Vector2(seat.x, seat.y), seat.z)
	else:
		_write(kind, half, Vector2.ZERO, 1.0)
	_at = Transform3D.IDENTITY
	_beam([Vector3(-0.72, 0, 0.05), Vector3(0.72, 0, 0.05)], half, 0.0, 0.10, DARK, DARK, DARK, 0.0, Vector3(0, wheel, 0))
	for side: float in [-1.0, 1.0]:
		_wheel(Vector3(side * half * 0.80, wheel, 0), wheel, half * 0.20, LOOKS[kind][1])
	var mesh := _made.commit()
	mesh.surface_set_material(0, skin())
	return mesh


func _write(kind: String, half: float, middle: Vector2, size: float) -> void:
	var strokes: Array = STROKES[kind]
	for i in strokes.size():
		var way: Array = strokes[i].map(func(p: Array) -> Vector3: return Vector3(middle.x + p[0] * size, middle.y + p[1] * size, p[2] * size))
		var fat := way.map(func(p: Vector3) -> Vector3: return Vector3(p.x, p.y, p.z + 0.055 * sqrt(size)))
		var over := i * 0.012 # Where two cross, one lies on the other.
		_beam(fat, half, over - 0.04, 0.24 * size, JADE, JADE, FLANK, 0.25)
		_beam(way, half, over + 0.10 * size, 0.14 * size, LOOKS[kind][0], LOOKS[kind][1], DARK, 0.5)


## A stroke: two planes that meet in a hard ridge, a bright cut along both edges, flanks down to the back.
## `way`: across, up and half width. `out`: how far its edge stands out. All in halves of the character.
func _beam(way: Array, half: float, out: float, deep: float, face: Color, cut: Color, flank: Color, light: float, shift := Vector3.ZERO) -> void:
	var rows: Array[PackedVector3Array] = []
	for i in way.size():
		var here: Vector3 = way[i]
		var from: Vector3 = way[maxi(i - 1, 0)]
		var to: Vector3 = way[mini(i + 1, way.size() - 1)]
		var along := (Vector2(here.x - from.x, here.y - from.y).normalized() + Vector2(to.x - here.x, to.y - here.y).normalized()).normalized()
		var side := Vector2(along.y, -along.x)
		var wide := here.z / maxf(0.6, side.dot(Vector2(to.y - here.y, here.x - to.x).normalized()) if i and i < way.size() - 1 else 1.0)
		var row := PackedVector3Array()
		for corner: Vector2 in [Vector2(-1, -deep), Vector2(-1, 0), Vector2(-0.74, 0.22), Vector2(0, 0.42), Vector2(0.74, 0.22), Vector2(1, 0), Vector2(1, -deep)]:
			var rise := out + (corner.y * here.z if corner.y >= 0.0 else corner.y)
			row.append(_at * (Vector3(here.x + side.x * corner.x * wide, here.y + side.y * corner.x * wide, rise) * half) + shift)
		rows.append(row)
	var paints := [flank, cut, face, face.darkened(0.16), cut, flank]
	for i in rows.size() - 1:
		for k in 6:
			_quad(rows[i][k], rows[i][k + 1], rows[i + 1][k], rows[i + 1][k + 1], paints[k], light if k in [1, 2, 3, 4] else 0.0)
	for end in [0, rows.size() - 1]:
		var row := rows[end]
		for k in range(1, 6):
			_face([row[0], row[k], row[k + 1]] if end else [row[0], row[k + 1], row[k]], flank, 0.0)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, light: float) -> void:
	_face([a, c, b], color, light)
	_face([c, d, b], color, light)


func _face(spots: Array, color: Color, light: float, axle := Vector2.ZERO) -> void:
	var out: Vector3 = (spots[2] - spots[0]).cross(spots[1] - spots[0])
	if out.length_squared() < 1e-12:
		return
	for spot: Vector3 in spots:
		_made.set_normal(out.normalized())
		_made.set_color(Color(color, light))
		_made.set_uv(axle)
		_made.add_vertex(spot)


## UV is the axle, so that the shader can turn it.
func _wheel(at: Vector3, radius: float, wide: float, light: Color) -> void:
	const SIDES := 12
	var axle := Vector2(at.y, 1.0 + at.z)
	for i in SIDES:
		var a := TAU * i / SIDES
		var b := TAU * (i + 1) / SIDES
		var p := Vector3(0, cos(a), sin(a)) * radius
		var q := Vector3(0, cos(b), sin(b)) * radius
		var half := Vector3(wide * 0.5, 0, 0)
		for corner: Array in [[p - half, q - half, p + half], [p + half, q - half, q + half]]:
			_face(corner.map(func(spot: Vector3) -> Vector3: return at + spot), DARK if i % 2 else FLANK, 0.0, axle)
		var hub := JADE if i % 3 else light
		_face([at + half, at + p * 0.94 + half, at + q * 0.94 + half], hub, 0.3, axle)
		_face([at - half, at + q * 0.94 - half, at + p * 0.94 - half], hub, 0.3, axle)
