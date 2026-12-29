extends Control
## Lightweight HUD badge displaying the active Five-Element (五行) state.
## Matches the 1600x900 dark sci-fi palette from game/round/hud.gd.
## Safe in headless mode and performs zero per-frame heap allocations.

const Say := preload("res://tongue/say.gd")
const Wuxing := preload("res://wuxing/wuxing.gd")

const BASE_SIZE := Vector2(180.0, 92.0)
const NOTCH := 11.0
const RING_CENTER := Vector2(46.0, 46.0)
const RING_RADIUS := 26.0
const ARC_SEGMENTS := 32

const INK := Color("061421ef")
const CARD := Color("0c2134")
const EDGE := Color("325067")
const WHITE := Color("f1f8ff")
const MUTED := Color("a4bfcc")
const GOLD := Color("ffc059")
const COOL_MASK := Color(0.02, 0.08, 0.13, 0.65)

const LABEL_IDLE := "五行"
const LABEL_RESONANCE := "相生共鸣"
const LABEL_NEXT := "生 →"

var _wuxing: Node
var _pulse := 0.0
var _animating := false
var _panel_poly := PackedVector2Array()
var _panel_border := PackedVector2Array()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = BASE_SIZE
	size = BASE_SIZE
	_panel_poly.resize(6)
	_panel_border.resize(7)
	_rebuild_panel()


func _ready() -> void:
	resized.connect(_on_resized)
	_rebuild_panel()
	queue_redraw()


func _exit_tree() -> void:
	unbind()


func bind(engine: Node) -> void:
	if _wuxing == engine:
		queue_redraw()
		return
	unbind()
	_wuxing = engine
	if is_instance_valid(_wuxing):
		_wuxing.element_changed.connect(_on_state_changed)
		_wuxing.resonance_started.connect(_on_resonance_started)
		_wuxing.resonance_ended.connect(_on_resonance_ended)
	queue_redraw()


func unbind() -> void:
	if is_instance_valid(_wuxing):
		if _wuxing.element_changed.is_connected(_on_state_changed):
			_wuxing.element_changed.disconnect(_on_state_changed)
		if _wuxing.resonance_started.is_connected(_on_resonance_started):
			_wuxing.resonance_started.disconnect(_on_resonance_started)
		if _wuxing.resonance_ended.is_connected(_on_resonance_ended):
			_wuxing.resonance_ended.disconnect(_on_resonance_ended)
	_wuxing = null
	_animating = false


func _on_resized() -> void:
	_rebuild_panel()
	queue_redraw()


func _on_state_changed(_element: String, _resonated: bool) -> void:
	queue_redraw()


func _on_resonance_started(_pair: String, _duration: float) -> void:
	_pulse = 0.0
	queue_redraw()


func _on_resonance_ended() -> void:
	queue_redraw()


func _rebuild_panel() -> void:
	var w := BASE_SIZE.x
	var h := BASE_SIZE.y
	var n := NOTCH
	_panel_poly[0] = Vector2(n, 0.0)
	_panel_poly[1] = Vector2(w, 0.0)
	_panel_poly[2] = Vector2(w, h - n)
	_panel_poly[3] = Vector2(w - n, h)
	_panel_poly[4] = Vector2(0.0, h)
	_panel_poly[5] = Vector2(0.0, n)
	for i in 6:
		_panel_border[i] = _panel_poly[i]
	_panel_border[6] = _panel_poly[0]


func _process(delta: float) -> void:
	if is_inside_tree() and get_tree().paused:
		return
	if not is_instance_valid(_wuxing):
		if _animating:
			_animating = false
			queue_redraw()
		return
	var active: bool = _wuxing.cooldown_remaining > 0.0 or _wuxing.resonance_remaining > 0.0
	if active:
		_animating = true
		_pulse = fmod(_pulse + delta * 5.0, TAU)
		queue_redraw()
	elif _animating:
		_animating = false
		queue_redraw()


func _draw() -> void:
	var active_el := "金"
	var cd_ratio := 0.0
	var res_ratio := 0.0
	if is_instance_valid(_wuxing):
		active_el = _wuxing.current
		if _wuxing.switch_cooldown > 0.0 and _wuxing.cooldown_remaining > 0.0:
			cd_ratio = clampf(_wuxing.cooldown_remaining / _wuxing.switch_cooldown, 0.0, 1.0)
		if _wuxing.resonance_duration > 0.0 and _wuxing.resonance_remaining > 0.0:
			res_ratio = clampf(_wuxing.resonance_remaining / _wuxing.resonance_duration, 0.0, 1.0)

	var next_el := Wuxing.next_generating(active_el)
	var accent := Wuxing.element_color(active_el)
	var next_color := Wuxing.element_color(next_el)
	var resonating := res_ratio > 0.0

	var scale_vec := Vector2(
		size.x / BASE_SIZE.x if size.x > 0.0 else 1.0,
		size.y / BASE_SIZE.y if size.y > 0.0 else 1.0
	)
	draw_set_transform(Vector2.ZERO, 0.0, scale_vec)

	# Notched dark sci-fi backdrop matching game/round/hud.gd
	draw_colored_polygon(_panel_poly, INK)
	var border_color := accent if resonating else EDGE
	draw_polyline(_panel_border, border_color, 1.5, true)

	# Resonance outer glow halo
	if resonating:
		var shimmer := 0.7 + 0.3 * sin(_pulse)
		draw_circle(RING_CENTER, RING_RADIUS + 8.0, Color(accent, 0.14 * shimmer))
		draw_arc(RING_CENTER, RING_RADIUS + 5.0, 0.0, TAU, ARC_SEGMENTS, Color(GOLD, 0.55 * shimmer), 2.0, true)

	# Active element disc & color ring
	draw_circle(RING_CENTER, RING_RADIUS - 2.0, CARD)
	draw_arc(RING_CENTER, RING_RADIUS, 0.0, TAU, ARC_SEGMENTS, EDGE, 3.0, true)
	var ring_color := Color(accent, 0.45) if cd_ratio > 0.0 else accent
	draw_arc(RING_CENTER, RING_RADIUS, 0.0, TAU, ARC_SEGMENTS, ring_color, 3.0, true)

	# Cooldown arc sweeping clockwise from 12 o'clock
	if cd_ratio > 0.0:
		draw_circle(RING_CENTER, RING_RADIUS - 3.0, COOL_MASK)
		draw_arc(RING_CENTER, RING_RADIUS, -PI * 0.5, -PI * 0.5 + TAU * cd_ratio, ARC_SEGMENTS, WHITE, 3.5, true)

	# Next generative (相生) target pill
	var pill_rect := Rect2(132.0, 34.0, 32.0, 28.0)
	draw_rect(pill_rect, CARD)
	draw_rect(pill_rect, next_color, false, 1.5)

	# Bottom progress bar: resonance remaining, cooldown recovery, or ready line
	var bar_bg := Rect2(84.0, 72.0, 82.0, 5.0)
	draw_rect(bar_bg, EDGE)
	if resonating:
		draw_rect(Rect2(84.0, 72.0, 82.0 * res_ratio, 5.0), GOLD)
	elif cd_ratio > 0.0:
		draw_rect(Rect2(84.0, 72.0, 82.0 * (1.0 - cd_ratio), 5.0), accent)
	else:
		draw_rect(bar_bg, Color(accent, 0.75))

	# Typography (guarded for headless safety)
	var font := get_theme_default_font()
	if font == null:
		return
	var glyph_size := font.get_string_size(active_el, HORIZONTAL_ALIGNMENT_LEFT, -1, 30)
	draw_string(
		font,
		Vector2(RING_CENTER.x - glyph_size.x * 0.5, RING_CENTER.y + 11.0),
		active_el,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		30,
		WHITE if cd_ratio > 0.0 else accent
	)
	var label := Say.of(LABEL_RESONANCE if resonating else LABEL_IDLE)
	draw_string(
		font,
		Vector2(84.0, 26.0),
		label,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		Say.fit(font, label, 16, 90.0, 10),
		GOLD if resonating else MUTED
	)
	label = Say.of(LABEL_NEXT)
	draw_string(font, Vector2(84.0, 54.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, Say.fit(font, label, 16, 44.0, 9), MUTED)
	var next_size := font.get_string_size(next_el, HORIZONTAL_ALIGNMENT_LEFT, -1, 19)
	draw_string(
		font,
		Vector2(pill_rect.get_center().x - next_size.x * 0.5, pill_rect.position.y + 21.0),
		next_el,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		19,
		next_color
	)
