extends Node3D
## 鸡 pecks the player dizzy: its landing hits, and the view swings to the other camera. F does nothing for a
## while after that. A child of the arena: it stands still with the game, and a new run starts without it.

const LOCK := 3.0 # Seconds without F.
const REST := 5.0 # Seconds between two forced changes.
const SWING := 0.25
const FEATHERS := 12
const CLUCK := "cluck"

var _pilot: Node3D
var _run: CanvasLayer
var _sfx: Node
var _rare: Node3D # The one in the arena, if any.
var _lock := 0.0
var _rest := 0.0
var _swing := 0.0
var _plumes: Array[MeshInstance3D] = []
var _age := 9.0
var _from := Vector3.ZERO


func setup(pilot: Node3D, run: CanvasLayer, waves: Node, sfx: Node) -> void:
	_pilot = pilot
	_run = run
	_sfx = sfx
	if not CLUCK in sfx.clips: # Now, or the game would wait for it at the first hit.
		sfx.clips[CLUCK] = [_cluck(), -13.0]
	run.connect("hurt_feedback", _hurt)
	waves.connect("rare_arrived", func(unit: Node3D, _glyph: String, _number: int) -> void: _rare = unit)


func _ready() -> void:
	var leaf := PrismMesh.new()
	leaf.size = Vector3(0.32, 0.95, 0.04)
	for i in FEATHERS:
		var plume := MeshInstance3D.new()
		plume.mesh = leaf
		plume.material_override = preload("res://specials/rare.gd")._flat(Color("ffe08a") if i % 3 else Color("9fd05a"))
		plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plume.hide()
		add_child(plume)
		_plumes.append(plume)


## Whether F has to wait.
func holds() -> bool:
	return _lock > 0.0


# The run says that the player was hit; it was 鸡 if that happens while it lands.
func _hurt(blocked: bool) -> void:
	if blocked or _rest > 0.0 or _run.hp <= 0 or not is_instance_valid(_rare) or not _rare.pecking:
		return
	_lock = LOCK
	_rest = REST
	_swing = SWING
	_pilot.haste = 20.0
	_pilot.switch_view()
	_run.announce("被鸡啄晕了！3 秒后可按 F 切回")
	_sfx.cue(CLUCK)
	_from = _pilot.global_position
	_age = 0.0


func _physics_process(delta: float) -> void:
	_lock = maxf(0.0, _lock - delta)
	_rest = maxf(0.0, _rest - delta)
	if _swing > 0.0:
		_swing -= delta
		if _swing <= 0.0:
			_pilot.haste = 7.4
	if _age > 1.7:
		return
	_age += delta
	for i in FEATHERS:
		var plume := _plumes[i]
		var a := TAU * i / FEATHERS
		var out := 1.0 - exp(-3.2 * _age)
		var rock := sin(_age * 5.0 + i * 1.7)
		plume.visible = _age < 1.7
		plume.global_position = _from + Vector3(cos(a) * out * 2.1 + rock * 0.16, maxf(0.1, 2.0 + 1.7 * out - 1.5 * _age - 0.16 * (i % 3)), sin(a) * out * 1.4 + 0.5)
		plume.rotation = Vector3(0.5 * rock, a, 1.2 * rock + i)
		plume.scale = Vector3.ONE * minf(1.0, (1.7 - _age) * 2.5)


# Two short clucks and a longer one that rises and falls; low and round, not sharp.
static func _cluck() -> AudioStreamWAV:
	const RATE := 22050
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	var bytes := PackedByteArray()
	bytes.resize(int(RATE * 0.62) * 2)
	var phase := 0.0
	for i in bytes.size() / 2:
		var t := float(i) / RATE
		var value := 0.0
		for call: Vector3 in [Vector3(0.0, 0.07, 430.0), Vector3(0.12, 0.07, 450.0), Vector3(0.25, 0.32, 520.0)]: # Start, length, pitch.
			var u := (t - call.x) / call.y
			if u >= 0.0 and u < 1.0:
				phase += TAU * call.z * (0.75 + 0.45 * sin(PI * minf(1.0, u * 1.25))) / RATE
				value = (sin(phase) + 0.45 * sin(2.0 * phase) + 0.22 * sin(3.0 * phase)) * sin(PI * pow(u, 0.6)) * 0.5
		bytes.encode_s16(i * 2, int(clampf(value, -1.0, 1.0) * 30000.0))
	wave.data = bytes
	return wave
