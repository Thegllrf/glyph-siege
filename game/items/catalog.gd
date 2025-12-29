extends RefCounted
## Everything the shop between two rounds can sell. Texts come from `stats`, so they always match
## the effect.

const Say := preload("res://tongue/say.gd")
const Roster := preload("res://arms/roster.gd")

## All stat keys: name in texts, unit after the number. "%" marks a share (0.1 is 10%).
const KEYS := {
	"damage": ["伤害", "%"],
	"rate": ["射速", "%"],
	"crit": ["暴击率", "%"],
	"pierce": ["穿透目标", ""],
	"blast": ["炮火范围", "%"],
	"fate": ["命格效果触发", "%"],
	"token": ["五行令牌掉落", "%"],
	"lure": ["主行敌人比例", "%"],
	"sale": ["每枚令牌售价", " 文"],
	"burst": ["击破引爆率", "%"],
	"speed": ["移动速度", "%"],
	"dodge": ["闪避率", "%"],
	"max_hp": ["机体耐久上限", ""],
	"heal": ["立即修复机体", ""],
	"mend": ["每回合修复机体", ""],
	"shield": ["每回合护盾", ""],
	"life": ["备用机甲", ""],
	"magnet": ["吸附距离", " 米"],
	"income": ["每回合收入", " 文"],
	"luck": ["运气", "%"],
	"reroll": ["每次歇战免费换货", " 次"], # Only from the strokes, strokes/strokes.gd.
	"core_max": ["核心耐久上限", ""],
	"core_heal": ["立即修复核心", ""],
	"core_mend": ["每回合修复核心", ""],
	"core_guard": ["核心减伤", "%"],
	"charge": ["大招攒气", "%"],
	"edict": ["立即获得天令", ""],
	"edict_round": ["每回合天令", ""],
	"wing": ["僚机「卒」", ""],
	"wing_damage": ["僚机伤害", ""],
	"mechs": ["按 1 到 4 换机甲", null],
	"arm": ["副武器", " 级"], # A second weapon. What a level does is in arms/roster.gd.
}

const ARM_RISE := 0.6

## `price` is the price in round 1. Items without `max` keep the shop filled in long runs.
const ITEMS := {
	# Tier 0: small and simple.
	"whetstone": {"glyph": "磨", "title": "磨刀石", "tier": 0, "price": 45, "stats": {"damage": 0.05}, "max": 4},
	"reed": {"glyph": "簧", "title": "铜簧片", "tier": 0, "price": 45, "stats": {"rate": 0.05}, "max": 4},
	"pupil": {"glyph": "睛", "title": "点睛笔", "tier": 0, "price": 45, "stats": {"crit": 0.05}, "max": 4, "flavor": "最后一笔，留给眼睛"},
	"talisman": {"glyph": "符", "title": "五行符", "tier": 0, "price": 40, "stats": {"token": 0.12}, "max": 5},
	"saltpetre": {"glyph": "硝", "title": "硝石粉", "tier": 0, "price": 40, "stats": {"blast": 0.12, "burst": 0.03}},
	"firecracker": {"glyph": "竹", "title": "爆竹", "tier": 0, "price": 40, "stats": {"burst": 0.06}, "max": 5, "flavor": "响一声，散一片"},
	"cartwheel": {"glyph": "轮", "title": "木轮", "tier": 0, "price": 35, "stats": {"speed": 0.05}, "max": 5},
	"tenon": {"glyph": "榫", "title": "榫卯", "tier": 0, "price": 45, "stats": {"max_hp": 1}, "max": 4, "flavor": "不用一颗钉子"},
	"lacquer": {"glyph": "漆", "title": "补漆", "tier": 0, "price": 25, "stats": {"heal": 2}},
	"clay": {"glyph": "泥", "title": "封泥", "tier": 0, "price": 25, "stats": {"core_heal": 20}},
	"tile": {"glyph": "瓦", "title": "瓦当", "tier": 0, "price": 40, "stats": {"core_max": 15}},
	"lodestone": {"glyph": "磁", "title": "磁石", "tier": 0, "price": 30, "stats": {"magnet": 1}, "max": 3},
	"coin": {"glyph": "钱", "title": "铜钱", "tier": 0, "price": 45, "stats": {"income": 10}, "max": 4},
	"lot": {"glyph": "签", "title": "竹签", "tier": 0, "price": 35, "stats": {"luck": 0.15}, "max": 4},
	"puppet": {"glyph": "影", "title": "皮影", "tier": 0, "price": 40, "stats": {"dodge": 0.04}},
	"hammer": {"glyph": "锤", "title": "铁锤", "tier": 0, "price": 45, "stats": {"damage": 0.1, "rate": -0.04}, "max": 3},
	"drum": {"glyph": "鼓", "title": "战鼓", "tier": 0, "price": 50, "stats": {"rate": 0.08, "speed": -0.04}, "max": 3},
	# Tier 1: a direction, often with a small cost.
	"ink": {"glyph": "墨", "title": "浓墨", "tier": 1, "price": 75, "stats": {"damage": 0.09}, "max": 3},
	"beads": {"glyph": "珠", "title": "连珠", "tier": 1, "price": 75, "stats": {"rate": 0.14, "damage": -0.04}, "max": 3},
	"balance": {"glyph": "星", "title": "定盘星", "tier": 1, "price": 70, "stats": {"crit": 0.08}, "max": 3, "flavor": "差一毫也不算准"},
	"compass": {"glyph": "罗", "title": "罗盘", "tier": 1, "price": 65, "stats": {"lure": 0.2, "magnet": 1}, "max": 3},
	"fuse": {"glyph": "引", "title": "火引", "tier": 1, "price": 70, "stats": {"burst": 0.1, "blast": 0.1}, "max": 3},
	"recruit": {"glyph": "伍", "title": "编伍", "tier": 1, "price": 90, "stats": {"wing": 1}, "max": 4, "flavor": "过河之后，不再后退"},
	"swallow": {"glyph": "燕", "title": "燕子步", "tier": 1, "price": 75, "stats": {"dodge": 0.06, "speed": 0.05}, "max": 3},
	"pawnshop": {"glyph": "当", "title": "当铺", "tier": 1, "price": 70, "stats": {"income": 24, "max_hp": -1}, "max": 2, "flavor": "先押一块甲"},
	"dice": {"glyph": "骰", "title": "骰子", "tier": 1, "price": 55, "stats": {"luck": 0.35, "damage": -0.05}, "max": 2},
	"rattan": {"glyph": "藤", "title": "藤牌", "tier": 1, "price": 80, "stats": {"shield": 1, "speed": -0.05}, "max": 2},
	"abacus": {"glyph": "算", "title": "算盘", "tier": 1, "price": 60, "stats": {"sale": 6}, "max": 2, "flavor": "一枚也不能少算"},
	"incense": {"glyph": "香", "title": "炉香", "tier": 1, "price": 60, "stats": {"charge": 0.2, "core_heal": 10}, "max": 2},
	"masonry": {"glyph": "砌", "title": "砌石", "tier": 1, "price": 65, "stats": {"core_guard": 0.08, "core_mend": 4}, "max": 3},
	"scroll": {"glyph": "诏", "title": "诏书", "tier": 1, "price": 60, "stats": {"edict": 2}},
	# Tier 2: strong, and nearly always at the cost of something else.
	"downpour": {"glyph": "骤", "title": "骤雨", "tier": 2, "price": 120, "stats": {"rate": 0.24, "damage": -0.08}, "max": 2},
	"inkstone": {"glyph": "砚", "title": "端砚", "tier": 2, "price": 120, "stats": {"damage": 0.2, "speed": -0.08}, "max": 2, "flavor": "重，才稳"},
	"finale": {"glyph": "绝", "title": "绝笔", "tier": 2, "price": 115, "stats": {"crit": 0.15, "max_hp": -1}, "max": 2},
	"cycle": {"glyph": "衍", "title": "衍化盘", "tier": 2, "price": 105, "stats": {"fate": 0.4, "damage": -0.08}, "max": 2},
	"awl": {"glyph": "锥", "title": "透骨锥", "tier": 2, "price": 135, "stats": {"pierce": 1, "rate": -0.15}, "max": 2},
	"thunder": {"glyph": "震", "title": "震天雷", "tier": 2, "price": 115, "stats": {"blast": 0.35, "burst": 0.08, "rate": -0.08}, "max": 2},
	"chain": {"glyph": "环", "title": "连环扣", "tier": 2, "price": 115, "stats": {"burst": 0.2, "max_hp": -1}, "max": 2, "flavor": "一环响，环环响"},
	"banner": {"glyph": "旗", "title": "令旗", "tier": 2, "price": 125, "stats": {"wing_damage": 1, "speed": -0.05}, "max": 2},
	"rampart": {"glyph": "城", "title": "城砖", "tier": 2, "price": 110, "stats": {"core_guard": 0.15, "core_mend": 8, "speed": -0.06}, "max": 2},
	"vanish": {"glyph": "遁", "title": "墨遁", "tier": 2, "price": 115, "stats": {"dodge": 0.14, "core_max": -12}, "max": 2},
	"merchant": {"glyph": "商", "title": "行商", "tier": 2, "price": 115, "stats": {"income": 45, "core_max": -12}, "max": 2},
	"adviser": {"glyph": "士", "title": "贴身士", "tier": 2, "price": 110, "stats": {"max_hp": 1, "mend": 1}, "max": 2, "flavor": "不出九宫，寸步不离"},
	# Tier 3: once in a run, sets the way to play.
	"cursive": {"glyph": "草", "title": "狂草", "tier": 3, "price": 185, "stats": {"rate": 0.3, "crit": 0.1, "max_hp": -2}, "max": 1, "flavor": "笔不离纸，人不回头"},
	"marshal": {"glyph": "帅", "title": "帅印", "tier": 3, "price": 190, "stats": {"wing": 2, "wing_damage": 2, "damage": -0.2}, "max": 1},
	"tripod": {"glyph": "鼎", "title": "九鼎", "tier": 3, "price": 175, "stats": {"core_guard": 0.2, "core_max": 40, "core_mend": 10, "speed": -0.08}, "max": 1},
	"wildfire": {"glyph": "燎", "title": "燎原", "tier": 3, "price": 180, "stats": {"burst": 0.3, "blast": 0.25, "core_max": -15}, "max": 1},
	"taiji": {"glyph": "极", "title": "太极图", "tier": 3, "price": 175, "stats": {"fate": 0.6, "token": 0.3, "max_hp": -1}, "max": 1, "flavor": "生生不息"},
	"decree": {"glyph": "敕", "title": "敕令", "tier": 3, "price": 165, "stats": {"edict_round": 1, "edict": 1}, "max": 1},
	"double": {"glyph": "替", "title": "替身", "tier": 3, "price": 165, "stats": {"life": 1, "dodge": 0.08}, "max": 1},
	"type": {"glyph": "活", "title": "活字印", "tier": 3, "price": 190, "stats": {"mechs": 3}, "max": 1, "flavor": "拆开重排，又是一个字"},
	# Second weapons: every purchase is a level. The price and the tier are those of the first one.
	"bolt": {"glyph": "雷", "title": "引雷针", "tier": 1, "price": 65, "stats": {"arm": 1}, "max": 3},
	"moon": {"glyph": "月", "title": "月牙刃", "tier": 1, "price": 65, "stats": {"arm": 1}, "max": 3},
	"arrow": {"glyph": "箭", "title": "箭匣", "tier": 1, "price": 65, "stats": {"arm": 1}, "max": 3},
}


static func is_arm(id: String) -> bool:
	return ITEMS[id].stats.has("arm")


## Each level of a second weapon costs more than the one before it.
static func price(id: String, owned: int) -> float:
	return ITEMS[id].price * (1.0 + ARM_RISE * owned if is_arm(id) else 1.0)


static func tier(id: String, owned: int) -> int:
	return mini(3, ITEMS[id].tier + owned) if is_arm(id) else ITEMS[id].tier


## One line for each stat of an item, in the order of the catalogue. For a second weapon what the next
## level changes for somebody who owns so many.
static func lines(id: String, owned := 0) -> Array[Dictionary]:
	if is_arm(id):
		return Roster.lines(id, owned)
	var result: Array[Dictionary] = []
	var stats: Dictionary = ITEMS[id].stats
	for key: String in stats:
		var text := Say.of(KEYS[key][0])
		if KEYS[key][1] != null: # Otherwise the words say it all.
			text += " " + amount(key, stats[key])
		result.append({"text": text, "good": stats[key] > 0})
	return result


## The effect of something that is owned: of one piece, or of the level of a second weapon.
static func effect(id: String, owned: int) -> Array[Dictionary]:
	return Roster.state(id, owned) if is_arm(id) else lines(id)


## "+12%", "−1", "+24 文". Also right for sums over several items.
static func amount(key: String, value: float) -> String:
	var unit: String = KEYS[key][1]
	var number := roundi(absf(value) * (100 if unit == "%" else 1))
	return ("−" if value < 0 else "+") + str(number) + Say.of(unit)
