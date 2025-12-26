extends CanvasLayer

signal evolved()
signal ended(won: bool)
signal retry()
signal offer()
signal picked(kind: String)
signal menu_requested()
signal hurt_feedback(blocked: bool)

const MAX_HP := 5
const FEE := 88
const EVOLVE_KILLS := 8
const EVOLVE_SECONDS := 45.0
const OFFER_SECONDS := 90.0
const UPGRADES := ["speed", "power", "shield"]
const EPSILON := 0.000001

var chassis := "車"
var current_glyph: String:
	get:
		return chassis

var duration := 0
var skill_hint := ""
var hp := MAX_HP
var kills := 0
var coins := 0
var balance := 0
var notice := ""
var notice_time := 0.0
var elapsed := 0.0
var upgraded := false
var choosing := false
var chosen := ""
var shield := false
var reserve_shield := false
var finished := false
var won := false
var invulnerable := 0.0
var feedback_time := 0.0
var blocked_hit := false
var evolution_time := 0.0

var _run_id := 0
var _exit_requested := false
var _timeout_pending := false


func begin(seconds: int) -> void:
	_run_id += 1
	duration = maxi(1, seconds)
	skill_hint = ""
	hp = MAX_HP
	kills = 0
	coins = 0
	balance = 0
	notice = ""
	notice_time = 0.0
	elapsed = 0.0
	upgraded = false
	choosing = false
	chosen = ""
	shield = false
	reserve_shield = false
	finished = false
	won = false
	invulnerable = 0.0
	feedback_time = 0.0
	blocked_hit = false
	evolution_time = 0.0
	_exit_requested = false
	_timeout_pending = false
	show()
	$HUD.refresh_buttons()
	$HUD.queue_redraw()


func _is_playing() -> bool:
	return duration > 0 and not finished and not choosing and not get_tree().paused


func _physics_process(delta: float) -> void:
	if not _is_playing() or _timeout_pending:
		return
	var previous := int(elapsed)
	var animating := feedback_time > 0.0 or evolution_time > 0.0 or notice_time > 0.0
	notice_time = maxf(0.0, notice_time - delta)
	if notice_time <= 0.0:
		notice = ""
	invulnerable = maxf(0.0, invulnerable - delta)
	feedback_time = maxf(0.0, feedback_time - delta)
	evolution_time = maxf(0.0, evolution_time - delta)
	elapsed = minf(duration, elapsed + delta)
	if previous != int(elapsed) or animating:
		$HUD.queue_redraw()
	if elapsed + EPSILON >= duration:
		# Other physics callbacks can still deal lethal damage on this tick.
		elapsed = float(duration)
		_timeout_pending = true
		_resolve_timeout.call_deferred(_run_id)
		return
	if elapsed + EPSILON >= EVOLVE_SECONDS:
		_evolve()
	if duration == 180 and chosen.is_empty() and elapsed + EPSILON >= OFFER_SECONDS:
		choosing = true
		$HUD.refresh_buttons()
		offer.emit()


func _resolve_timeout(run_id: int) -> void:
	if _run_id == run_id and _timeout_pending and not finished:
		_finish(duration != 30 and hp > 0)


func finish_drill(cleared: bool) -> void:
	if duration == 30 and not finished:
		_finish(cleared and hp > 0)


func announce(text: String) -> void:
	if not _is_playing():
		return
	notice = text.replace("\n", " ").strip_edges()
	notice_time = 2.2
	$HUD.queue_redraw()


func collect_fee() -> void:
	if not _is_playing() or coins > 0:
		return
	coins += FEE
	announce("医药费 +%d" % FEE)


func add_kill() -> void:
	if not _is_playing():
		return
	kills += 1
	if kills >= EVOLVE_KILLS:
		_evolve()
	$HUD.queue_redraw()


func _evolve() -> void:
	if upgraded:
		return
	upgraded = true
	evolution_time = 2.2
	$HUD.queue_redraw()
	evolved.emit()


func hurt(amount: int) -> void:
	if amount <= 0 or not _is_playing() or invulnerable > EPSILON:
		return
	invulnerable = 0.5
	feedback_time = 0.36
	blocked_hit = shield
	if shield:
		shield = reserve_shield
		reserve_shield = false
	else:
		hp = maxi(0, hp - amount)
	$HUD.queue_redraw()
	hurt_feedback.emit(blocked_hit)
	if hp == 0:
		_finish(false)


func choose(kind: String) -> void:
	if not choosing or finished or not kind in UPGRADES:
		return
	chosen = kind
	if kind == "shield":
		reserve_shield = shield
		shield = true
	choosing = false
	$HUD.refresh_buttons()
	picked.emit(kind)


func _finish(victory: bool) -> void:
	if finished:
		return
	won = victory
	finished = true
	_timeout_pending = false
	choosing = false
	$HUD.refresh_buttons()
	ended.emit(won)


func request_exit(replay: bool) -> void:
	if not finished or _exit_requested:
		return
	_exit_requested = true
	if replay:
		retry.emit()
	else:
		menu_requested.emit()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if choosing and event.keycode in [KEY_1, KEY_2, KEY_3]:
		get_viewport().set_input_as_handled()
		choose(UPGRADES[event.keycode - KEY_1])
	elif finished and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		request_exit(true)
