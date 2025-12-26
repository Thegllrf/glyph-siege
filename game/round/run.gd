extends CanvasLayer

signal evolved()
signal ended(won: bool)
signal retry()
signal offer()
signal picked(kind: String)

const MAX_HP := 5
const INVULN_DURATION := 0.5
const EVOLVE_KILLS := 8
const EVOLVE_TIME := 45.0
const OFFER_TIME := 90.0
const UPGRADE_KINDS: PackedStringArray = ["speed", "power", "shield"]

const CYAN := Color(0.03, 0.75, 1.0, 1.0)
const GOLD := Color(1.0, 0.48, 0.06, 1.0)
const RED := Color(1.0, 0.043, 0.07, 1.0)
const PANEL_BG := Color(0.055, 0.09, 0.14, 0.88)
const MODAL_BG := Color(0.06, 0.10, 0.16, 0.96)
const PIP_EMPTY := Color(0.10, 0.16, 0.23, 0.92)
const TEXT_MAIN := Color(0.91, 0.96, 1.0, 1.0)
const TEXT_MUTED := Color(0.58, 0.72, 0.84, 1.0)

var round_duration: float = 60.0
var elapsed: float = 0.0
var hp: int = MAX_HP
var max_hp: int = MAX_HP
var kills: int = 0
var invuln_timer: float = 0.0
var shield_active: bool = false
var active: bool = false
var has_evolved: bool = false
var has_ended: bool = false
var won_round: bool = false
var retry_emitted: bool = false
var offer_emitted: bool = false
var offer_open: bool = false
var picked_upgrade: String = ""

var _ui_built: bool = false
var _ui_font: SystemFont
var _flash_alpha: float = 0.0
var _flash_color: Color = RED

var _hud_root: Control
var _damage_flash: ColorRect
var _hp_label: Label
var _hp_pips: Array[Panel] = []
var _hp_pip_styles: Array[StyleBoxFlat] = []
var _shield_badge: PanelContainer
var _timer_label: Label
var _timer_bar: ProgressBar
var _timer_fill_style: StyleBoxFlat
var _glyph_panel: PanelContainer
var _glyph_panel_style: StyleBoxFlat
var _glyph_label: Label
var _glyph_sub_label: Label
var _kills_label: Label
var _upgrade_badge: PanelContainer
var _upgrade_badge_label: Label

var _upgrade_overlay: ColorRect
var _speed_button: Button
var _power_button: Button
var _shield_button: Button

var _end_overlay: ColorRect
var _end_panel: PanelContainer
var _end_panel_style: StyleBoxFlat
var _end_title_label: Label
var _end_stats_label: Label
var _retry_button: Button


func _init() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100
	_build_ui()
	_refresh_ui()


func begin(duration: int) -> void:
	if offer_open and is_inside_tree():
		get_tree().paused = false
	round_duration = maxf(0.0, float(duration))
	elapsed = 0.0
	max_hp = MAX_HP
	hp = MAX_HP
	kills = 0
	invuln_timer = 0.0
	shield_active = false
	active = true
	has_evolved = false
	has_ended = false
	won_round = false
	retry_emitted = false
	offer_emitted = false
	offer_open = false
	picked_upgrade = ""
	_flash_alpha = 0.0
	if _retry_button:
		_retry_button.disabled = false
	_set_upgrade_buttons_disabled(false)
	_refresh_ui()


func add_kill() -> void:
	if not active or has_ended:
		return
	kills += 1
	_try_evolve()
	_refresh_ui()


func hurt(amount: int) -> void:
	if not active or has_ended:
		return
	if amount <= 0:
		return
	if invuln_timer > 0.0:
		return
	if shield_active:
		shield_active = false
		_trigger_flash(CYAN, 0.28)
		_refresh_ui()
		return
	hp = maxi(0, hp - amount)
	invuln_timer = INVULN_DURATION
	_trigger_flash(RED, 0.32)
	if hp <= 0:
		_finish_round(false)
	else:
		_refresh_ui()


func pick(kind: String) -> bool:
	if not active or has_ended:
		return false
	if not offer_open or not picked_upgrade.is_empty():
		return false
	if kind not in UPGRADE_KINDS:
		return false
	picked_upgrade = kind
	offer_open = false
	_set_upgrade_buttons_disabled(true)
	if kind == "shield":
		shield_active = true
	if is_inside_tree():
		get_tree().paused = false
	_refresh_ui()
	picked.emit(kind)
	return true


func choose(kind: String) -> bool:
	return pick(kind)


func request_retry() -> bool:
	if not has_ended or retry_emitted:
		return false
	retry_emitted = true
	if _retry_button:
		_retry_button.disabled = true
	retry.emit()
	return true


func get_remaining_time() -> float:
	return maxf(0.0, round_duration - elapsed)


func get_glyph_name() -> String:
	return "引" if has_evolved else "弓"


func _process(delta: float) -> void:
	_update_visual_effects(delta)
	if not active or has_ended:
		return
	if is_inside_tree() and get_tree().paused:
		return
	if delta <= 0.0:
		return
	if hp <= 0:
		_finish_round(false)
		return
	if invuln_timer > 0.0:
		invuln_timer = maxf(0.0, invuln_timer - delta)
	elapsed += delta
	_try_evolve()
	if has_ended or not active:
		return
	if round_duration > OFFER_TIME and not offer_emitted and elapsed >= OFFER_TIME and elapsed < round_duration:
		_open_offer()
		return
	if elapsed >= round_duration:
		elapsed = round_duration
		if hp <= 0:
			_finish_round(false)
		else:
			_finish_round(true)
		return
	_refresh_ui()


func _unhandled_input(event: InputEvent) -> void:
	if offer_open:
		if event is InputEventKey and event.pressed and not event.echo:
			var key_event := event as InputEventKey
			var handled := false
			if key_event.keycode == KEY_1:
				handled = pick("speed")
			elif key_event.keycode == KEY_2:
				handled = pick("power")
			elif key_event.keycode == KEY_3:
				handled = pick("shield")
			if handled and get_viewport():
				get_viewport().set_input_as_handled()
		return
	if has_ended and not retry_emitted:
		var trigger_retry := false
		if event.is_action_pressed("ui_accept"):
			trigger_retry = true
		elif event is InputEventKey and event.pressed and not event.echo:
			var key_event := event as InputEventKey
			if key_event.keycode == KEY_R:
				trigger_retry = true
		if trigger_retry:
			if request_retry() and get_viewport():
				get_viewport().set_input_as_handled()


func _try_evolve() -> void:
	if has_evolved or not active or has_ended:
		return
	if kills >= EVOLVE_KILLS or elapsed >= EVOLVE_TIME:
		has_evolved = true
		_refresh_ui()
		evolved.emit()


func _open_offer() -> void:
	if offer_emitted or has_ended or not active:
		return
	offer_emitted = true
	offer_open = true
	_set_upgrade_buttons_disabled(false)
	if is_inside_tree():
		get_tree().paused = true
	_refresh_ui()
	if _speed_button and is_inside_tree():
		_speed_button.grab_focus()
	offer.emit()


func _finish_round(won: bool) -> void:
	if has_ended:
		return
	has_ended = true
	active = false
	won_round = won
	offer_open = false
	_refresh_ui()
	if _retry_button and is_inside_tree():
		_retry_button.grab_focus()
	ended.emit(won)


func _trigger_flash(color: Color, alpha: float) -> void:
	_flash_color = color
	_flash_alpha = alpha


func _update_visual_effects(delta: float) -> void:
	if not _ui_built or _damage_flash == null:
		return
	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 1.4)
		_damage_flash.color = Color(_flash_color.r, _flash_color.g, _flash_color.b, _flash_alpha)
	elif _damage_flash.color.a > 0.0:
		_damage_flash.color = Color(_flash_color.r, _flash_color.g, _flash_color.b, 0.0)


func _set_upgrade_buttons_disabled(disabled: bool) -> void:
	if _speed_button:
		_speed_button.disabled = disabled
	if _power_button:
		_power_button.disabled = disabled
	if _shield_button:
		_shield_button.disabled = disabled


func _build_ui() -> void:
	if _ui_built:
		return
	_ui_built = true

	_ui_font = SystemFont.new()
	_ui_font.font_names = PackedStringArray([
		"PingFang SC",
		"Microsoft YaHei",
		"Noto Sans CJK SC",
		"Hiragino Sans GB",
		"Segoe UI",
		"sans-serif",
	])

	_hud_root = Control.new()
	_hud_root.name = "HudRoot"
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_root)

	_damage_flash = ColorRect.new()
	_damage_flash.name = "DamageFlash"
	_damage_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_damage_flash.color = Color(RED.r, RED.g, RED.b, 0.0)
	_hud_root.add_child(_damage_flash)

	_build_top_bar()
	_build_upgrade_overlay()
	_build_end_overlay()


func _build_top_bar() -> void:
	var margin := MarginContainer.new()
	margin.name = "TopMargin"
	margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 8)
	_hud_root.add_child(margin)

	var top_row := HBoxContainer.new()
	top_row.name = "TopRow"
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 20)
	margin.add_child(top_row)

	# Left: HP + Shield card
	var hp_card := PanelContainer.new()
	hp_card.name = "HpCard"
	hp_card.custom_minimum_size = Vector2(310, 82)
	hp_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_card.add_theme_stylebox_override("panel", _make_panel_style(PANEL_BG, CYAN, 2, 10))
	top_row.add_child(hp_card)

	var hp_vbox := VBoxContainer.new()
	hp_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_vbox.add_theme_constant_override("separation", 8)
	hp_card.add_child(hp_vbox)

	var hp_header := HBoxContainer.new()
	hp_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_header.add_theme_constant_override("separation", 10)
	hp_vbox.add_child(hp_header)

	_hp_label = _make_label("HP  5 / 5", 18, TEXT_MAIN)
	_hp_label.name = "HpLabel"
	_hp_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_header.add_child(_hp_label)

	_shield_badge = PanelContainer.new()
	_shield_badge.name = "ShieldBadge"
	_shield_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shield_badge.visible = false
	_shield_badge.add_theme_stylebox_override(
		"panel",
		_make_panel_style(Color(0.03, 0.25, 0.36, 0.95), CYAN, 1, 6, 8, 2)
	)
	hp_header.add_child(_shield_badge)

	var shield_lbl := _make_label("SHIELD 护盾", 13, CYAN)
	_shield_badge.add_child(shield_lbl)

	var pips_row := HBoxContainer.new()
	pips_row.name = "HpPips"
	pips_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pips_row.add_theme_constant_override("separation", 8)
	hp_vbox.add_child(pips_row)

	_hp_pips.clear()
	_hp_pip_styles.clear()
	for i in MAX_HP:
		var pip := Panel.new()
		pip.name = "Pip%d" % (i + 1)
		pip.custom_minimum_size = Vector2(46, 16)
		pip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pip_sb := _make_panel_style(CYAN, CYAN, 1, 4, 0, 0)
		pip.add_theme_stylebox_override("panel", pip_sb)
		pips_row.add_child(pip)
		_hp_pips.append(pip)
		_hp_pip_styles.append(pip_sb)

	# Center spacer + Timer card
	var left_spacer := Control.new()
	left_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(left_spacer)

	var timer_card := PanelContainer.new()
	timer_card.name = "TimerCard"
	timer_card.custom_minimum_size = Vector2(260, 82)
	timer_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_card.add_theme_stylebox_override("panel", _make_panel_style(PANEL_BG, Color(0.24, 0.44, 0.58, 0.9), 2, 10))
	top_row.add_child(timer_card)

	var timer_vbox := VBoxContainer.new()
	timer_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	timer_vbox.add_theme_constant_override("separation", 6)
	timer_card.add_child(timer_vbox)

	_timer_label = _make_label("01:00", 34, TEXT_MAIN)
	_timer_label.name = "TimerLabel"
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_vbox.add_child(_timer_label)

	_timer_bar = ProgressBar.new()
	_timer_bar.name = "TimerBar"
	_timer_bar.custom_minimum_size = Vector2(210, 8)
	_timer_bar.max_value = 1.0
	_timer_bar.value = 0.0
	_timer_bar.show_percentage = false
	_timer_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_bar.add_theme_stylebox_override("background", _make_panel_style(PIP_EMPTY, Color(0.15, 0.25, 0.35, 0.8), 1, 3, 0, 0))
	_timer_fill_style = _make_panel_style(CYAN, CYAN, 0, 3, 0, 0)
	_timer_bar.add_theme_stylebox_override("fill", _timer_fill_style)
	timer_vbox.add_child(_timer_bar)

	var right_spacer := Control.new()
	right_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(right_spacer)

	# Right: Glyph state + Kills card
	var status_card := PanelContainer.new()
	status_card.name = "StatusCard"
	status_card.custom_minimum_size = Vector2(310, 82)
	status_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_card.add_theme_stylebox_override("panel", _make_panel_style(PANEL_BG, CYAN, 2, 10))
	top_row.add_child(status_card)

	var status_row := HBoxContainer.new()
	status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_row.add_theme_constant_override("separation", 14)
	status_card.add_child(status_row)

	_glyph_panel = PanelContainer.new()
	_glyph_panel.name = "GlyphPanel"
	_glyph_panel.custom_minimum_size = Vector2(62, 58)
	_glyph_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glyph_panel_style = _make_panel_style(Color(0.03, 0.16, 0.24, 0.95), CYAN, 2, 8, 6, 2)
	_glyph_panel.add_theme_stylebox_override("panel", _glyph_panel_style)
	status_row.add_child(_glyph_panel)

	_glyph_label = _make_label("弓", 34, CYAN)
	_glyph_label.name = "GlyphLabel"
	_glyph_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_glyph_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_glyph_panel.add_child(_glyph_label)

	var kills_vbox := VBoxContainer.new()
	kills_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kills_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	kills_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kills_vbox.add_theme_constant_override("separation", 4)
	status_row.add_child(kills_vbox)

	var kills_top := HBoxContainer.new()
	kills_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kills_top.add_theme_constant_override("separation", 8)
	kills_vbox.add_child(kills_top)

	_kills_label = _make_label("KILLS  0", 20, TEXT_MAIN)
	_kills_label.name = "KillsLabel"
	_kills_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kills_top.add_child(_kills_label)

	_upgrade_badge = PanelContainer.new()
	_upgrade_badge.name = "UpgradeBadge"
	_upgrade_badge.visible = false
	_upgrade_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_upgrade_badge.add_theme_stylebox_override("panel", _make_panel_style(Color(0.24, 0.14, 0.03, 0.95), GOLD, 1, 6, 8, 2))
	kills_top.add_child(_upgrade_badge)

	_upgrade_badge_label = _make_label("", 12, GOLD)
	_upgrade_badge.add_child(_upgrade_badge_label)

	_glyph_sub_label = _make_label("进化进度  0 / 8  或  45s", 13, TEXT_MUTED)
	_glyph_sub_label.name = "GlyphSubLabel"
	kills_vbox.add_child(_glyph_sub_label)


func _build_upgrade_overlay() -> void:
	_upgrade_overlay = ColorRect.new()
	_upgrade_overlay.name = "UpgradeOverlay"
	_upgrade_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_upgrade_overlay.color = Color(0.02, 0.04, 0.08, 0.78)
	_upgrade_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_upgrade_overlay.visible = false
	_hud_root.add_child(_upgrade_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_upgrade_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "UpgradePanel"
	panel.custom_minimum_size = Vector2(780, 320)
	panel.add_theme_stylebox_override("panel", _make_panel_style(MODAL_BG, GOLD, 2, 14, 28, 24))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	panel.add_child(vbox)

	var title := _make_label("战术改装 · 三选一  (90s)", 28, GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var subtitle := _make_label("战斗已暂停 — 选择一项强化模块后立即继续", 16, TEXT_MUTED)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(subtitle)

	var choices := HBoxContainer.new()
	choices.alignment = BoxContainer.ALIGNMENT_CENTER
	choices.add_theme_constant_override("separation", 18)
	vbox.add_child(choices)

	_speed_button = _make_upgrade_button(
		"SpeedButton",
		"[1]  攻速强化\nSPEED\n\n射击间隔 ×0.75",
		CYAN,
		"speed"
	)
	choices.add_child(_speed_button)

	_power_button = _make_upgrade_button(
		"PowerButton",
		"[2]  火力强化\nPOWER\n\n单发伤害 +1",
		GOLD,
		"power"
	)
	choices.add_child(_power_button)

	_shield_button = _make_upgrade_button(
		"ShieldButton",
		"[3]  护盾模块\nSHIELD\n\n抵消下一次伤害",
		Color(0.25, 0.88, 1.0, 1.0),
		"shield"
	)
	choices.add_child(_shield_button)


func _build_end_overlay() -> void:
	_end_overlay = ColorRect.new()
	_end_overlay.name = "EndOverlay"
	_end_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_overlay.color = Color(0.02, 0.04, 0.07, 0.82)
	_end_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_end_overlay.visible = false
	_hud_root.add_child(_end_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_overlay.add_child(center)

	_end_panel = PanelContainer.new()
	_end_panel.name = "EndPanel"
	_end_panel.custom_minimum_size = Vector2(520, 310)
	_end_panel_style = _make_panel_style(MODAL_BG, GOLD, 2, 14, 32, 26)
	_end_panel.add_theme_stylebox_override("panel", _end_panel_style)
	center.add_child(_end_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 18)
	_end_panel.add_child(vbox)

	_end_title_label = _make_label("防线稳固 · VICTORY", 34, GOLD)
	_end_title_label.name = "EndTitleLabel"
	_end_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_end_title_label)

	_end_stats_label = _make_label("", 18, TEXT_MAIN)
	_end_stats_label.name = "EndStatsLabel"
	_end_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_end_stats_label)

	var btn_center := CenterContainer.new()
	vbox.add_child(btn_center)

	_retry_button = Button.new()
	_retry_button.name = "RetryButton"
	_retry_button.text = "重新开始  RETRY  [Enter / R]"
	_retry_button.custom_minimum_size = Vector2(300, 56)
	_apply_button_style(_retry_button, CYAN, 19)
	_retry_button.pressed.connect(request_retry)
	btn_center.add_child(_retry_button)


func _make_upgrade_button(node_name: String, label_text: String, accent: Color, kind: String) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.text = label_text
	btn.custom_minimum_size = Vector2(224, 168)
	_apply_button_style(btn, accent, 17)
	btn.pressed.connect(pick.bind(kind))
	return btn


func _apply_button_style(btn: Button, accent: Color, font_size: int) -> void:
	btn.add_theme_font_override("font", _ui_font)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", TEXT_MAIN)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", accent)
	btn.add_theme_stylebox_override(
		"normal",
		_make_panel_style(Color(0.08, 0.13, 0.20, 0.95), accent.darkened(0.2), 2, 10, 14, 12)
	)
	btn.add_theme_stylebox_override(
		"hover",
		_make_panel_style(Color(0.11, 0.19, 0.28, 0.98), accent, 2, 10, 14, 12)
	)
	btn.add_theme_stylebox_override(
		"focus",
		_make_panel_style(Color(0.11, 0.19, 0.28, 0.98), accent, 3, 10, 14, 12)
	)
	btn.add_theme_stylebox_override(
		"pressed",
		_make_panel_style(Color(0.05, 0.09, 0.14, 0.98), accent, 2, 10, 14, 12)
	)
	btn.add_theme_stylebox_override(
		"disabled",
		_make_panel_style(Color(0.06, 0.09, 0.13, 0.65), Color(0.25, 0.32, 0.40, 0.6), 1, 10, 14, 12)
	)


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_override("font", _ui_font)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


func _make_panel_style(
	bg: Color,
	border: Color,
	border_width: int = 2,
	radius: int = 8,
	pad_x: int = 14,
	pad_y: int = 10
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _format_time(seconds: float, round_up: bool = true) -> String:
	var clamped := maxi(0, ceili(seconds) if round_up else floori(seconds))
	var mins := clamped / 60
	var secs := clamped % 60
	return "%02d:%02d" % [mins, secs]


func _refresh_ui() -> void:
	if not _ui_built:
		return

	# HP & Shield
	_hp_label.text = "HP  %d / %d" % [hp, max_hp]
	var low_hp := hp <= 1
	_hp_label.add_theme_color_override("font_color", RED if low_hp else TEXT_MAIN)
	_shield_badge.visible = shield_active

	var fill_color := RED if low_hp else CYAN
	if invuln_timer > 0.0:
		fill_color = fill_color.lightened(0.35)
	for i in _hp_pip_styles.size():
		var filled := i < hp
		var pip_sb := _hp_pip_styles[i]
		pip_sb.bg_color = fill_color if filled else PIP_EMPTY
		pip_sb.border_color = fill_color if filled else Color(0.18, 0.28, 0.38, 0.7)

	# Timer
	var remaining := get_remaining_time()
	_timer_label.text = _format_time(remaining, true)
	var timer_color := TEXT_MAIN
	if has_ended:
		timer_color = GOLD if won_round else RED
	elif remaining <= 10.0:
		timer_color = GOLD
	_timer_label.add_theme_color_override("font_color", timer_color)
	var progress := 1.0 if round_duration <= 0.0 else clampf(elapsed / round_duration, 0.0, 1.0)
	_timer_bar.value = progress
	var bar_color := GOLD if has_evolved else CYAN
	if has_ended and not won_round:
		bar_color = RED
	_timer_fill_style.bg_color = bar_color
	_timer_fill_style.border_color = bar_color

	# Glyph & Kills
	_kills_label.text = "KILLS  %d" % kills
	if has_evolved:
		_glyph_label.text = "引"
		_glyph_label.add_theme_color_override("font_color", GOLD)
		_glyph_panel_style.bg_color = Color(0.24, 0.14, 0.03, 0.95)
		_glyph_panel_style.border_color = GOLD
		_glyph_sub_label.text = "已变形  引 · 贯穿模式"
		_glyph_sub_label.add_theme_color_override("font_color", GOLD)
	else:
		_glyph_label.text = "弓"
		_glyph_label.add_theme_color_override("font_color", CYAN)
		_glyph_panel_style.bg_color = Color(0.03, 0.16, 0.24, 0.95)
		_glyph_panel_style.border_color = CYAN
		var left_evolve := maxi(0, ceili(EVOLVE_TIME - elapsed))
		_glyph_sub_label.text = "进化  %d / %d 杀  或  %ds" % [kills, EVOLVE_KILLS, left_evolve]
		_glyph_sub_label.add_theme_color_override("font_color", TEXT_MUTED)

	if picked_upgrade.is_empty():
		_upgrade_badge.visible = false
	else:
		_upgrade_badge.visible = true
		_upgrade_badge_label.text = picked_upgrade.to_upper()

	# Modals
	_upgrade_overlay.visible = offer_open and not has_ended
	_end_overlay.visible = has_ended
	if has_ended:
		var accent := GOLD if won_round else RED
		_end_panel_style.border_color = accent
		_end_title_label.text = "防线稳固 · VICTORY" if won_round else "机体损毁 · DEFEAT"
		_end_title_label.add_theme_color_override("font_color", accent)
		var upgrade_text := "无" if picked_upgrade.is_empty() else picked_upgrade.to_upper()
		var elapsed_display := _format_time(round_duration, false) if won_round else _format_time(elapsed, false)
		_end_stats_label.text = "存活时间  %s / %s\n击杀数  %d    字形  %s\n剩余生命  %d / %d    改装  %s" % [
			elapsed_display,
			_format_time(round_duration, false),
			kills,
			get_glyph_name(),
			hp,
			max_hp,
			upgrade_text,
		]
