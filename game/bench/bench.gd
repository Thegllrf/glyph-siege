extends Node3D

const GlyphFactory := preload("res://glyph/factory.gd")
const FxDirector := preload("res://fx/fx_director.gd")
const RareEncounter := preload("res://specials/rare.gd")

const CYAN := Color(0.03, 0.75, 1.0)
const GOLD := Color(1.0, 0.48, 0.06)
const FIRE_ORANGE := Color(1.0, 0.36, 0.08)
const RED := Color(1.0, 0.043, 0.07)

const ARENA_LIMIT := 14.0
const FIRE_INTERVAL := 0.36
const CHASSIS_FIRE_INTERVAL := {"弓": 0.36, "引": 0.36, "光": 0.39, "火": 0.56}
const SHOT_RANGE := 16.0
const SHOT_HALF_WIDTH := 0.55
const TARGET_FPS_60 := 55.0

const MODE_STATIC := "static_showcase"
const MODE_COMBAT := "live_combat"

const MESH_RAW := "raw"
const MESH_MERGED := "merged"
const MESH_FACTORY := "factory"

const DEFAULT_CHASSIS := "引"
const VALID_CHASSIS: Array[String] = ["弓", "引", "光", "火"]
const CHASSIS_ALIASES := {
	"bow": "弓",
	"draw": "引",
	"light": "光",
	"fire": "火",
}
const FACTORY_ENEMY_GLYPHS: Array[String] = ["口", "刀", "甲"]
const ALL_FACTORY_GLYPHS: Array[String] = ["弓", "引", "光", "火", "口", "刀", "甲"]
const RARE_ROSTER: Array[String] = ["奶奶", "熙", "雨"]
const RARE_FACTORY_GLYPHS: Array[String] = ["奶奶", "熙", "区", "雨", "鸡"]
const RARE_RESPAWN_DELAY := 0.6

class ScenarioConfig:
	var mode: String = MODE_COMBAT
	var enemies: int = 60
	var mesh_mode: String = MESH_RAW # "raw", "merged", "factory"
	var chassis: String = DEFAULT_CHASSIS
	var fx_enabled: bool = false
	var rare_enabled: bool = false
	var duration_sec: float = 30.0
	var warmup_sec: float = 2.0
	var seed_val: int = 3414

	func is_rare_active() -> bool:
		return rare_enabled and mode == MODE_COMBAT and mesh_mode == MESH_FACTORY

	func label() -> String:
		var base := "%s | %d enemies | %s" % [mode, enemies, mesh_mode]
		if mesh_mode == MESH_FACTORY:
			base = "%s | %d enemies | factory (%s vs 口/刀/甲)" % [mode, enemies, chassis]
		var tags: PackedStringArray = []
		if fx_enabled:
			tags.append("fx=on")
		if is_rare_active():
			tags.append("rare=on")
		if not tags.is_empty():
			base += " | " + ", ".join(tags)
		return base

class EnemyUnit:
	var root: Node3D
	var visual: Node3D
	var glyph: String = "口"
	var is_factory: bool = false
	var hp: int = 2
	var max_hp: int = 2
	var speed: float = 3.6
	var orbit_bias: float = 0.0
	var flash_timer: float = 0.0
	var bob_phase: float = 0.0

class FxItem:
	var node: MeshInstance3D
	var ttl: float = 0.0
	var max_ttl: float = 0.15

var _is_headless := false
var _exiting_early := false
var _auto_mode := false
var _report_path := ""
var _json_path := ""
var _capture_frame_path := ""
var _requested_viewport := Vector2i.ZERO
var _vsync_pref := "auto"
var _cli_summary := ""

var _scenarios: Array[ScenarioConfig] = []
var _scenario_index := 0
var _active_cfg: ScenarioConfig = null
var _results: Array[Dictionary] = []

var _cam: Camera3D
var _arena_root: Node3D
var _dynamic_root: Node3D
var _fx_root: Node3D
var _hud_layer: CanvasLayer
var _hud_label: Label

var _player_root: Node3D
var _player_visual: Node3D
var _player_light: OmniLight3D
var _player_halo: MeshInstance3D
var _fx_director: Node3D
var _player_rail: Node3D
var _active_rare: Node3D

var _raw_player_template: Node3D
var _raw_enemy_template: Node3D
var _merged_enemy_template: Node3D
var _raw_player_surfaces := 0
var _raw_enemy_mesh_nodes := 0
var _raw_enemy_surfaces := 0
var _merged_enemy_mesh_nodes := 0
var _merged_enemy_surfaces := 0
var _factory_glyph_stats: Dictionary = {}
var _rare_glyph_stats: Dictionary = {}

var _active_player_glyph := "draw.glb"
var _active_player_surfaces := 0
var _active_enemy_mix: Dictionary = {}
var _active_enemy_mix_label := "maw.glb"
var _active_enemy_mesh_nodes_avg := 0.0
var _active_enemy_armor_surfaces_avg := 0.0
var _active_enemy_total_surfaces_avg := 0.0
var _active_enemy_total_surfaces_sum := 0
var _active_fire_interval := FIRE_INTERVAL

var _tracer_mat: StandardMaterial3D
var _impact_mat: StandardMaterial3D
var _tracer_mesh: BoxMesh
var _impact_mesh: BoxMesh

var _enemies: Array[EnemyUnit] = []
var _fx_items: Array[FxItem] = []
var _rng := RandomNumberGenerator.new()

var _phase := "idle" # "warmup", "sampling", "done"
var _warmup_elapsed := 0.0
var _sample_elapsed := 0.0
var _sim_time := 0.0
var _last_tick_us := 0
var _frame_times_ms: PackedFloat64Array = PackedFloat64Array()
var _hitches_25ms := 0
var _hitches_33ms := 0
var _draw_calls_sum := 0.0
var _primitives_sum := 0.0
var _objects_sum := 0.0
var _render_samples := 0

var _fire_timer := 0.0
var _shot_counter := 0
var _shots_fired := 0
var _hits_landed := 0
var _kills_respawned := 0
var _fx_spawns := 0
var _rare_encounters_spawned := 0
var _rare_roster_index := 0
var _rare_respawn_timer := 0.0
var _player_invuln := 0.0
var _captured_frame := false
var _hud_accum := 0.0

func _exit_tree() -> void:
	for tmpl in [_raw_player_template, _raw_enemy_template, _merged_enemy_template]:
		if is_instance_valid(tmpl):
			tmpl.free()
	_raw_player_template = null
	_raw_enemy_template = null
	_merged_enemy_template = null

func _ready() -> void:
	_is_headless = DisplayServer.get_name() == "headless"
	_parse_args()
	if _exiting_early:
		return
	if _scenarios.is_empty():
		var default_cfg := ScenarioConfig.new()
		default_cfg.mode = MODE_COMBAT
		default_cfg.enemies = 60
		default_cfg.duration_sec = 30.0
		default_cfg.warmup_sec = 1.0
		_scenarios.append(default_cfg)

	_configure_display()
	_build_environment_and_arena()
	_prepare_templates()
	_build_hud()
	_start_scenario(0)

func _parse_args() -> void:
	var user_args := OS.get_cmdline_user_args()
	var all_args := OS.get_cmdline_args()
	_cli_summary = " ".join(user_args)

	# Detect Godot engine --resolution WxH if provided so viewport matches window resolution.
	for i in range(all_args.size()):
		var arg := all_args[i]
		if arg == "--resolution" and i + 1 < all_args.size():
			_requested_viewport = _parse_resolution(all_args[i + 1])
		elif arg.begins_with("--resolution="):
			_requested_viewport = _parse_resolution(arg.substr("--resolution=".length()))

	var mode_arg := ""
	var enemies_arg := -1
	var duration_arg := -1.0
	var warmup_arg := -1.0
	var seed_arg := 3414
	var mesh_arg := MESH_RAW
	var chassis_arg := DEFAULT_CHASSIS
	var fx_arg := false
	var rare_arg := false
	var suite_arg := ""
	var write_report_flag := false
	var explicit_report_none := false

	var idx := 0
	while idx < user_args.size():
		var raw := user_args[idx]
		var key := raw
		var val := ""
		var has_val := false
		if raw.contains("="):
			var eq := raw.find("=")
			key = raw.substr(0, eq)
			val = raw.substr(eq + 1)
			has_val = true
		elif idx + 1 < user_args.size() and not user_args[idx + 1].begins_with("--"):
			# Allow --key value syntax for value-taking options.
			if key in ["--mode", "--enemies", "--mesh", "--chassis", "--fx", "--rare", "--duration", "--warmup", "--seed", "--suite", "--report", "--json", "--viewport", "--vsync", "--capture-frame"]:
				idx += 1
				val = user_args[idx]
				has_val = true

		match key:
			"--help", "-h":
				_print_help()
				_exiting_early = true
				get_tree().quit(0)
				return
			"--mode":
				mode_arg = _normalize_mode(val)
				_auto_mode = true
			"--enemies":
				enemies_arg = maxi(1, int(val))
				_auto_mode = true
			"--mesh":
				mesh_arg = _normalize_mesh_mode(val)
				_auto_mode = true
			"--chassis":
				chassis_arg = _normalize_chassis(val)
				_auto_mode = true
			"--fx":
				fx_arg = true if not has_val else _parse_bool(val, false)
				_auto_mode = true
			"--rare":
				rare_arg = true if not has_val else _parse_bool(val, false)
				_auto_mode = true
			"--duration":
				duration_arg = maxf(0.2, float(val))
				_auto_mode = true
			"--warmup":
				warmup_arg = maxf(0.0, float(val))
			"--seed":
				seed_arg = int(val)
			"--merged":
				var use_merged := true if not has_val else _parse_bool(val, false)
				mesh_arg = MESH_MERGED if use_merged else MESH_RAW
				_auto_mode = true
			"--factory":
				var use_factory := true if not has_val else _parse_bool(val, false)
				mesh_arg = MESH_FACTORY if use_factory else MESH_RAW
				_auto_mode = true
			"--suite":
				suite_arg = "core" if not has_val else val.to_lower()
				_auto_mode = true
			"--report":
				if val.to_lower() == "none":
					explicit_report_none = true
					_report_path = ""
				else:
					_report_path = val
				_auto_mode = true
			"--write-report":
				write_report_flag = true
				_auto_mode = true
			"--json":
				_json_path = val
				_auto_mode = true
			"--viewport":
				_requested_viewport = _parse_resolution(val)
			"--1080p":
				_requested_viewport = Vector2i(1920, 1080)
			"--vsync":
				_vsync_pref = val.to_lower()
			"--capture-frame":
				_capture_frame_path = val
			"--auto", "--quit":
				_auto_mode = true
		idx += 1

	var eff_duration := duration_arg if duration_arg > 0.0 else 30.0
	var eff_warmup := warmup_arg if warmup_arg >= 0.0 else (0.5 if _is_headless else 2.0)

	if suite_arg != "":
		var suite_defs: Array[Array] = [
			[MODE_STATIC, 40, MESH_RAW, false, false],
			[MODE_STATIC, 60, MESH_RAW, false, false],
			[MODE_COMBAT, 40, MESH_RAW, false, false],
			[MODE_COMBAT, 60, MESH_RAW, false, false],
			[MODE_COMBAT, 60, MESH_MERGED, false, false],
			[MODE_COMBAT, 60, MESH_FACTORY, false, false],
		]
		if suite_arg in ["030", "0.3.0"]:
			suite_defs = [
				[MODE_COMBAT, 60, MESH_FACTORY, false, false],
				[MODE_COMBAT, 60, MESH_FACTORY, true, false],
				[MODE_COMBAT, 60, MESH_FACTORY, true, true],
			]
		elif suite_arg in ["all", "full"]:
			suite_defs = [
				[MODE_STATIC, 40, MESH_RAW, false, false],
				[MODE_STATIC, 60, MESH_RAW, false, false],
				[MODE_COMBAT, 40, MESH_RAW, false, false],
				[MODE_COMBAT, 60, MESH_RAW, false, false],
				[MODE_COMBAT, 40, MESH_MERGED, false, false],
				[MODE_COMBAT, 60, MESH_MERGED, false, false],
				[MODE_COMBAT, 40, MESH_FACTORY, false, false],
				[MODE_COMBAT, 60, MESH_FACTORY, false, false],
				[MODE_COMBAT, 60, MESH_FACTORY, true, true],
			]
		for item in suite_defs:
			var cfg := ScenarioConfig.new()
			cfg.mode = item[0]
			cfg.enemies = item[1]
			cfg.mesh_mode = item[2]
			cfg.chassis = chassis_arg
			cfg.fx_enabled = bool(item[3])
			cfg.rare_enabled = bool(item[4])
			cfg.duration_sec = eff_duration
			cfg.warmup_sec = eff_warmup
			cfg.seed_val = seed_arg
			_scenarios.append(cfg)
		if _report_path == "" and not explicit_report_none:
			_report_path = "res://bench/REPORT.md"
	elif _auto_mode:
		var cfg := ScenarioConfig.new()
		cfg.mode = mode_arg if mode_arg != "" else MODE_COMBAT
		cfg.enemies = enemies_arg if enemies_arg > 0 else 60
		cfg.mesh_mode = mesh_arg
		cfg.chassis = chassis_arg
		cfg.fx_enabled = fx_arg
		cfg.rare_enabled = rare_arg
		cfg.duration_sec = eff_duration
		cfg.warmup_sec = eff_warmup
		cfg.seed_val = seed_arg
		_scenarios.append(cfg)
		if write_report_flag and _report_path == "" and not explicit_report_none:
			_report_path = "res://bench/REPORT.md"

func _parse_bool(raw: String, fallback: bool) -> bool:
	var lower := raw.strip_edges().to_lower()
	if lower in ["1", "true", "yes", "on"]:
		return true
	if lower in ["0", "false", "no", "off"]:
		return false
	return fallback

func _normalize_mode(raw: String) -> String:
	var lower := raw.to_lower()
	if lower in ["static", "static_showcase", "showcase"]:
		return MODE_STATIC
	return MODE_COMBAT

func _normalize_mesh_mode(raw: String) -> String:
	var lower := raw.to_lower()
	if lower in ["factory", "0.2.0", "batched", "live"]:
		return MESH_FACTORY
	if lower in ["merged", "merge"]:
		return MESH_MERGED
	return MESH_RAW

func _normalize_chassis(raw: String) -> String:
	var trimmed := raw.strip_edges()
	if trimmed in VALID_CHASSIS:
		return trimmed
	var lower := trimmed.to_lower()
	if CHASSIS_ALIASES.has(lower):
		return str(CHASSIS_ALIASES[lower])
	push_warning("Unrecognized --chassis '%s', falling back to %s" % [raw, DEFAULT_CHASSIS])
	return DEFAULT_CHASSIS

func _parse_resolution(raw: String) -> Vector2i:
	var parts := raw.to_lower().split("x")
	if parts.size() == 2:
		var w := int(parts[0])
		var h := int(parts[1])
		if w >= 320 and h >= 240:
			return Vector2i(w, h)
	return Vector2i.ZERO

func _print_help() -> void:
	print("""Glyph Siege C3 Benchmark Harness (game/bench/bench.tscn)
Usage:
  Godot --path game [--resolution 1920x1080] res://bench/bench.tscn -- [options]

Options:
  --mode=static|combat        Run static_showcase or live_combat (default: combat)
  --enemies=40|60             Active enemy count (default: 60)
  --mesh=raw|merged|factory   Mesh pipeline: raw maw.glb (53 surf), merged (7 surf), or 0.2.0 factory.gd (default: raw)
  --merged[=true|false]       Shorthand for --mesh=merged (runtime merged maw.glb)
  --factory[=true|false]      Shorthand for --mesh=factory (0.2.0 factory.gd units: player + 口/刀/甲 mix)
  --chassis=引|光|火|弓       Player chassis in --mesh=factory mode (also: draw|light|fire|bow; default: 引)
  --fx=on|off                 Attach C2-FX fx_director + rail_glow and spawn impact FX on hits/pierces/rare breaks (default: off)
  --rare=on|off               Cycle 0.3.0 rare.gd encounters (奶奶, 熙→区, 雨→鸡) in live_combat + factory mode (default: off)
  --suite[=core|all|030]      Run benchmark matrix (core: baseline 6; all: adds 40 merged/factory + 60 factory fx+rare; 030: 60 factory fx/rare overhead comparison)
  --duration=<sec>            Sample duration per scenario (default: 30)
  --warmup=<sec>              Warmup duration before sampling (default: 2.0, headless: 0.5)
  --seed=<int>                Deterministic RNG seed (default: 3414)
  --viewport=WxH | --1080p    Override viewport render resolution (e.g. 1920x1080)
  --vsync=off|on              Control VSync during windowed runs (default: off in CLI)
  --report=<path|none>        Write Markdown report (default in --suite: res://bench/REPORT.md)
  --write-report              Write res://bench/REPORT.md for single-scenario runs
  --json=<path>               Write structured JSON report
  --capture-frame=<path>      Save a PNG screenshot mid-run (windowed/GPU mode only)
  --auto                      Exit automatically after completing scenario(s)
""")

func _configure_display() -> void:
	if _is_headless:
		return
	var win := get_window()
	if _requested_viewport != Vector2i.ZERO:
		if win:
			win.content_scale_size = _requested_viewport
			win.size = _requested_viewport
		DisplayServer.window_set_size(_requested_viewport)
	if _vsync_pref == "off" or (_vsync_pref == "auto" and _auto_mode):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	elif _vsync_pref == "on":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)

func _make_mat(hex: String, metal := 0.0, rough := 0.5, light := Color.BLACK, power := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.from_string(hex, Color.WHITE)
	m.metallic = metal
	m.roughness = rough
	if light != Color.BLACK:
		m.emission_enabled = true
		m.emission = light
		m.emission_energy_multiplier = power
	return m

func _put_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, surface: Material) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.material_override = surface
	obj.position = pos
	parent.add_child(obj)
	return obj

func _build_environment_and_arena() -> void:
	# Mirror showcase/stage.gd environment & battlefield visuals without modifying showcase/.
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("091524")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("AFCFEB")
	env.ambient_light_energy = 0.48
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("446AA1")
	sky_mat.sky_horizon_color = Color("AEC8D3")
	sky_mat.ground_horizon_color = Color("607287")
	sky_mat.ground_bottom_color = Color("070A13")
	sky.sky_material = sky_mat
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.91
	env.glow_bloom = 0.035
	env.glow_hdr_threshold = 1.18
	env.ssao_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color("264259")
	env.fog_density = 0.009
	env.fog_light_energy = 0.44
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

	_cam = Camera3D.new()
	_cam.fov = 32.0
	add_child(_cam)
	_aim_camera(Vector3.ZERO)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-39.0, -31.0, 0.0)
	sun.light_energy = 1.12
	sun.light_specular = 0.45
	sun.shadow_enabled = true
	add_child(sun)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-52.0, 136.0, 0.0)
	rim.light_color = Color("ABD8FF")
	rim.light_energy = 1.39
	rim.light_specular = 0.12
	add_child(rim)

	_arena_root = Node3D.new()
	_arena_root.name = "Arena"
	add_child(_arena_root)

	var deck := _make_mat("101925", 0.34, 0.64)
	var deck_box := BoxMesh.new()
	deck_box.size = Vector3(2.634, 0.26, 2.634)
	for j in range(-8, 9):
		for i in range(-9, 10):
			_put_mesh(_arena_root, deck_box, Vector3(i * 2.65, -0.23, j * 2.65), deck)

	var ink := _make_mat("182735", 0.5, 0.5)
	var cyan_line := _make_mat("122432", 0.3, 0.5, CYAN, 0.64)
	for radius in [3.8, 7.9, 11.6, 15.7]:
		var outer := TorusMesh.new()
		outer.inner_radius = radius - 0.025
		outer.outer_radius = radius + 0.025
		outer.rings = 96
		outer.ring_segments = 6
		_put_mesh(_arena_root, outer, Vector3(0.0, -0.096, 0.0), ink)

		var glow := TorusMesh.new()
		glow.inner_radius = radius + 0.09 - 0.009
		glow.outer_radius = radius + 0.09 + 0.009
		glow.rings = 96
		glow.ring_segments = 6
		_put_mesh(_arena_root, glow, Vector3(0.0, -0.096, 0.0), cyan_line)

	var long_tick := BoxMesh.new()
	long_tick.size = Vector3(0.03, 0.014, 0.23)
	var short_tick := BoxMesh.new()
	short_tick.size = Vector3(0.03, 0.014, 0.12)
	for j in range(96):
		var a := TAU * float(j) / 96.0
		var is_major := j % 4 == 0
		var tick := _put_mesh(
			_arena_root,
			long_tick if is_major else short_tick,
			Vector3(sin(a) * 8.22, -0.092, cos(a) * 8.22),
			cyan_line if is_major else ink
		)
		tick.rotation.y = a

	_dynamic_root = Node3D.new()
	_dynamic_root.name = "DynamicEntities"
	add_child(_dynamic_root)

	_fx_root = Node3D.new()
	_fx_root.name = "CombatFX"
	add_child(_fx_root)

	_tracer_mat = _make_mat("483713", 0.3, 0.65, GOLD, 2.8)
	_impact_mat = _make_mat("55181C", 0.2, 0.4, RED, 3.2)
	_tracer_mesh = BoxMesh.new()
	_tracer_mesh.size = Vector3(0.075, 0.055, 1.0)
	_impact_mesh = BoxMesh.new()
	_impact_mesh.size = Vector3(0.42, 0.42, 0.42)

func _prepare_templates() -> void:
	_raw_player_template = _load_glyph_template("res://glyph/models/draw.glb", 1.01, -0.30)
	_raw_enemy_template = _load_glyph_template("res://glyph/models/maw.glb", 0.92, 0.0)

	_raw_player_surfaces = _count_mesh_surfaces(_raw_player_template).y

	var raw_stats := _count_mesh_surfaces(_raw_enemy_template)
	_raw_enemy_mesh_nodes = raw_stats.x
	_raw_enemy_surfaces = raw_stats.y

	_merged_enemy_template = _build_merged_template(_raw_enemy_template)
	var merged_stats := _count_mesh_surfaces(_merged_enemy_template)
	_merged_enemy_mesh_nodes = merged_stats.x
	_merged_enemy_surfaces = merged_stats.y

	# Warm up and inspect 0.2.0 GlyphFactory batched meshes (all 7 glyphs) + 0.3.0 rare glyphs.
	_factory_glyph_stats.clear()
	for glyph in ALL_FACTORY_GLYPHS:
		var probe := GlyphFactory.make(glyph)
		var total_stats := _count_mesh_surfaces(probe)
		var armor := probe.get_node_or_null("Chassis/Armor") as MeshInstance3D
		var armor_surfaces := armor.mesh.get_surface_count() if (armor != null and armor.mesh != null) else total_stats.y
		var has_skirt := probe.has_node("Skirt")
		_factory_glyph_stats[glyph] = {
			"mesh_nodes": total_stats.x,
			"armor_surfaces": armor_surfaces,
			"total_surfaces": total_stats.y,
			"has_skirt": has_skirt,
		}
		probe.free()

	_rare_glyph_stats.clear()
	for glyph in RARE_FACTORY_GLYPHS:
		var probe := GlyphFactory.make(glyph)
		var total_stats := _count_mesh_surfaces(probe)
		var armor := probe.get_node_or_null("Chassis/Armor") as MeshInstance3D
		var armor_surfaces := armor.mesh.get_surface_count() if (armor != null and armor.mesh != null) else total_stats.y
		_rare_glyph_stats[glyph] = {
			"mesh_nodes": total_stats.x,
			"armor_surfaces": armor_surfaces,
			"total_surfaces": total_stats.y,
		}
		probe.free()

func _load_glyph_template(path: String, scale_factor: float, x_offset: float) -> Node3D:
	var wrapper := Node3D.new()
	var actor: Node3D = null
	var packed := load(path) as PackedScene
	if packed != null:
		actor = packed.instantiate() as Node3D
	else:
		# Fallback for fresh checkouts where .godot/imported has not been built yet.
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err := doc.append_from_file(ProjectSettings.globalize_path(path), state)
		if err == OK:
			actor = doc.generate_scene(state) as Node3D
	assert(actor != null, "Failed to load read-only glyph asset: " + path)
	wrapper.add_child(actor)
	actor.position.x = x_offset
	actor.scale = Vector3.ONE * scale_factor
	for node in actor.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if m and m.emission_enabled:
				var copy := m.duplicate() as StandardMaterial3D
				copy.emission_energy_multiplier = 3.65
				mi.set_surface_override_material(s, copy)
	return wrapper

func _count_mesh_surfaces(root: Node3D) -> Vector2i:
	var nodes := 0
	var surfaces := 0
	for child in root.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi.mesh != null:
			nodes += 1
			surfaces += mi.mesh.get_surface_count()
	return Vector2i(nodes, surfaces)

func _relative_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

func _material_signature(m: Material) -> String:
	if m == null:
		return "null"
	if m is StandardMaterial3D:
		var sm := m as StandardMaterial3D
		return "std|%s|%.3f|%.3f|%s|%s|%.3f|%d" % [
			sm.albedo_color.to_html(true),
			sm.metallic,
			sm.roughness,
			str(sm.emission_enabled),
			sm.emission.to_html(true),
			sm.emission_energy_multiplier,
			sm.transparency,
		]
	return str(m.get_instance_id())

func _build_merged_template(source_root: Node3D) -> Node3D:
	var tools_by_key: Dictionary = {}
	var mats_by_key: Dictionary = {}
	var key_order: Array[String] = []

	for child in source_root.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi.mesh == null:
			continue
		var rel_xf := _relative_transform(mi, source_root)
		for s in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.get_surface_override_material(s)
			if mat == null:
				mat = mi.mesh.surface_get_material(s)
			var sig := _material_signature(mat)
			if not tools_by_key.has(sig):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				tools_by_key[sig] = st
				mats_by_key[sig] = mat
				key_order.append(sig)
			var target_st := tools_by_key[sig] as SurfaceTool
			target_st.append_from(mi.mesh, s, rel_xf)

	var merged_mesh := ArrayMesh.new()
	for sig in key_order:
		var st := tools_by_key[sig] as SurfaceTool
		var surf_idx := merged_mesh.get_surface_count()
		st.commit(merged_mesh)
		var mat := mats_by_key[sig] as Material
		if mat != null:
			merged_mesh.surface_set_material(surf_idx, mat)

	var wrapper := Node3D.new()
	var merged_instance := MeshInstance3D.new()
	merged_instance.name = "MergedMaw"
	merged_instance.mesh = merged_mesh
	wrapper.add_child(merged_instance)
	return wrapper

func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	add_child(_hud_layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(14, 14)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.06, 0.11, 0.78)
	style.border_color = Color(0.18, 0.45, 0.65, 0.7)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	_hud_layer.add_child(panel)

	_hud_label = Label.new()
	_hud_label.add_theme_font_size_override("font_size", 15)
	_hud_label.add_theme_color_override("font_color", Color(0.90, 0.96, 1.0))
	panel.add_child(_hud_label)

func _aim_camera(focus_xz: Vector3) -> void:
	var target := Vector3(focus_xz.x, 1.02, focus_xz.z)
	_cam.position = Vector3(focus_xz.x, 14.8, focus_xz.z + 17.2)
	_cam.look_at(target, Vector3.UP)

func _clear_scenario_nodes() -> void:
	if is_instance_valid(_active_rare):
		var old_rare := _active_rare
		_active_rare = null
		old_rare.call("retire")
		old_rare.queue_free()
	else:
		_active_rare = null

	if is_instance_valid(_fx_director):
		_fx_director.call("clear")
	_fx_director = null
	_player_rail = null

	for u in _enemies:
		if is_instance_valid(u.root):
			if u.root.is_in_group("mobs"):
				u.root.remove_from_group("mobs")
			u.root.queue_free()
	_enemies.clear()

	for fx in _fx_items:
		if is_instance_valid(fx.node):
			fx.node.queue_free()
	_fx_items.clear()

	for c in _dynamic_root.get_children():
		c.queue_free()
	for c in _fx_root.get_children():
		c.queue_free()
	_player_root = null
	_player_visual = null
	_player_light = null
	_player_halo = null

func _start_scenario(index: int) -> void:
	_scenario_index = index
	_active_cfg = _scenarios[index]
	_clear_scenario_nodes()

	_rng = RandomNumberGenerator.new()
	_rng.seed = _active_cfg.seed_val
	_rare_roster_index = 0
	_rare_respawn_timer = 0.0
	_fx_spawns = 0
	_rare_encounters_spawned = 0

	_spawn_player()
	if _active_cfg.mode == MODE_STATIC:
		_spawn_static_crowd(_active_cfg.enemies, _active_cfg.mesh_mode)
		_spawn_static_tracers()
		_aim_camera(Vector3.ZERO)
	else:
		_spawn_combat_crowd(_active_cfg.enemies, _active_cfg.mesh_mode)
		if _active_cfg.is_rare_active():
			_spawn_next_rare_encounter()
		_aim_camera(_player_root.position)

	_update_active_mesh_stats()
	_active_fire_interval = float(CHASSIS_FIRE_INTERVAL.get(_active_cfg.chassis, FIRE_INTERVAL)) if _active_cfg.mesh_mode == MESH_FACTORY else FIRE_INTERVAL

	_phase = "warmup"
	_warmup_elapsed = 0.0
	_sample_elapsed = 0.0
	_sim_time = 0.0
	_frame_times_ms = PackedFloat64Array()
	_hitches_25ms = 0
	_hitches_33ms = 0
	_draw_calls_sum = 0.0
	_primitives_sum = 0.0
	_objects_sum = 0.0
	_render_samples = 0
	_fire_timer = 0.0
	_shot_counter = 0
	_shots_fired = 0
	_hits_landed = 0
	_kills_respawned = 0
	_fx_spawns = 0
	_player_invuln = 0.0
	_captured_frame = false
	_last_tick_us = Time.get_ticks_usec()

	print("[BENCH] Starting scenario %d/%d: %s (duration=%.1fs, warmup=%.1fs, seed=%d)" % [
		index + 1,
		_scenarios.size(),
		_active_cfg.label(),
		_active_cfg.duration_sec,
		_active_cfg.warmup_sec,
		_active_cfg.seed_val,
	])

func _spawn_player() -> void:
	_player_root = Node3D.new()
	_player_root.name = "PlayerAnchor"
	_dynamic_root.add_child(_player_root)

	var light_col := GOLD
	if _active_cfg.mesh_mode == MESH_FACTORY:
		_player_visual = GlyphFactory.make(_active_cfg.chassis)
		_player_root.add_child(_player_visual)
		if _active_cfg.chassis == "光":
			light_col = CYAN
		elif _active_cfg.chassis == "火":
			light_col = FIRE_ORANGE
	else:
		_player_visual = _raw_player_template.duplicate() as Node3D
		_player_visual.scale = Vector3.ONE * 0.68
		_player_visual.position = Vector3(0.0, 1.3, 0.0)
		_player_visual.rotation = Vector3(-0.48, -0.06, 0.0)
		_player_root.add_child(_player_visual)

	_player_light = OmniLight3D.new()
	_player_light.position = Vector3(0.0, 0.73, 0.1)
	_player_light.light_color = light_col
	_player_light.light_energy = 2.1
	_player_light.omni_range = 3.7
	_player_root.add_child(_player_light)

	var halo_mesh := TorusMesh.new()
	halo_mesh.inner_radius = 1.75 - 0.022
	halo_mesh.outer_radius = 1.75 + 0.022
	halo_mesh.rings = 96
	halo_mesh.ring_segments = 6
	var halo_mat := _make_mat("483713", 0.3, 0.65, light_col, 2.6)
	_player_halo = _put_mesh(_player_root, halo_mesh, Vector3(0.0, -0.07, 0.0), halo_mat)

	if _active_cfg.fx_enabled:
		_fx_director = FxDirector.new() as Node3D
		_fx_director.name = "FxDirector"
		_fx_root.add_child(_fx_director)
		_player_rail = _fx_director.call("attach_rail", _player_root, _active_cfg.chassis)
		if is_instance_valid(_player_rail):
			_player_rail.call("set_charge", 3 if _active_cfg.mode == MODE_STATIC else 1)

func _impact_style_for_chassis() -> String:
	if _active_cfg != null and _active_cfg.mesh_mode == MESH_FACTORY:
		if _active_cfg.chassis == "光":
			return "laser"
		if _active_cfg.chassis == "火":
			return "blast"
	return "hit"

func _trigger_fx_impact(pos: Vector3, style: String, direction: Vector3 = Vector3.ZERO) -> void:
	if _active_cfg == null or not _active_cfg.fx_enabled:
		return
	if not is_instance_valid(_fx_director):
		return
	var spawned: Node3D = _fx_director.call("spawn_impact", pos, style, direction)
	if spawned != null:
		_fx_spawns += 1

func _spawn_next_rare_encounter() -> void:
	if _active_cfg == null or not _active_cfg.is_rare_active():
		return
	if not is_instance_valid(_player_root):
		return
	if is_instance_valid(_active_rare) and bool(_active_rare.get("alive")):
		return
	var rare_glyph := RARE_ROSTER[_rare_roster_index % RARE_ROSTER.size()]
	_rare_roster_index += 1

	var rare := RareEncounter.new() as Node3D
	rare.name = "Rare_%s_%d" % [rare_glyph, _rare_roster_index]
	var angle := _rng.randf_range(0.0, TAU)
	var dist := _rng.randf_range(5.4, 8.2)
	var spawn_x := clampf(_player_root.position.x + cos(angle) * dist, -(ARENA_LIMIT - 1.5), ARENA_LIMIT - 1.5)
	var spawn_z := clampf(_player_root.position.z + sin(angle) * dist, -(ARENA_LIMIT - 1.5), ARENA_LIMIT - 1.5)
	if Vector2(spawn_x - _player_root.position.x, spawn_z - _player_root.position.z).length() < 4.5:
		spawn_x = clampf(-_player_root.position.x * 0.75, -(ARENA_LIMIT - 1.5), ARENA_LIMIT - 1.5)
		spawn_z = clampf(-_player_root.position.z * 0.75, -(ARENA_LIMIT - 1.5), ARENA_LIMIT - 1.5)
	rare.position = Vector3(spawn_x, 0.0, spawn_z)
	_dynamic_root.add_child(rare)
	rare.connect("changed", _on_rare_changed.bind(rare))
	rare.connect("destroyed", _on_rare_finished.bind(rare, true))
	rare.connect("escaped", _on_rare_finished.bind(rare, false))
	rare.connect("contact", _on_rare_contact.bind(rare))
	_active_rare = rare
	rare.call("deploy", rare_glyph, _player_root)
	_rare_encounters_spawned += 1

func _on_rare_changed(_new_glyph: String, rare_node: Node3D) -> void:
	if rare_node != _active_rare or not is_instance_valid(rare_node):
		return
	if _active_cfg != null and _active_cfg.fx_enabled:
		_trigger_fx_impact(rare_node.position + Vector3(0.0, 1.15, 0.0), "evolve", Vector3.UP)
		if is_instance_valid(_player_rail):
			_player_rail.call("trigger_evolve")

func _on_rare_finished(rare_node: Node3D, killed: bool) -> void:
	if rare_node != _active_rare:
		return
	if killed and is_instance_valid(rare_node):
		_kills_respawned += 1
		if _active_cfg != null and _active_cfg.fx_enabled:
			_trigger_fx_impact(rare_node.position + Vector3(0.0, 1.0, 0.0), "blast", Vector3.UP)
	_active_rare = null
	_rare_respawn_timer = RARE_RESPAWN_DELAY

func _on_rare_contact(rare_node: Node3D) -> void:
	if rare_node != _active_rare:
		return
	if _player_invuln <= 0.0:
		_player_invuln = 0.5
		if _active_cfg != null and _active_cfg.fx_enabled and is_instance_valid(_player_root):
			_trigger_fx_impact(_player_root.position + Vector3(0.0, 1.0, 0.0), "block", Vector3.UP)

func _spawn_static_tracers() -> void:
	var halo := _make_mat("483713", 0.3, 0.65, GOLD, 2.6)
	var bar_mesh := BoxMesh.new()
	bar_mesh.size = Vector3(1.56, 0.044, 0.055)
	for i in range(3):
		var dot := Vector3(2.14 + float(i) * 2.13, 1.25, -1.55 - float(i) * 1.59)
		var trail := _put_mesh(_dynamic_root, bar_mesh, dot, halo)
		trail.rotation.y = 0.64

func _pick_factory_enemy_glyph(idx: int) -> String:
	# Realistic 0.2.0 Wave 2/3 battlefield composition: 70% 口 (maw), 20% 刀 (blade), 10% 甲 (elite).
	var slot := idx % 10
	if slot == 9:
		return "甲"
	if slot == 4 or slot == 8:
		return "刀"
	return "口"

func _create_enemy_visual(mesh_mode: String, glyph: String = "口") -> Node3D:
	if mesh_mode == MESH_FACTORY:
		return GlyphFactory.make(glyph)
	var src := _merged_enemy_template if mesh_mode == MESH_MERGED else _raw_enemy_template
	return src.duplicate() as Node3D

func _update_active_mesh_stats() -> void:
	_active_enemy_mix = {}
	var count := maxi(1, _enemies.size())
	if _active_cfg.mesh_mode == MESH_FACTORY:
		_active_player_glyph = _active_cfg.chassis
		var p_stat: Dictionary = _factory_glyph_stats.get(_active_cfg.chassis, {})
		_active_player_surfaces = int(p_stat.get("armor_surfaces", 0))
		for g in FACTORY_ENEMY_GLYPHS:
			_active_enemy_mix[g] = 0
		var nodes_sum := 0
		var armor_surf_sum := 0
		var total_surf_sum := 0
		for u in _enemies:
			_active_enemy_mix[u.glyph] = int(_active_enemy_mix.get(u.glyph, 0)) + 1
			var st: Dictionary = _factory_glyph_stats.get(u.glyph, {})
			nodes_sum += int(st.get("mesh_nodes", 0))
			armor_surf_sum += int(st.get("armor_surfaces", 0))
			total_surf_sum += int(st.get("total_surfaces", 0))
		_active_enemy_mesh_nodes_avg = float(nodes_sum) / float(count)
		_active_enemy_armor_surfaces_avg = float(armor_surf_sum) / float(count)
		_active_enemy_total_surfaces_avg = float(total_surf_sum) / float(count)
		_active_enemy_total_surfaces_sum = total_surf_sum
		_active_enemy_mix_label = "口:%d/刀:%d/甲:%d" % [
			int(_active_enemy_mix.get("口", 0)),
			int(_active_enemy_mix.get("刀", 0)),
			int(_active_enemy_mix.get("甲", 0)),
		]
	else:
		_active_player_glyph = "draw.glb"
		_active_player_surfaces = _raw_player_surfaces
		var is_merged := _active_cfg.mesh_mode == MESH_MERGED
		var nodes := _merged_enemy_mesh_nodes if is_merged else _raw_enemy_mesh_nodes
		var surf := _merged_enemy_surfaces if is_merged else _raw_enemy_surfaces
		_active_enemy_mix = {"maw.glb": _enemies.size()}
		_active_enemy_mix_label = "maw.glb"
		_active_enemy_mesh_nodes_avg = float(nodes)
		_active_enemy_armor_surfaces_avg = float(surf)
		_active_enemy_total_surfaces_avg = float(surf)
		_active_enemy_total_surfaces_sum = surf * _enemies.size()

func _spawn_static_crowd(count: int, mesh_mode: String) -> void:
	var taken: Array[Vector2] = []
	var min_dist := 1.85 if count <= 40 else 1.45
	var attempts := 0
	while taken.size() < count and attempts < 4000:
		attempts += 1
		var pt := Vector2(_rng.randf_range(-12.55, 12.55), _rng.randf_range(-9.8, 7.6))
		if pt.length() < 3.6:
			continue
		if count <= 40 and (absf(pt.x) > 10.4 + pt.y * 0.31 or absf(pt.x + pt.y * 1.34) < 1.35):
			continue
		var clear := true
		for other in taken:
			if other.distance_to(pt) < min_dist:
				clear = false
				break
		if not clear:
			continue
		taken.append(pt)

	# Guarantee exact count even for high enemy counts by placing any remainder on an outer ring.
	var fallback_i := 0
	while taken.size() < count:
		var a := TAU * float(fallback_i) / float(maxi(1, count))
		var r := 12.4 + 0.8 * float(fallback_i % 2)
		taken.append(Vector2(cos(a) * r, sin(a) * r))
		fallback_i += 1

	var is_factory := mesh_mode == MESH_FACTORY
	for idx in range(count):
		var pt := taken[idx]
		var unit := EnemyUnit.new()
		unit.root = Node3D.new()
		unit.root.position = Vector3(pt.x, 0.0, pt.y)
		_dynamic_root.add_child(unit.root)

		unit.is_factory = is_factory
		unit.glyph = _pick_factory_enemy_glyph(idx) if is_factory else "口"
		unit.visual = _create_enemy_visual(mesh_mode, unit.glyph)
		if not is_factory:
			unit.visual.scale = Vector3.ONE * 0.57
			unit.visual.position = Vector3(0.0, 0.93, 0.0)
			unit.visual.rotation = Vector3(-0.37, _rng.randf_range(-0.32, 0.32), 0.06 * sin(float(idx)))
		unit.root.add_child(unit.visual)
		_enemies.append(unit)

func _spawn_combat_crowd(count: int, mesh_mode: String) -> void:
	var is_factory := mesh_mode == MESH_FACTORY
	for idx in range(count):
		var unit := EnemyUnit.new()
		unit.root = Node3D.new()
		unit.root.add_to_group("mobs")
		unit.root.set_meta("bench_unit_index", idx)
		var angle := TAU * float(idx) / float(maxi(1, count)) + _rng.randf_range(-0.08, 0.08)
		var ring_r := _rng.randf_range(6.2, 13.6)
		unit.root.position = Vector3(
			clampf(cos(angle) * ring_r, -ARENA_LIMIT, ARENA_LIMIT),
			0.0,
			clampf(sin(angle) * ring_r, -ARENA_LIMIT, ARENA_LIMIT)
		)
		_dynamic_root.add_child(unit.root)

		unit.is_factory = is_factory
		unit.glyph = _pick_factory_enemy_glyph(idx) if is_factory else "口"
		unit.visual = _create_enemy_visual(mesh_mode, unit.glyph)
		if not is_factory:
			unit.visual.scale = Vector3.ONE * 0.57
			unit.visual.position = Vector3(0.0, 0.93, 0.0)
			unit.visual.rotation = Vector3(-0.32, 0.0, 0.0)
		unit.root.add_child(unit.visual)

		var base_speed := _rng.randf_range(3.1, 4.3)
		if is_factory:
			unit.max_hp = 4 if unit.glyph == "甲" else (2 if unit.glyph == "刀" else 1)
			unit.hp = unit.max_hp
			unit.speed = base_speed * (0.72 if unit.glyph == "甲" else (1.12 if unit.glyph == "刀" else 1.0))
		else:
			unit.max_hp = 2
			unit.hp = 2
			unit.speed = base_speed
		unit.orbit_bias = _rng.randf_range(-0.22, 0.22)
		unit.bob_phase = _rng.randf_range(0.0, TAU)
		_enemies.append(unit)

func _respawn_enemy(unit: EnemyUnit) -> void:
	if unit.root.is_in_group("mobs"):
		unit.root.remove_from_group("mobs")
	var angle := _rng.randf_range(0.0, TAU)
	var radius := _rng.randf_range(11.8, 13.8)
	var spawn_x := clampf(_player_root.position.x + cos(angle) * radius, -ARENA_LIMIT, ARENA_LIMIT)
	var spawn_z := clampf(_player_root.position.z + sin(angle) * radius, -ARENA_LIMIT, ARENA_LIMIT)
	# Ensure respawn is never right on top of the player.
	if Vector2(spawn_x - _player_root.position.x, spawn_z - _player_root.position.z).length() < 6.0:
		spawn_x = clampf(-_player_root.position.x * 0.85, -ARENA_LIMIT, ARENA_LIMIT)
		spawn_z = clampf(-_player_root.position.z * 0.85, -ARENA_LIMIT, ARENA_LIMIT)
	unit.root.position = Vector3(spawn_x, 0.0, spawn_z)
	unit.hp = unit.max_hp
	unit.flash_timer = 0.0
	unit.visual.scale = Vector3.ONE if unit.is_factory else Vector3.ONE * 0.57
	unit.root.add_to_group("mobs")

func _step_combat_simulation(sim_dt: float) -> void:
	_sim_time += sim_dt
	_player_invuln = maxf(0.0, _player_invuln - sim_dt)

	# Smooth deterministic player patrol strictly within arena bounds (-14..14).
	var target_px := clampf(sin(_sim_time * 0.62) * 8.2, -ARENA_LIMIT, ARENA_LIMIT)
	var target_pz := clampf(sin(_sim_time * 1.04) * 5.6, -ARENA_LIMIT, ARENA_LIMIT)
	var prev_pos := _player_root.position
	_player_root.position = Vector3(target_px, 0.0, target_pz)
	var move_vel := (_player_root.position - prev_pos) / maxf(sim_dt, 0.0001)
	if _active_cfg.mesh_mode == MESH_FACTORY:
		# GlyphFactory Hover node manages vertical bobbing on Chassis; apply lean tilt on anchor.
		_player_visual.rotation.z = clampf(-move_vel.x * 0.025, -0.18, 0.18)
	else:
		_player_visual.position.y = 1.3 + 0.045 * sin(_sim_time * 3.1)
		_player_visual.rotation.z = clampf(-move_vel.x * 0.025, -0.18, 0.18)
	_aim_camera(_player_root.position)

	# Enemy chase + lightweight spatial separation to prevent clumping.
	var count := _enemies.size()
	var p_xz := Vector2(_player_root.position.x, _player_root.position.z)
	for i in range(count):
		var u := _enemies[i]
		var pos := u.root.position
		var to_p := Vector2(p_xz.x - pos.x, p_xz.y - pos.z)
		var dist := to_p.length()
		var dir := (to_p / dist) if dist > 0.001 else Vector2(1.0, 0.0)
		var perp := Vector2(-dir.y, dir.x) * u.orbit_bias
		var move_dir := (dir + perp).normalized()

		# Lightweight neighbor push against a deterministic subset (keeps O(N) smooth and realistic).
		var sep := Vector2.ZERO
		for offset in [1, 2, 7, 13]:
			var other := _enemies[(i + offset) % count]
			var delta_v := Vector2(pos.x - other.root.position.x, pos.z - other.root.position.z)
			var d_sq := delta_v.length_squared()
			if d_sq > 0.0001 and d_sq < 2.25:
				sep += delta_v / d_sq * 0.45

		var step := (move_dir * u.speed + sep.limit_length(3.5)) * sim_dt
		pos.x = clampf(pos.x + step.x, -ARENA_LIMIT, ARENA_LIMIT)
		pos.z = clampf(pos.z + step.y, -ARENA_LIMIT, ARENA_LIMIT)
		u.root.position = pos

		if u.is_factory:
			# In 0.2.0, factory glyphs face the camera and Hover handles bobbing while Skirt stays on floor.
			if u.flash_timer > 0.0:
				u.flash_timer = maxf(0.0, u.flash_timer - sim_dt)
				var punch := 1.0 + 0.16 * (u.flash_timer / 0.14)
				u.visual.scale = Vector3.ONE * punch
			else:
				u.visual.scale = Vector3.ONE
		else:
			u.visual.rotation.y = atan2(dir.x, dir.y)
			u.visual.position.y = 0.93 + 0.05 * sin(_sim_time * 4.2 + u.bob_phase)
			if u.flash_timer > 0.0:
				u.flash_timer = maxf(0.0, u.flash_timer - sim_dt)
				var punch := 1.0 + 0.22 * (u.flash_timer / 0.14)
				u.visual.scale = Vector3.ONE * (0.57 * punch)
			else:
				u.visual.scale = Vector3.ONE * 0.57

		if dist < 1.15:
			if _player_invuln <= 0.0:
				_player_invuln = 0.5
			_respawn_enemy(u)

	# Keep 1 active 0.3.0 rare encounter cycling when --rare=on in live_combat + factory mode.
	if _active_cfg.is_rare_active():
		if not is_instance_valid(_active_rare) or not bool(_active_rare.get("alive")):
			_rare_respawn_timer -= sim_dt
			if _rare_respawn_timer <= 0.0:
				_spawn_next_rare_encounter()

	# Weapon firing per CONTRACT.md / 0.2.0 cadence (nearest mob aim, forward 16u, lateral <= 0.55, every 3rd shot pierces up to 3).
	_fire_timer += sim_dt
	while _fire_timer >= _active_fire_interval:
		_fire_timer -= _active_fire_interval
		_fire_weapon_volleys()

	# Update transient combat tracers & hit impacts.
	var fx_i := _fx_items.size() - 1
	while fx_i >= 0:
		var fx := _fx_items[fx_i]
		fx.ttl -= sim_dt
		if fx.ttl <= 0.0:
			if is_instance_valid(fx.node):
				fx.node.queue_free()
			_fx_items.remove_at(fx_i)
		else:
			var frac := fx.ttl / maxf(fx.max_ttl, 0.001)
			fx.node.scale.y = maxf(0.15, frac)
		fx_i -= 1

func _fire_weapon_volleys() -> void:
	var mobs := get_tree().get_nodes_in_group("mobs")
	if mobs.is_empty():
		return

	var origin := _player_root.position
	var nearest: Node3D = null
	var nearest_dist_sq := INF
	for m in mobs:
		var n := m as Node3D
		var dx := n.position.x - origin.x
		var dz := n.position.z - origin.z
		var d_sq := dx * dx + dz * dz
		if d_sq < nearest_dist_sq:
			nearest_dist_sq = d_sq
			nearest = n
	if nearest == null:
		return

	var target_node: Node3D = nearest
	if _active_cfg.is_rare_active() and is_instance_valid(_active_rare) and bool(_active_rare.get("alive")) and not bool(_active_rare.get("guarded")) and (_shot_counter % 2 == 1):
		var r_dx := _active_rare.position.x - origin.x
		var r_dz := _active_rare.position.z - origin.z
		if r_dx * r_dx + r_dz * r_dz <= SHOT_RANGE * SHOT_RANGE:
			target_node = _active_rare

	var aim_2d := Vector2(target_node.position.x - origin.x, target_node.position.z - origin.z)
	if aim_2d.length_squared() < 0.0001:
		aim_2d = Vector2(0.0, -1.0)
	else:
		aim_2d = aim_2d.normalized()
	var aim_3d := Vector3(aim_2d.x, 0.0, aim_2d.y)

	_shot_counter += 1
	_shots_fired += 1
	var max_hits := 3 if (_shot_counter % 3 == 0) else 1

	if _active_cfg.fx_enabled and is_instance_valid(_player_rail):
		if max_hits > 1:
			_player_rail.call("set_charge", 3)
			_player_rail.call("pulse_overload")
		else:
			_player_rail.call("set_charge", _shot_counter % 3)

	var candidates: Array[Dictionary] = []
	for m in mobs:
		var n := m as Node3D
		var rel := Vector2(n.position.x - origin.x, n.position.z - origin.z)
		var proj := rel.dot(aim_2d)
		if proj <= 0.0 or proj > SHOT_RANGE:
			continue
		var lateral := absf(rel.x * aim_2d.y - rel.y * aim_2d.x)
		if lateral <= SHOT_HALF_WIDTH:
			candidates.append({"node": n, "proj": proj})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["proj"] < b["proj"])

	var beam_len := SHOT_RANGE
	var hit_count := mini(max_hits, candidates.size())
	var shot_fx_style := "pierce" if max_hits > 1 else _impact_style_for_chassis()
	for k in range(hit_count):
		var hit_node := candidates[k]["node"] as Node3D
		if not is_instance_valid(hit_node):
			continue
		var unit_idx := int(hit_node.get_meta("bench_unit_index", -1))
		if unit_idx >= 0 and unit_idx < _enemies.size():
			var unit := _enemies[unit_idx]
			_hits_landed += 1
			beam_len = float(candidates[k]["proj"])
			var hit_pos := Vector3(unit.root.position.x, 1.15, unit.root.position.z)
			_spawn_impact_fx(hit_pos)
			if _active_cfg.fx_enabled:
				_trigger_fx_impact(hit_pos, shot_fx_style, aim_3d)
			unit.hp -= 1
			unit.flash_timer = 0.14
			if unit.hp <= 0:
				_kills_respawned += 1
				_respawn_enemy(unit)
		elif hit_node == _active_rare and bool(hit_node.get("alive")):
			_hits_landed += 1
			beam_len = float(candidates[k]["proj"])
			var rare_pos := Vector3(hit_node.position.x, 1.15, hit_node.position.z)
			_spawn_impact_fx(rare_pos)
			var is_guarded := bool(hit_node.get("guarded"))
			if _active_cfg.fx_enabled:
				_trigger_fx_impact(rare_pos, "block" if is_guarded else shot_fx_style, aim_3d)
			hit_node.call("take_hit", 1)

	_spawn_tracer_fx(origin, aim_2d, maxf(2.0, beam_len), max_hits > 1)

func _spawn_tracer_fx(origin: Vector3, dir_2d: Vector2, length: float, piercing: bool) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _tracer_mesh
	mi.material_override = _tracer_mat
	var mid := Vector3(origin.x + dir_2d.x * (length * 0.5), 1.25, origin.z + dir_2d.y * (length * 0.5))
	mi.position = mid
	mi.rotation.y = atan2(dir_2d.x, dir_2d.y)
	mi.scale = Vector3(1.8 if piercing else 1.0, 1.4 if piercing else 1.0, length)
	_fx_root.add_child(mi)
	var item := FxItem.new()
	item.node = mi
	item.ttl = 0.14
	item.max_ttl = 0.14
	_fx_items.append(item)

func _spawn_impact_fx(pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _impact_mesh
	mi.material_override = _impact_mat
	mi.position = pos
	mi.rotation = Vector3(_rng.randf_range(0.0, TAU), _rng.randf_range(0.0, TAU), 0.0)
	_fx_root.add_child(mi)
	var item := FxItem.new()
	item.node = mi
	item.ttl = 0.16
	item.max_ttl = 0.16
	_fx_items.append(item)

func _process(delta: float) -> void:
	if _phase == "done" or _active_cfg == null:
		return

	var now_us := Time.get_ticks_usec()
	var frame_ms := maxf(0.001, float(now_us - _last_tick_us) / 1000.0)
	_last_tick_us = now_us
	var wall_dt := frame_ms / 1000.0

	if _active_cfg.mode == MODE_COMBAT:
		_step_combat_simulation(minf(delta, 0.05))

	if _phase == "warmup":
		_warmup_elapsed += wall_dt
		if _warmup_elapsed >= _active_cfg.warmup_sec:
			_phase = "sampling"
			_sample_elapsed = 0.0
			_frame_times_ms = PackedFloat64Array()
			_hitches_25ms = 0
			_hitches_33ms = 0
			_draw_calls_sum = 0.0
			_primitives_sum = 0.0
			_objects_sum = 0.0
			_render_samples = 0
			_shots_fired = 0
			_hits_landed = 0
			_kills_respawned = 0
			_fx_spawns = 0
			_rare_encounters_spawned = 1 if (_active_cfg.is_rare_active() and is_instance_valid(_active_rare) and bool(_active_rare.get("alive"))) else 0
	elif _phase == "sampling":
		_sample_elapsed += wall_dt
		_frame_times_ms.append(frame_ms)
		if frame_ms > 25.0:
			_hitches_25ms += 1
		if frame_ms > 33.333:
			_hitches_33ms += 1

		_draw_calls_sum += float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		_primitives_sum += float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		_objects_sum += float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
		_render_samples += 1

		if _capture_frame_path != "" and not _captured_frame and not _is_headless and _sample_elapsed >= _active_cfg.duration_sec * 0.5:
			_captured_frame = true
			_capture_current_frame(_capture_frame_path)

		if _sample_elapsed >= _active_cfg.duration_sec:
			_finish_current_scenario()

	_hud_accum += wall_dt
	if not _is_headless and _hud_accum >= 0.2:
		_hud_accum = 0.0
		_update_hud(frame_ms)

func _capture_current_frame(path: String) -> void:
	var tex := get_viewport().get_texture()
	if tex == null:
		return
	var img := tex.get_image()
	if img != null:
		var err := img.save_png(path)
		print("[BENCH] Capture frame -> %s (err=%d)" % [path, err])

func _finish_current_scenario() -> void:
	var result := _compute_scenario_result()
	_results.append(result)
	_print_scenario_summary(result)

	if _scenario_index + 1 < _scenarios.size():
		_start_scenario(_scenario_index + 1)
	elif _auto_mode:
		_phase = "done"
		_finalize_all_runs()
		get_tree().quit(0)
	else:
		# Interactive mode: keep running continuously after logging a completed sample window.
		_start_scenario(_scenario_index)

func _compute_scenario_result() -> Dictionary:
	var n := _frame_times_ms.size()
	var sorted := Array(_frame_times_ms)
	sorted.sort()

	var total_ms := 0.0
	for v in sorted:
		total_ms += float(v)
	var avg_ms := total_ms / float(maxi(1, n))
	var avg_fps := (1000.0 / avg_ms) if avg_ms > 0.0 else 0.0
	var max_ms := float(sorted[n - 1]) if n > 0 else 0.0
	var min_fps := (1000.0 / max_ms) if max_ms > 0.0 else 0.0
	var p95_ms := float(sorted[mini(n - 1, int(floor(float(n) * 0.95)))]) if n > 0 else 0.0
	var p99_ms := float(sorted[mini(n - 1, int(floor(float(n) * 0.99)))]) if n > 0 else 0.0

	var tail_count := maxi(1, int(ceil(float(n) * 0.01)))
	var tail_sum := 0.0
	for i in range(maxi(0, n - tail_count), n):
		tail_sum += float(sorted[i])
	var slow_1pct_ms := tail_sum / float(tail_count)
	var one_pct_low_fps := (1000.0 / slow_1pct_ms) if slow_1pct_ms > 0.0 else 0.0

	var avg_draws := _draw_calls_sum / float(maxi(1, _render_samples))
	var avg_prims := _primitives_sum / float(maxi(1, _render_samples))
	var avg_objs := _objects_sum / float(maxi(1, _render_samples))

	var vp_size := get_viewport().get_visible_rect().size
	var is_1080p := int(round(vp_size.x)) == 1920 and int(round(vp_size.y)) == 1080
	var target_status := "INFO"
	if _is_headless:
		target_status = "UNVERIFIED_HEADLESS"
	elif _active_cfg.mode == MODE_COMBAT and _active_cfg.enemies >= 60 and is_1080p and _sample_elapsed >= 29.5:
		target_status = "PASS" if avg_fps >= TARGET_FPS_60 else "FAIL"
	elif _active_cfg.mode == MODE_COMBAT and _active_cfg.enemies >= 60:
		target_status = "NON_TARGET_CFG (%s)" % ("PASS_FPS" if avg_fps >= TARGET_FPS_60 else "BELOW_55")

	return {
		"mode": _active_cfg.mode,
		"enemies": _active_cfg.enemies,
		"mesh_mode": _active_cfg.mesh_mode,
		"player_chassis": _active_player_glyph,
		"player_surfaces": _active_player_surfaces,
		"enemy_mix": _active_enemy_mix.duplicate(),
		"enemy_mix_label": _active_enemy_mix_label,
		"enemy_mesh_nodes": snappedf(_active_enemy_mesh_nodes_avg, 0.01),
		"enemy_surfaces_per_unit": snappedf(_active_enemy_armor_surfaces_avg, 0.01),
		"enemy_total_surfaces_per_unit": snappedf(_active_enemy_total_surfaces_avg, 0.01),
		"enemy_total_surfaces_crowd": _active_enemy_total_surfaces_sum,
		"seed": _active_cfg.seed_val,
		"warmup_sec": snappedf(_warmup_elapsed, 0.01),
		"duration_sec": snappedf(_sample_elapsed, 0.01),
		"frames": n,
		"avg_fps": snappedf(avg_fps, 0.1),
		"one_percent_low_fps": snappedf(one_pct_low_fps, 0.1),
		"min_fps": snappedf(min_fps, 0.1),
		"avg_frame_ms": snappedf(avg_ms, 0.01),
		"p95_frame_ms": snappedf(p95_ms, 0.01),
		"p99_frame_ms": snappedf(p99_ms, 0.01),
		"max_frame_ms": snappedf(max_ms, 0.01),
		"hitches_25ms": _hitches_25ms,
		"hitches_33ms": _hitches_33ms,
		"avg_draw_calls": snappedf(avg_draws, 0.1),
		"avg_primitives": snappedf(avg_prims, 0.1),
		"avg_objects_in_frame": snappedf(avg_objs, 0.1),
		"combat_shots": _shots_fired,
		"combat_hits": _hits_landed,
		"combat_kills_respawned": _kills_respawned,
		"fx_enabled": _active_cfg.fx_enabled,
		"fx_spawns": _fx_spawns,
		"rare_enabled": _active_cfg.is_rare_active(),
		"rare_encounters_spawned": _rare_encounters_spawned,
		"target_status": target_status,
	}

func _collect_environment_info() -> Dictionary:
	var vp_size := get_viewport().get_visible_rect().size
	var win_size := Vector2i.ZERO if _is_headless else DisplayServer.window_get_size()
	var vsync_str := "n/a (headless)"
	if not _is_headless:
		match DisplayServer.window_get_vsync_mode():
			DisplayServer.VSYNC_DISABLED:
				vsync_str = "disabled"
			DisplayServer.VSYNC_ENABLED:
				vsync_str = "enabled"
			DisplayServer.VSYNC_ADAPTIVE:
				vsync_str = "adaptive"
			DisplayServer.VSYNC_MAILBOX:
				vsync_str = "mailbox"
			_:
				vsync_str = "other"

	var msaa_val := int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", 0))
	var msaa_names := {0: "Disabled", 1: "2x", 2: "4x", 3: "8x"}
	var ver_info := Engine.get_version_info()

	return {
		"timestamp_utc": Time.get_datetime_string_from_system(true) + "Z",
		"os_name": OS.get_name(),
		"os_version": OS.get_version(),
		"cpu_model": OS.get_processor_name(),
		"cpu_threads": OS.get_processor_count(),
		"gpu_adapter": RenderingServer.get_video_adapter_name(),
		"gpu_vendor": RenderingServer.get_video_adapter_vendor(),
		"gpu_api_version": RenderingServer.get_video_adapter_api_version(),
		"rendering_driver": RenderingServer.get_current_rendering_driver_name(),
		"rendering_method": RenderingServer.get_current_rendering_method(),
		"display_server": DisplayServer.get_name(),
		"is_headless": _is_headless,
		"godot_version": str(ver_info.get("string", "unknown")),
		"viewport_resolution": "%dx%d" % [int(round(vp_size.x)), int(round(vp_size.y))],
		"window_resolution": "%dx%d" % [win_size.x, win_size.y],
		"msaa_3d": str(msaa_names.get(msaa_val, str(msaa_val))),
		"vsync": vsync_str,
		"raw_enemy_mesh_nodes": _raw_enemy_mesh_nodes,
		"raw_enemy_surfaces": _raw_enemy_surfaces,
		"merged_enemy_mesh_nodes": _merged_enemy_mesh_nodes,
		"merged_enemy_surfaces": _merged_enemy_surfaces,
		"factory_glyph_stats": _factory_glyph_stats.duplicate(true),
		"rare_glyph_stats": _rare_glyph_stats.duplicate(true),
		"cli_user_args": _cli_summary,
	}

func _format_surf_summary(r: Dictionary) -> String:
	if str(r["mesh_mode"]) == MESH_FACTORY:
		return "%.1f (+1 skirt)" % float(r["enemy_surfaces_per_unit"])
	return "%d" % int(round(float(r["enemy_surfaces_per_unit"])))

func _print_scenario_summary(r: Dictionary) -> void:
	var surf_desc := "%.1f+skirt" % float(r["enemy_surfaces_per_unit"]) if str(r["mesh_mode"]) == MESH_FACTORY else "%d" % int(round(float(r["enemy_surfaces_per_unit"])))
	print("[BENCH_RESULT] mode=%s enemies=%d mesh=%s(chassis=%s,mix=%s,nodes=%.0f,surf=%s) fx=%s(spawns=%d) rare=%s(spawned=%d) dur=%.2fs frames=%d avg_fps=%.1f 1pct_low=%.1f min_fps=%.1f avg_ms=%.2f p99_ms=%.2f max_ms=%.2f hitch25=%d hitch33=%d draws=%.1f prims=%.0f shots=%d hits=%d respawns=%d status=%s" % [
		r["mode"],
		r["enemies"],
		r["mesh_mode"],
		r["player_chassis"],
		r["enemy_mix_label"],
		float(r["enemy_mesh_nodes"]),
		surf_desc,
		"on" if bool(r["fx_enabled"]) else "off",
		int(r["fx_spawns"]),
		"on" if bool(r["rare_enabled"]) else "off",
		int(r["rare_encounters_spawned"]),
		r["duration_sec"],
		r["frames"],
		r["avg_fps"],
		r["one_percent_low_fps"],
		r["min_fps"],
		r["avg_frame_ms"],
		r["p99_frame_ms"],
		r["max_frame_ms"],
		r["hitches_25ms"],
		r["hitches_33ms"],
		r["avg_draw_calls"],
		r["avg_primitives"],
		r["combat_shots"],
		r["combat_hits"],
		r["combat_kills_respawned"],
		r["target_status"],
	])

func _finalize_all_runs() -> void:
	var payload := {
		"environment": _collect_environment_info(),
		"results": _results,
	}
	var json_text := JSON.stringify(payload, "  ")
	print("[BENCH_JSON_BEGIN]")
	print(json_text)
	print("[BENCH_JSON_END]")

	if _json_path != "":
		var jfile := FileAccess.open(_json_path, FileAccess.WRITE)
		if jfile != null:
			jfile.store_string(json_text + "\n")
			jfile.close()
			print("[BENCH] Wrote JSON report: %s" % _json_path)
		else:
			push_error("Failed to open JSON report path: " + _json_path)

	if _report_path != "":
		var md := _build_markdown_report(payload)
		var mfile := FileAccess.open(_report_path, FileAccess.WRITE)
		if mfile != null:
			mfile.store_string(md)
			mfile.close()
			print("[BENCH] Wrote Markdown report: %s" % _report_path)
		else:
			push_error("Failed to open Markdown report path: " + _report_path)

func _build_markdown_report(payload: Dictionary) -> String:
	var env: Dictionary = payload["environment"]
	var rows: Array = payload["results"]
	var lines: PackedStringArray = []

	lines.append("# Glyph Siege — C3 Performance Benchmark Report")
	lines.append("")
	if bool(env["is_headless"]):
		lines.append("> **HEADLESS RUN NOTICE**: Executed with Godot `--headless` (`display_server=headless`). This run verifies scene loading, `static_showcase` vs `live_combat` logic, runtime mesh merging, and CPU-side frame/simulation timing **only**. GPU 1080p FPS, draw calls, and H+12 target (`1080p, 60 enemies, 30s avg >= 55 FPS`) remain **UNVERIFIED** until run with a GPU display on the target Windows test machine.")
		lines.append("")
	else:
		lines.append("> **GPU RENDERING RUN**: Executed with display server `%s` (`%s` / `%s`)." % [env["display_server"], env["gpu_adapter"], env["rendering_method"]])
		lines.append("")

	lines.append("## Environment")
	lines.append("")
	lines.append("| Field | Value |")
	lines.append("|---|---|")
	lines.append("| Timestamp (UTC) | `%s` |" % env["timestamp_utc"])
	lines.append("| OS | `%s %s` |" % [env["os_name"], env["os_version"]])
	lines.append("| CPU | `%s` (%d threads) |" % [env["cpu_model"], env["cpu_threads"]])
	var gpu_desc := "n/a (headless)"
	if str(env["gpu_adapter"]) != "":
		gpu_desc = "%s (%s, API %s)" % [env["gpu_adapter"], env["gpu_vendor"], env["gpu_api_version"]]
	lines.append("| GPU / Adapter | `%s` |" % gpu_desc)
	lines.append("| Renderer / Driver | `%s` / `%s` |" % [env["rendering_method"], env["rendering_driver"]])
	lines.append("| Display Server | `%s` |" % env["display_server"])
	lines.append("| Godot Version | `%s` |" % env["godot_version"])
	lines.append("| Viewport / Window | `%s` / `%s` |" % [env["viewport_resolution"], env["window_resolution"]])
	lines.append("| MSAA 3D / VSync | `%s` / `%s` |" % [env["msaa_3d"], env["vsync"]])
	lines.append("| CLI User Args | `%s` |" % (env["cli_user_args"] if env["cli_user_args"] != "" else "(none)"))
	lines.append("")

	lines.append("## Benchmark Results (Static Showcase vs Live Combat — `raw` / `merged` / `factory` / 0.3.0 FX & Rare)")
	lines.append("")
	lines.append("| Mode | Enemies | Mesh | Units / Mix | FX (Spawns) | Rare (Spawned) | Surf/Enemy | Dur (s) | Frames | Avg FPS | 1% Low FPS | Min FPS | Avg/P99/Max (ms) | Hitches (>25ms / >33.3ms) | Avg Draw Calls | Avg Prims | Combat (Shots/Hits/Respawns) | Status |")
	lines.append("|---|---:|---|---|---|---|---:|---:|---:|---:|---:|---:|---|---:|---:|---:|---|---|")
	var is_headless_run := bool(env["is_headless"])
	var raw_60_combat: Dictionary = {}
	var merged_60_combat: Dictionary = {}
	var factory_60_base: Dictionary = {}
	var factory_60_fx: Dictionary = {}
	var factory_60_fx_rare: Dictionary = {}
	for item in rows:
		var r: Dictionary = item
		var r_fx := bool(r.get("fx_enabled", false))
		var r_rare := bool(r.get("rare_enabled", false))
		if r["mode"] == MODE_COMBAT and int(r["enemies"]) == 60:
			if r["mesh_mode"] == MESH_RAW and not r_fx and not r_rare:
				raw_60_combat = r
			elif r["mesh_mode"] == MESH_MERGED and not r_fx and not r_rare:
				merged_60_combat = r
			elif r["mesh_mode"] == MESH_FACTORY:
				if not r_fx and not r_rare:
					factory_60_base = r
				elif r_fx and not r_rare:
					factory_60_fx = r
				elif r_fx and r_rare:
					factory_60_fx_rare = r
		var combat_col := "—"
		if r["mode"] == MODE_COMBAT:
			combat_col = "%d / %d / %d" % [r["combat_shots"], r["combat_hits"], r["combat_kills_respawned"]]
		var draws_col := "n/a" if is_headless_run else ("%.1f" % r["avg_draw_calls"])
		var prims_col := "n/a" if is_headless_run else ("%.0f" % r["avg_primitives"])
		var units_col := "%s vs %s" % [r["player_chassis"], r["enemy_mix_label"]]
		var fx_col := "`on` (%d)" % int(r.get("fx_spawns", 0)) if r_fx else "`off` (0)"
		var rare_col := "`on` (%d)" % int(r.get("rare_encounters_spawned", 0)) if r_rare else "`off` (0)"
		lines.append("| `%s` | %d | `%s` | `%s` | %s | %s | %s | %.2f | %d | %.1f | %.1f | %.1f | %.2f / %.2f / %.2f | %d / %d | %s | %s | %s | `%s` |" % [
			r["mode"],
			r["enemies"],
			r["mesh_mode"],
			units_col,
			fx_col,
			rare_col,
			_format_surf_summary(r),
			r["duration_sec"],
			r["frames"],
			r["avg_fps"],
			r["one_percent_low_fps"],
			r["min_fps"],
			r["avg_frame_ms"],
			r["p99_frame_ms"],
			r["max_frame_ms"],
			r["hitches_25ms"],
			r["hitches_33ms"],
			draws_col,
			prims_col,
			combat_col,
			r["target_status"],
		])
	lines.append("")

	var raw_surf := maxi(1, int(env["raw_enemy_surfaces"]))
	var merged_surf := int(env["merged_enemy_surfaces"])
	var merged_reduction_pct := 100.0 * float(raw_surf - merged_surf) / float(raw_surf)
	var f_stats: Dictionary = env.get("factory_glyph_stats", {})
	var r_stats: Dictionary = env.get("rare_glyph_stats", {})
	var maw_f := int(f_stats.get("口", {}).get("armor_surfaces", 7))
	var blade_f := int(f_stats.get("刀", {}).get("armor_surfaces", 3))
	var elite_f := int(f_stats.get("甲", {}).get("armor_surfaces", 6))
	var mix60_armor := 42 * maw_f + 12 * blade_f + 6 * elite_f
	var mix60_total := mix60_armor + 60
	var mix60_avg_armor := float(mix60_armor) / 60.0
	var factory_reduction_pct := 100.0 * (float(raw_surf) - mix60_avg_armor) / float(raw_surf)

	lines.append("## Mesh Pipeline & 0.3.0 Overhead Diagnostic (`raw` / `merged` / `factory` / FX / Rare)")
	lines.append("")
	lines.append("- **Raw `maw.glb` (`--mesh=raw`)**: `%d` `MeshInstance3D` nodes, `%d` surfaces/enemy (`%d` surfaces across 60 enemies; dynamic shadows ON)." % [
		env["raw_enemy_mesh_nodes"],
		env["raw_enemy_surfaces"],
		int(env["raw_enemy_surfaces"]) * 60,
	])
	lines.append("- **Runtime Merged (`--mesh=merged` / `--merged`)**: `%d` `MeshInstance3D` node, `%d` surfaces/enemy (`%d` surfaces across 60 enemies, **-%.1f%%** surfaces; dynamic shadows ON)." % [
		env["merged_enemy_mesh_nodes"],
		env["merged_enemy_surfaces"],
		int(env["merged_enemy_surfaces"]) * 60,
		merged_reduction_pct,
	])
	lines.append("- **0.2.0 Batched Factory (`--mesh=factory` / `--factory`, `res://glyph/factory.gd`)**: shared batched `ArrayMesh` per glyph (`口`: `%d`, `刀`: `%d`, `甲`: `%d`; players `弓`: `%d`, `引`: `%d`, `光`: `%d`, `火`: `%d` armor surfaces). Wave 2/3 60-enemy mix (`口:42 / 刀:12 / 甲:6`) averages **%.1f armor surfaces/enemy** (`%d` armor surfaces + `60` unshaded `Skirt` shadow discs = `%d` total, **-%.1f%%** armor surfaces vs raw, with enemy `cast_shadow = OFF`)." % [
		maw_f,
		blade_f,
		elite_f,
		int(f_stats.get("弓", {}).get("armor_surfaces", 8)),
		int(f_stats.get("引", {}).get("armor_surfaces", 8)),
		int(f_stats.get("光", {}).get("armor_surfaces", 6)),
		int(f_stats.get("火", {}).get("armor_surfaces", 6)),
		mix60_avg_armor,
		mix60_armor,
		mix60_total,
		factory_reduction_pct,
	])
	lines.append("- **0.3.0 Combat FX (`--fx=on`, `res://fx/fx_director.gd`) & Rare Encounters (`--rare=on`, `res://specials/rare.gd`)**: attaches `rail_glow.tscn` to player chassis, triggers `impact.tscn` on hits / pierces / rare phase breaks (capped at 32 active), and cycles 1 active rare encounter (`奶奶`: `%d`, `熙`: `%d` -> `区`: `%d`, `雨`: `%d` -> `鸡`: `%d` armor surfaces) alongside the crowd." % [
		int(r_stats.get("奶奶", {}).get("armor_surfaces", 0)),
		int(r_stats.get("熙", {}).get("armor_surfaces", 0)),
		int(r_stats.get("区", {}).get("armor_surfaces", 0)),
		int(r_stats.get("雨", {}).get("armor_surfaces", 0)),
		int(r_stats.get("鸡", {}).get("armor_surfaces", 0)),
	])
	if not is_headless_run and not raw_60_combat.is_empty() and not merged_60_combat.is_empty():
		var fps_delta := float(merged_60_combat["avg_fps"]) - float(raw_60_combat["avg_fps"])
		var draw_delta := float(merged_60_combat["avg_draw_calls"]) - float(raw_60_combat["avg_draw_calls"])
		lines.append("- **60-Enemy `live_combat` Measured Delta (`merged` vs `raw`)**: Avg FPS `%+.1f`, Avg Draw Calls `%+.1f`." % [fps_delta, draw_delta])
	if not is_headless_run and not raw_60_combat.is_empty() and not factory_60_base.is_empty():
		var fps_delta_f := float(factory_60_base["avg_fps"]) - float(raw_60_combat["avg_fps"])
		var draw_delta_f := float(factory_60_base["avg_draw_calls"]) - float(raw_60_combat["avg_draw_calls"])
		lines.append("- **60-Enemy `live_combat` Measured Delta (`factory` vs `raw`)**: Avg FPS `%+.1f`, Avg Draw Calls `%+.1f`." % [fps_delta_f, draw_delta_f])
	if not factory_60_base.is_empty() and not factory_60_fx.is_empty():
		if is_headless_run:
			lines.append("- **0.3.0 FX Overhead (`factory fx=on` vs `fx=off`, headless CPU only)**: FX Spawns `%d`, Avg Frame `%+.2f ms`." % [
				int(factory_60_fx["fx_spawns"]),
				float(factory_60_fx["avg_frame_ms"]) - float(factory_60_base["avg_frame_ms"]),
			])
		else:
			lines.append("- **0.3.0 FX Overhead (`factory fx=on` vs `fx=off`)**: FX Spawns `%d`, Avg FPS `%+.1f`, Avg Frame `%+.2f ms`, Avg Draw Calls `%+.1f`." % [
				int(factory_60_fx["fx_spawns"]),
				float(factory_60_fx["avg_fps"]) - float(factory_60_base["avg_fps"]),
				float(factory_60_fx["avg_frame_ms"]) - float(factory_60_base["avg_frame_ms"]),
				float(factory_60_fx["avg_draw_calls"]) - float(factory_60_base["avg_draw_calls"]),
			])
	if not factory_60_fx.is_empty() and not factory_60_fx_rare.is_empty():
		if is_headless_run:
			lines.append("- **0.3.0 Rare Encounter Overhead (`fx=on, rare=on` vs `fx=on, rare=off`, headless CPU only)**: Rare Spawned `%d`, FX Spawns `%d`, Avg Frame `%+.2f ms`." % [
				int(factory_60_fx_rare["rare_encounters_spawned"]),
				int(factory_60_fx_rare["fx_spawns"]),
				float(factory_60_fx_rare["avg_frame_ms"]) - float(factory_60_fx["avg_frame_ms"]),
			])
		else:
			lines.append("- **0.3.0 Rare Encounter Overhead (`fx=on, rare=on` vs `fx=on, rare=off`)**: Rare Spawned `%d`, FX Spawns `%d`, Avg FPS `%+.1f`, Avg Frame `%+.2f ms`, Avg Draw Calls `%+.1f`." % [
				int(factory_60_fx_rare["rare_encounters_spawned"]),
				int(factory_60_fx_rare["fx_spawns"]),
				float(factory_60_fx_rare["avg_fps"]) - float(factory_60_fx["avg_fps"]),
				float(factory_60_fx_rare["avg_frame_ms"]) - float(factory_60_fx["avg_frame_ms"]),
				float(factory_60_fx_rare["avg_draw_calls"]) - float(factory_60_fx["avg_draw_calls"]),
			])
	if not factory_60_base.is_empty() and not factory_60_fx_rare.is_empty():
		if is_headless_run:
			lines.append("- **0.3.0 Combined Worst-Case Overhead (`fx=on, rare=on` vs `fx=off, rare=off`, headless CPU only)**: FX Spawns `%d`, Rare Spawned `%d`, Avg Frame `%+.2f ms`." % [
				int(factory_60_fx_rare["fx_spawns"]),
				int(factory_60_fx_rare["rare_encounters_spawned"]),
				float(factory_60_fx_rare["avg_frame_ms"]) - float(factory_60_base["avg_frame_ms"]),
			])
		else:
			lines.append("- **0.3.0 Combined Worst-Case Overhead (`fx=on, rare=on` vs `fx=off, rare=off`)**: FX Spawns `%d`, Rare Spawned `%d`, Avg FPS `%+.1f`, Avg Frame `%+.2f ms`, Avg Draw Calls `%+.1f`." % [
				int(factory_60_fx_rare["fx_spawns"]),
				int(factory_60_fx_rare["rare_encounters_spawned"]),
				float(factory_60_fx_rare["avg_fps"]) - float(factory_60_base["avg_fps"]),
				float(factory_60_fx_rare["avg_frame_ms"]) - float(factory_60_base["avg_frame_ms"]),
				float(factory_60_fx_rare["avg_draw_calls"]) - float(factory_60_base["avg_draw_calls"]),
			])
	lines.append("- Source assets (`game/glyph/models/*.glb`), `game/glyph/factory.gd`, `game/fx/`, and `game/specials/rare.gd` are read-only; all benchmarking logic lives strictly inside `game/bench/`.")
	lines.append("")
	return "\n".join(lines) + "\n"

func _update_hud(last_frame_ms: float) -> void:
	if _hud_label == null or _active_cfg == null:
		return
	var avg_fps := 0.0
	if _sample_elapsed > 0.0 and _frame_times_ms.size() > 0:
		avg_fps = float(_frame_times_ms.size()) / _sample_elapsed
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var vp := get_viewport().get_visible_rect().size
	var surf_label := "%.1f+1 skirt" % _active_enemy_armor_surfaces_avg if _active_cfg.mesh_mode == MESH_FACTORY else "%d" % int(round(_active_enemy_armor_surfaces_avg))
	var rare_glyph_now := str(_active_rare.get("glyph")) if (is_instance_valid(_active_rare) and bool(_active_rare.get("alive"))) else "-"
	_hud_label.text = (
		"C3 BENCH | %s (%d/%d)\n" +
		"Phase: %s | Elapsed: %.1f / %.1fs | Viewport: %dx%d\n" +
		"Live: %.1f FPS (%.2f ms) | Avg: %.1f FPS | Hitches >25ms: %d  >33.3ms: %d\n" +
		"Draw Calls: %d | Prims: %d | Enemy Surfaces: %s (%s | %s)\n" +
		"Combat: shots=%d hits=%d respawns=%d | FX: %s(%d) | Rare: %s(%d, now=%s)\n" +
		"Keys: [1]Static40 [2]Static60 [3]Combat40 [4]Combat60 [M]Mesh(%s) [C]Chassis(%s) [F]FX [E]Rare [R]Reset [S]Save [Esc]Quit"
	) % [
		_active_cfg.label(),
		_scenario_index + 1,
		_scenarios.size(),
		_phase,
		_warmup_elapsed if _phase == "warmup" else _sample_elapsed,
		_active_cfg.warmup_sec if _phase == "warmup" else _active_cfg.duration_sec,
		int(round(vp.x)),
		int(round(vp.y)),
		1000.0 / maxf(0.001, last_frame_ms),
		last_frame_ms,
		avg_fps,
		_hitches_25ms,
		_hitches_33ms,
		draws,
		prims,
		surf_label,
		_active_cfg.mesh_mode,
		_active_enemy_mix_label,
		_shots_fired,
		_hits_landed,
		_kills_respawned,
		"on" if _active_cfg.fx_enabled else "off",
		_fx_spawns,
		"on" if _active_cfg.is_rare_active() else "off",
		_rare_encounters_spawned,
		rare_glyph_now,
		_active_cfg.mesh_mode,
		_active_cfg.chassis,
	]

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	match ke.keycode:
		KEY_ESCAPE:
			get_tree().quit(0)
		KEY_1:
			_switch_interactive(MODE_STATIC, 40, _active_cfg.mesh_mode, _active_cfg.chassis, _active_cfg.fx_enabled, _active_cfg.rare_enabled)
		KEY_2:
			_switch_interactive(MODE_STATIC, 60, _active_cfg.mesh_mode, _active_cfg.chassis, _active_cfg.fx_enabled, _active_cfg.rare_enabled)
		KEY_3:
			_switch_interactive(MODE_COMBAT, 40, _active_cfg.mesh_mode, _active_cfg.chassis, _active_cfg.fx_enabled, _active_cfg.rare_enabled)
		KEY_4:
			_switch_interactive(MODE_COMBAT, 60, _active_cfg.mesh_mode, _active_cfg.chassis, _active_cfg.fx_enabled, _active_cfg.rare_enabled)
		KEY_M:
			var next_mesh := MESH_MERGED if _active_cfg.mesh_mode == MESH_RAW else (MESH_FACTORY if _active_cfg.mesh_mode == MESH_MERGED else MESH_RAW)
			_switch_interactive(_active_cfg.mode, _active_cfg.enemies, next_mesh, _active_cfg.chassis, _active_cfg.fx_enabled, _active_cfg.rare_enabled)
		KEY_C:
			var cur_i := VALID_CHASSIS.find(_active_cfg.chassis)
			var next_chassis := VALID_CHASSIS[(cur_i + 1) % VALID_CHASSIS.size()]
			_switch_interactive(_active_cfg.mode, _active_cfg.enemies, MESH_FACTORY, next_chassis, _active_cfg.fx_enabled, _active_cfg.rare_enabled)
		KEY_F:
			_switch_interactive(_active_cfg.mode, _active_cfg.enemies, _active_cfg.mesh_mode, _active_cfg.chassis, not _active_cfg.fx_enabled, _active_cfg.rare_enabled)
		KEY_E:
			var next_rare := not _active_cfg.is_rare_active()
			var next_mode := MODE_COMBAT if next_rare else _active_cfg.mode
			var next_mesh := MESH_FACTORY if next_rare else _active_cfg.mesh_mode
			_switch_interactive(next_mode, _active_cfg.enemies, next_mesh, _active_cfg.chassis, _active_cfg.fx_enabled, next_rare)
		KEY_R:
			_start_scenario(_scenario_index)
		KEY_S:
			if _frame_times_ms.size() > 0:
				_results.append(_compute_scenario_result())
			if _report_path == "":
				_report_path = "res://bench/REPORT.md"
			_finalize_all_runs()

func _switch_interactive(mode: String, enemies: int, mesh_mode: String, chassis: String, fx_enabled: bool = false, rare_enabled: bool = false) -> void:
	var cfg := ScenarioConfig.new()
	cfg.mode = mode
	cfg.enemies = enemies
	cfg.mesh_mode = mesh_mode
	cfg.chassis = chassis
	cfg.fx_enabled = fx_enabled
	cfg.rare_enabled = rare_enabled
	cfg.duration_sec = 30.0
	cfg.warmup_sec = 1.0
	cfg.seed_val = 3414
	_scenarios = [cfg]
	_start_scenario(0)
