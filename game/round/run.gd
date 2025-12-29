extends CanvasLayer

signal evolved()
signal ended(won: bool)
signal retry()
signal round_over(number: int)
signal overran() # The time is over, but not the round.
signal menu_requested()
signal hurt_feedback(blocked: bool)

const Schedule := preload("res://round/schedule.gd")
const Say := preload("res://tongue/say.gd")
const START_HP := 5
const SIEGE_HP := 8 # Ten rounds against a crowd.
const GRACE := 0.5 # Seconds without damage after a hit.
const SIEGE_GRACE := 0.9
const FEE := 88
const EVOLVE_KILLS := 8
const EVOLVE_SECONDS := 45.0
const SIEGE := 480 # The sum of the schedule, with a core to defend.
const EPSILON := 0.000001

var chassis := "車"
var current_glyph: String:
	get:
		return chassis

var duration := 0
var skill_hint := ""
var hp := START_HP
var max_hp := START_HP
var base_hp := START_HP # Before items.
var dodge := 0.0 # Chance to avoid a hit.
var kills := 0
var coins := 0
var balance := 0
var notice := ""
var notice_time := 0.0
var elapsed := 0.0
var upgraded := false
var held := 0 # Rounds survived.
var lives := 0
var core_lost := false
var shields := 0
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
	base_hp = SIEGE_HP if duration == SIEGE else START_HP
	hp = base_hp
	max_hp = base_hp
	dodge = 0.0
	kills = 0
	coins = 0
	balance = 0
	notice = ""
	notice_time = 0.0
	elapsed = 0.0
	upgraded = false
	held = 0
	lives = 0
	core_lost = false
	shields = 0
	finished = false
	settled = false
	endless = false
	skipped = 0.0
	bound = false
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


## The general is down: the victory only waits for his fall, nothing may undo it.
var settled := false
var endless := false # Goes on after the victory, until the mech or the core falls.
var skipped := 0.0 # Seconds left out by early calls and the early victory, less those of extra time.
## A great enemy is on the board: the round goes on after its time until it is down. See siege.gd.
var bound := false


func _is_playing() -> bool:
	return duration > 0 and not finished and not get_tree().paused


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
	var limit := float(Schedule.ends(held + 1) if duration == SIEGE else duration)
	var late := elapsed > limit
	elapsed += delta
	if not bound:
		if late: # The next round begins at its own time. The seconds were played all the same.
			skip(limit - elapsed)
		elapsed = minf(limit, elapsed)
	if previous != int(elapsed) or animating:
		$HUD.queue_redraw()
	if elapsed + EPSILON >= duration and not endless and not bound:
		# Other physics callbacks can still deal lethal damage on this tick.
		elapsed = float(duration)
		_timeout_pending = true
		_resolve_timeout.call_deferred(_run_id)
		return
	if elapsed + EPSILON >= EVOLVE_SECONDS:
		_evolve()
	if bound:
		if elapsed > limit and not late:
			overran.emit()
	elif duration == SIEGE and elapsed + EPSILON >= limit:
		held += 1
		round_over.emit(held)


func _resolve_timeout(run_id: int) -> void:
	if _run_id == run_id and _timeout_pending and not finished:
		held += int(duration == SIEGE)
		_finish(duration != 30 and hp > 0)


## The final boss is down, there is nothing left to wait for. If the clock ended the round first,
## the call can still come after the player went on.
func win_siege() -> void:
	if duration == SIEGE and not finished and not endless and hp > 0:
		held = Schedule.count()
		_finish(true)


## The report of the victory offers it. The break before the next round comes first, as always.
func go_on() -> void:
	if not (finished and won and duration == SIEGE) or _exit_requested:
		return
	endless = true
	finished = false
	settled = false
	skip(Schedule.ends(held) - elapsed)
	get_tree().call_group("report", "queue_free")
	$HUD.refresh_buttons()
	round_over.emit(held)


## Seconds of extra time in this round.
func extra() -> float:
	return maxf(0.0, elapsed - Schedule.ends(held + 1)) if duration == SIEGE and not finished else 0.0


## The clock jumps, the time played does not.
func skip(seconds: float) -> void:
	elapsed += seconds
	skipped += seconds
	$HUD.queue_redraw()


func finish_drill(cleared: bool) -> void:
	if duration == 30 and not finished:
		_finish(cleared and hp > 0)


func announce(text: String) -> void:
	if not _is_playing():
		return
	notice = Say.of(text).replace("\n", " ").strip_edges()
	notice_time = 2.2
	$HUD.queue_redraw()


func collect_fee() -> void:
	if not _is_playing() or coins > 0:
		return
	coins += FEE
	announce(Say.put("医药费 +%d", FEE))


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
	if amount <= 0 or settled or not _is_playing() or invulnerable > EPSILON:
		return
	invulnerable = SIEGE_GRACE if duration == SIEGE else GRACE
	feedback_time = 0.36
	var dodged := dodge > 0.0 and randf() < dodge
	blocked_hit = dodged or shields > 0
	if dodged:
		announce("闪避！")
	elif shields > 0:
		shields -= 1
	else:
		hp = maxi(0, hp - amount)
	$HUD.queue_redraw()
	hurt_feedback.emit(blocked_hit)
	if hp == 0 and lives > 0:
		lives -= 1
		hp = max_hp
		invulnerable = 2.0
		announce("备用机甲已启动")
	elif hp == 0:
		_finish(false)


func lose_core() -> void:
	if settled:
		return
	core_lost = not finished
	_finish(false)


func _finish(victory: bool) -> void:
	if finished:
		return
	won = victory
	finished = true
	_timeout_pending = false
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
	if finished and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		request_exit(true)
	elif finished and won and duration == SIEGE and event.keycode == KEY_E:
		get_viewport().set_input_as_handled()
		go_on()
