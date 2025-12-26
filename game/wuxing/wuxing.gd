extends Node
## Pure, physics-clock-friendly Five-Element (五行) engine.
## Generative cycle (相生): 木 → 火 → 土 → 金 → 水 → 木
## Countering cycle (相克): 金克木, 木克土, 土克水, 水克火, 火克金

signal element_changed(element: String, resonated: bool)
signal resonance_started(pair: String, duration: float)
signal resonance_ended()

const ELEMENTS: Array[String] = ["木", "火", "土", "金", "水"]
const GENERATES := {
	"木": "火",
	"火": "土",
	"土": "金",
	"金": "水",
	"水": "木",
}
const COUNTERS := {
	"金": "木",
	"木": "土",
	"土": "水",
	"水": "火",
	"火": "金",
}
const COLORS := {
	"金": Color("ffe074"),
	"木": Color("56e88a"),
	"水": Color("4fd8ff"),
	"火": Color("ff5e4d"),
	"土": Color("c78246"),
}
const FALLBACK_COLOR := Color("a4bfcc")
const ENEMY_AFFINITIES := {
	"口": "木",
	"刀": "金",
	"甲": "土",
	"奶奶": "土",
	"熙": "火",
	"区": "火",
	"雨": "水",
	"鸡": "木",
	"回": "水",
	"闪": "金",
	"金": "金",
	"木": "木",
	"水": "水",
	"火": "火",
	"土": "土",
	"炎": "火",
	"森": "木",
}

const COUNTER_MULTIPLIER := 1.35
const RESIST_MULTIPLIER := 0.85
const RESONANCE_FIRE_SCALE := 0.88
const RESONANCE_DAMAGE_BOOST := 1.15
const EPSILON := 0.000001

var current: String = "金"
var switch_cooldown := 1.2
var cooldown_remaining := 0.0
var resonance_duration := 4.0
var resonance_remaining := 0.0
var resonance_count := 0
var last_resonance_pair := ""


func begin(initial := "金") -> void:
	current = initial if initial in ELEMENTS else "金"
	cooldown_remaining = 0.0
	resonance_remaining = 0.0
	resonance_count = 0
	last_resonance_pair = ""


func _physics_process(delta: float) -> void:
	if is_inside_tree() and get_tree().paused:
		return
	step(delta)


func step(delta: float) -> void:
	if delta <= 0.0:
		return
	if is_inside_tree() and get_tree().paused:
		return
	if cooldown_remaining > 0.0:
		cooldown_remaining = maxf(0.0, cooldown_remaining - delta)
		if cooldown_remaining <= EPSILON:
			cooldown_remaining = 0.0
	if resonance_remaining > 0.0:
		resonance_remaining = maxf(0.0, resonance_remaining - delta)
		if resonance_remaining <= EPSILON:
			resonance_remaining = 0.0
			resonance_ended.emit()


func switch_to(target: String) -> bool:
	if not target in ELEMENTS:
		return false
	if cooldown_remaining > 0.0 or target == current:
		return false
	var previous := current
	var resonated := is_generating(previous, target)
	current = target
	cooldown_remaining = maxf(0.0, switch_cooldown)
	if resonated:
		var pair := "%s生%s" % [previous, target]
		last_resonance_pair = pair
		resonance_remaining = maxf(0.0, resonance_duration)
		resonance_count += 1
		resonance_started.emit(pair, resonance_duration)
	element_changed.emit(current, resonated)
	return true


func cycle(step_dir := 1) -> bool:
	var idx := ELEMENTS.find(current)
	if idx == -1:
		idx = 0
	var target: String = ELEMENTS[posmod(idx + step_dir, ELEMENTS.size())]
	return switch_to(target)


func is_resonating() -> bool:
	return resonance_remaining > 0.0


func get_fire_interval_scale() -> float:
	return RESONANCE_FIRE_SCALE if resonance_remaining > 0.0 else 1.0


func get_damage_multiplier(defender_el: String) -> float:
	var mult := damage_multiplier(current, defender_el)
	if resonance_remaining > 0.0:
		mult *= RESONANCE_DAMAGE_BOOST
	return mult


func compute_damage(base_damage: int, defender_el: String) -> int:
	return maxi(1, roundi(base_damage * get_damage_multiplier(defender_el)))


static func is_generating(from_el: String, to_el: String) -> bool:
	return GENERATES.has(from_el) and GENERATES[from_el] == to_el


static func is_countering(attacker_el: String, defender_el: String) -> bool:
	return COUNTERS.has(attacker_el) and COUNTERS[attacker_el] == defender_el


static func damage_multiplier(attacker_el: String, defender_el: String) -> float:
	if is_countering(attacker_el, defender_el):
		return COUNTER_MULTIPLIER
	if is_countering(defender_el, attacker_el):
		return RESIST_MULTIPLIER
	return 1.0


static func element_color(el: String) -> Color:
	return COLORS.get(el, FALLBACK_COLOR)


static func next_generating(el: String) -> String:
	return GENERATES.get(el, "")


static func enemy_affinity(glyph: String) -> String:
	return ENEMY_AFFINITIES.get(glyph, "")


## Element of an enemy character, "" when it has none.
static func element_of(glyph: String) -> String:
	return enemy_affinity(glyph)


## Whole-number damage for small values. Rounds up when countering and down when
## countered, because compute_damage's rounding hides both on 1 to 3 damage.
static func hit(base: int, attacker: String, defender: String) -> int:
	var amount := maxi(1, base)
	if is_countering(attacker, defender):
		return ceili(amount * COUNTER_MULTIPLIER - EPSILON)
	if is_countering(defender, attacker):
		return maxi(1, floori(amount * RESIST_MULTIPLIER + EPSILON))
	return amount
