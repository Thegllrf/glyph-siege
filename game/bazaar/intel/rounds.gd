extends RefCounted
## One page per siege round. The emblem illustrates a threat, not a live spawn:
## the wave director rotates elements and can choose different elite glyphs.
const PAGES := [
	{
		"glyph": "尸", "title": "守住太极", "threat": "尸群纵队",
		"tell": "雷达上红点追你，粉点直奔核心",
		"tactic": "青环是核心，绕它走，先拦粉点",
		"secondary": "机体和核心都要保住，别站着挨炮",
	},
	{
		"glyph": "刀", "title": "迎面突刺", "threat": "突击刀阵",
		"tell": "刀停步亮出红线，随后沿线冲刺",
		"tactic": "看到红线就横移，别顺着红线后退",
		"secondary": "按 1 换車，让剑气斩中前后两台",
	},
	{
		"glyph": "木", "title": "五行初阵", "threat": "五行敌军",
		"tell": "同一批五行敌人带着相同的字",
		"tactic": "看字切换克制属性，遇木按 Z 切金",
		"secondary": "捡令牌前切成同属性，能收双份",
	},
	{
		"glyph": "弩", "title": "两翼夹击", "threat": "远射弩手",
		"tell": "弩的红线先跟着你转，停住后放箭",
		"tactic": "等红线停住再横移，别把箭引向核心",
		"secondary": "精英直奔核心，用水克炎、金克森",
	},
	{
		"glyph": "死", "title": "巨敌攻城", "threat": "巨型「死」",
		"tell": "巨敌逼近核心后，每隔三秒重砸一次",
		"tactic": "靠近巨敌自动瞄准，避开预警圈",
		"secondary": "尸群合围时，朝棋盘中央找缺口",
	},
	{
		"glyph": "砲", "title": "双线炮火", "threat": "远程砲手",
		"tell": "砲会预判走向，炮弹落地前先亮圈",
		"tactic": "变向走出落点，逼近砲手迫使它后撤",
		"secondary": "两路敌军攻核，别追着砲手跑远",
	},
	{
		"glyph": "冲", "title": "重甲撞阵", "threat": "攻城甲车",
		"tell": "「冲」在核心前蓄力，撞击后倒退再冲",
		"tactic": "绕到侧后方，正面装甲只受一点伤害",
		"secondary": "趁它倒退时追击，留心刀阵的红线",
	},
	{
		"glyph": "森", "title": "五行压境", "threat": "五行大军",
		"tell": "五行大军排成横队，随后又从四面合围",
		"tactic": "先拦攻核的精英，见森切金，见炎切水",
		"secondary": "被围时先找缺口，别为追彩蛋离开核心",
	},
	{
		"glyph": "炎", "title": "内外夹攻", "threat": "攻核精英",
		"tell": "敌军合围的同时，另一队正面攻核",
		"tactic": "向核心一侧突围，切克制属性打精英",
		"secondary": "有天令就靠近敌群，按 G 释放「滅」",
	},
	{
		"glyph": "將", "title": "决战敌将", "threat": "敌将「將」",
		"tell": "敌将先落令，随后横扫棋路，最后放火环",
		"tactic": "避开亮起的棋路，从火环缺口穿过",
		"secondary": "击倒敌将或守到回合结束都能获胜",
	},
]


static func page(number: int) -> Dictionary:
	return PAGES[clampi(number, 1, PAGES.size()) - 1].duplicate()
