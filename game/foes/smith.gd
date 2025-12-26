extends RefCounted
## One hand for every machine of the cinnabar army: 弩, 冲, 砲, the giant 死 and the general 將.
## A stroke is a dark iron spine, a thin ember seam and folded plates of cinnabar enamel with worn edges.
## Strokes are drawn in the XY plane and face +Z. `cast.frame` moves them anywhere else.

const Cast := preload("res://core/forge/casting.gd")
enum { IRON, LACQUER, EDGE, RED, GLINT, DEEP, SEAM, CORE, GOLD, TRIM, SILK, BORE, BLOOD }
## Sums are done on the vertex colours in lacquer.gdshaderinc: enamel is what is much redder than green.
const PALETTE := ["23262c", "100d11", "6a6f78", "b92a19", "e85a30", "8f1a12", "ff6a1e", "ffb25e", "a87a34", "55381f", "a5161c", "050406", "931a10"]
const GLOW := [SEAM, CORE]
## How a brush swells: heavy where it lands, lean in the middle.
const SWELL := [1.08, 0.94, 0.90, 0.96, 1.06]


## One surface with one material: COLOR is the metal, alpha 0 marks the parts that glow.
static func finish(cast: Cast, cloth: Array = []) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var weave := PackedVector2Array()
	for key: int in cast.tools:
		var made: Array = cast.tools[key].commit_to_arrays()
		points.append_array(made[Mesh.ARRAY_VERTEX])
		normals.append_array(made[Mesh.ARRAY_NORMAL])
		var tint := PackedColorArray()
		tint.resize(made[Mesh.ARRAY_VERTEX].size())
		tint.fill(Color(Color(PALETTE[key]), 0.0 if key in GLOW else 1.0))
		colors.append_array(tint)
	weave.resize(points.size())
	for corner: Array in cloth:
		points.append(corner[0])
		normals.append(Vector3.UP)
		colors.append(Color(PALETTE[SILK]))
		weave.append(corner[1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	if cloth:
		arrays[Mesh.ARRAY_TEX_UV] = weave
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## A solid along a polyline with one half width per point. The front is folded along a ridge of the
## height `fold`, the bevel has its own metal. `cut` slants the ends like a blade.
## `closed` adds the back, for parts that fall off.
static func ribbon(cast: Cast, key: int, rim: int, line: Array, halves: Array, front: float, depth: float, bevel := 0.03, cut := 0.0, fold := 0.0, closed := false) -> void:
	var last := line.size() - 1
	var outer := [[], []]
	var inner := [[], []]
	var crest: Array[Vector3] = []
	for i in last + 1:
		var before: Vector2 = (line[maxi(i, 1)] - line[maxi(i, 1) - 1]).normalized()
		var after: Vector2 = (line[mini(i, last - 1) + 1] - line[mini(i, last - 1)]).normalized()
		var side := -(before + after).normalized().orthogonal()
		side /= -side.dot(before.orthogonal())
		var half: float = halves[i]
		var lean := minf(bevel, half * 0.6)
		var way := after if i == 0 else (-before if i == last else Vector2.ZERO)
		var p: Vector2 = line[i]
		for k in 2:
			var slant: Vector2 = way * half * cut if (i == 0) == (k == 0) else Vector2.ZERO
			var hand := side * (1.0 if k == 0 else -1.0)
			outer[k].append(p + hand * half + slant)
			inner[k].append(p + hand * (half - lean) + way * lean + slant)
		var top := p + side * half * 0.16 + way * half * (0.75 + cut * 0.5)
		crest.append(Vector3(top.x, top.y, front + fold))
	var back := front - depth
	var edge := front - bevel
	for i in last:
		var j := i + 1
		if fold > 0.0:
			cast._quad(key, _at(inner[1][i], front), crest[i], crest[j], _at(inner[1][j], front))
			cast._quad(key, crest[i], _at(inner[0][i], front), _at(inner[0][j], front), crest[j])
		else:
			cast._quad(key, _at(inner[1][i], front), _at(inner[0][i], front), _at(inner[0][j], front), _at(inner[1][j], front))
		if closed:
			cast._quad(IRON, _at(outer[0][i], back), _at(outer[1][i], back), _at(outer[1][j], back), _at(outer[0][j], back))
		for k in 2:
			var from := i if k == 0 else j
			var to := j if k == 0 else i
			cast._quad(rim, _at(outer[k][from], edge), _at(outer[k][to], edge), _at(inner[k][to], front), _at(inner[k][from], front))
			cast._quad(key, _at(outer[k][from], back), _at(outer[k][to], back), _at(outer[k][to], edge), _at(outer[k][from], edge))
	for end in [0, last]:
		var a := 1 if end == 0 else 0
		var b := 1 - a
		cast._quad(rim, _at(outer[a][end], edge), _at(outer[b][end], edge), _at(inner[b][end], front), _at(inner[a][end], front))
		cast._quad(key, _at(outer[a][end], back), _at(outer[b][end], back), _at(outer[b][end], edge), _at(outer[a][end], edge))
		if fold > 0.0:
			cast._quad(key, _at(inner[a][end], front), _at(inner[b][end], front), crest[end], _at(inner[a][end], front))


static func _at(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x, p.y, z)


## A whole stroke. `front` is where the enamel starts. Long pieces break into plates of about `span` widths.
static func stroke(cast: Cast, line: Array, width: float, front: float, depth: float, sharp := false, span := 4.2, enamel := RED) -> void:
	var reach := [0.0]
	for i in line.size() - 1:
		reach.append(reach[-1] + line[i].distance_to(line[i + 1]))
	var whole: float = reach[-1]
	var half := func(at: float, share: float) -> float:
		var t := clampf(at / whole, 0.0, 1.0) * (SWELL.size() - 1)
		var i := mini(int(t), SWELL.size() - 2)
		var size: float = lerpf(SWELL[i], SWELL[i + 1], t - i)
		if sharp:
			size *= lerpf(1.0, 0.16, smoothstep(0.45, 1.0, at / whole))
		return width * 0.5 * share * size
	ribbon(cast, IRON, EDGE, line, reach.map(half.bind(1.22)), front, depth, width * 0.16, 0.7)
	# The seam looks out on one side of the enamel and through the joints between the plates.
	var glow: Array = reach.map(half.bind(0.96))
	var lift := front + width * 0.03
	strip(cast, SEAM, line, glow, lift)
	var gap := width * 0.16
	var plate := [line[0]]
	var marks := [0.0]
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		var length := a.distance_to(b)
		var count := maxi(1, roundi(length / (width * span)))
		for j in range(1, count):
			var t := (j + (0.12 if j % 2 else -0.12)) / count
			_enamel(cast, enamel, plate + [a.lerp(b, t - gap * 0.5 / length)], marks + [reach[i] + t * length], half, width, front)
			plate = [a.lerp(b, t + gap * 0.5 / length)]
			marks = [reach[i] + t * length]
		plate.append(b)
		marks.append(reach[i + 1])
	_enamel(cast, enamel, plate, marks, half, width, front)


static func _enamel(cast: Cast, key: int, line: Array, marks: Array, half: Callable, width: float, front: float) -> void:
	ribbon(cast, key, GLINT, line, marks.map(half.bind(0.84)), front + width * 0.24, width * 0.26, width * 0.09, 0.7, width * 0.20)


## Flat light, only its front.
static func strip(cast: Cast, key: int, line: Array, halves: Array, front: float) -> void:
	for i in line.size() - 1:
		var side: Vector2 = -(line[i + 1] - line[i]).normalized().orthogonal()
		cast._quad(key, _at(line[i] - side * halves[i], front), _at(line[i] + side * halves[i], front),
			_at(line[i + 1] + side * halves[i + 1], front), _at(line[i + 1] - side * halves[i + 1], front))


## A clipped plate like the one of the forge, with worn edges. Lies in XZ, its front is +Y.
static func plate(cast: Cast, key: int, rim: int, center: Vector3, size: Vector3, cut := 0.0, bevel := 0.03) -> void:
	var x := size.x * 0.5
	var z := size.z * 0.5
	var top := center + Vector3.UP * size.y * 0.5
	var foot := center - Vector3.UP * size.y * 0.5
	var loop := [Vector3(-x + cut, 0, -z), Vector3(x - cut, 0, -z), Vector3(x, 0, -z + cut), Vector3(x, 0, z - cut),
		Vector3(x - cut, 0, z), Vector3(-x + cut, 0, z), Vector3(-x, 0, z - cut), Vector3(-x, 0, -z + cut)]
	for i in 8:
		var a: Vector3 = loop[i]
		var b: Vector3 = loop[(i + 1) % 8]
		if a == b:
			continue
		var in_a := top + a - a.sign() * bevel
		var in_b := top + b - b.sign() * bevel
		var low := top - Vector3.UP * bevel
		cast._quad(key, top, in_a, in_b, top)
		cast._quad(rim, in_b, in_a, low + a, low + b)
		cast._quad(key, low + b, low + a, foot + a, foot + b)


## A spike with a square foot. Points from `foot` to `tip`.
static func spike(cast: Cast, key: int, rim: int, foot: Vector3, tip: Vector3, radius: float) -> void:
	var way := (tip - foot).normalized()
	var side := way.cross(Vector3.BACK if absf(way.z) < 0.9 else Vector3.UP).normalized()
	var other := way.cross(side)
	var ring := [side, other, -side, -other]
	for i in 4:
		var a: Vector3 = foot + ring[i] * radius
		var b: Vector3 = foot + ring[(i + 1) % 4] * radius
		cast._quad(key if i % 2 else rim, tip, b, a, tip)
