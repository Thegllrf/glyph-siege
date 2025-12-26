extends RefCounted
## Only the director owns live units. This table schedules one encounter at a time.
const DRILL := 30
const SURVIVAL := 180
const ROSTER := ["奶奶", "熙", "雨"]
const SURVIVAL_TIMES := [66.0, 106.0, 144.0]

var order: Array = []
var index := 0
var active := ""
var drill := false
var defeated := 0
var next_at := 0.0
var ended := false


func begin(duration: int) -> void:
	drill = duration == DRILL
	order = ROSTER.duplicate() if drill or duration == SURVIVAL else []
	if duration == SURVIVAL:
		order.shuffle()
	index = 0
	defeated = 0
	active = ""
	next_at = 0.65 if drill else SURVIVAL_TIMES[0]
	ended = order.is_empty()


func poll(seconds: float, room_available: bool) -> String:
	if ended or not active.is_empty() or seconds < next_at:
		return ""
	if index >= order.size():
		ended = true
		return ""
	if not room_available:
		return ""
	active = order[index]
	index += 1
	return active


func depart(seconds: float, killed: bool) -> void:
	if active.is_empty():
		return
	if killed:
		defeated += 1
	var gap := 2.8 if active == "奶奶" and killed else 1.4
	next_at = seconds + gap
	if not drill and index < order.size():
		next_at = maxf(next_at, SURVIVAL_TIMES[index])
	active = ""
