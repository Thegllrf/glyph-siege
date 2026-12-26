extends RefCounted
## The difficulties of the ten rounds, and how it goes on after the victory. The first one is the
## game as the tables of director.gd, siege.gd and escort.gd have it.
## early: rounds by which 五行, 炎, 森 and the enemies with a craft of their own come sooner.
## crowd, beat, speed, health, elites: factors on the plan of a round. group, raiders: added to it.
## drop: kills for one token. giant: factor on the health of 死, 將 and 龍.
const LEVELS := [
	{"name": "普通", "early": 0, "crowd": 1.0, "beat": 1.0, "speed": 1.0, "health": 1.0, "elites": 1.0, "group": 0, "raiders": 0, "drop": 12, "giant": 1.0},
	{"name": "困难", "early": 1, "crowd": 1.1, "beat": 0.96, "speed": 1.03, "health": 1.1, "elites": 1.0, "group": 0, "raiders": 0, "drop": 13, "giant": 1.15},
	{"name": "炼狱", "early": 2, "crowd": 1.2, "beat": 0.92, "speed": 1.05, "health": 1.2, "elites": 1.2, "group": 1, "raiders": 0, "drop": 14, "giant": 1.25},
]
const ROUNDS := 10
const FIRST_KIN := 3
const FIRST_ELITES := 4
const MOST := 110 # Enemies that a plan may aim for. The director has room for 120.
## For every round after the tenth.
const HARDER := {"health": 1.15, "giant": 1.25, "crowd": 1.04, "beat": 0.97, "speed": 1.02}
## Health and the damage to the core grow by this factor as well after round 20, when a good mech
## has everything it can buy.
const LATE := 1.12
const NEWS := ["尸群没有尽头，守到最后一刻", "刀阵更密了", "五行大军再度压境", "合围与强攻一起到来"]


## The plan of one round from the ten of the director.
static func plan(rounds: Array, number: int, tier: int) -> Dictionary:
	if tier == 0 and number <= ROUNDS:
		return rounds[number - 1]
	var level: Dictionary = LEVELS[tier]
	var over := maxi(0, number - ROUNDS)
	var result: Dictionary = rounds[mini(number, ROUNDS) - 1].duplicate()
	if over:
		# The numbers of the last round with the shapes of rounds 6 to 10.
		for key: String in ["core", "lanes", "forms", "crests", "knives", "kin"]:
			result[key] = rounds[5 + (number - 1) % 5][key]
	result.crowd = minf(MOST, result.crowd * level.crowd * pow(HARDER.crowd, over))
	result.beat *= level.beat * maxf(0.7, pow(HARDER.beat, over))
	result.speed *= level.speed * minf(1.35, pow(HARDER.speed, over))
	result.group += level.group
	result.raiders += level.raiders + over / 3
	if number >= FIRST_KIN - level.early:
		result.kin = maxf(result.kin, 0.4)
	if number >= FIRST_ELITES - level.early:
		result.elites = maxf(result.elites, 0.08) * level.elites + over * 0.02
	var tough: float = level.health * pow(HARDER.health, over) * late(number)
	result.health = result.health.map(func(points: int) -> int: return roundi(points * tough))
	return result


static func late(number: int) -> float:
	return pow(LATE, maxi(0, number - 2 * ROUNDS))


## Factor on the health of the great enemy of this round.
static func giant(number: int, tier: int) -> float:
	return LEVELS[tier].giant * pow(HARDER.giant, maxi(0, number - ROUNDS))


## The line of the roster of 弩, 冲 and 砲. The fifth and the tenth leave room for the giant and
## the general.
static func craft(number: int, tier: int) -> int:
	if number % ROUNDS == 0:
		return ROUNDS
	return number if number == 5 else mini(ROUNDS - 1, number + LEVELS[tier].early)


## The great enemy of every fifth round. After the victory 龍 takes the place of 死.
static func lord(number: int) -> String:
	if number % ROUNDS == 0:
		return "將"
	return "龍" if number > ROUNDS else "死"


## What the announcement says about a round after the tenth.
static func news(number: int) -> String:
	if number % ROUNDS == 0:
		return "「將」再次出战"
	if number % 5 == 0:
		return "云层里有东西在动，「龍」要来了" if number < 2 * ROUNDS else "「龍」又来了，比上次更硬"
	return NEWS[number % 5 - 1]
