extends RefCounted
## Made-up shop states for the preview and the test. The real items come from the caller.

const STATS := ["伤害", "射速", "暴击", "穿透", "爆炸范围", "克制加成", "移动速度", "闪避", "生命上限", "每回合回血", "护盾", "拾取范围", "幸运", "核心减伤"]


static func line(text: String, good := true) -> Dictionary:
	return {"text": text, "good": good}


static func offer(id: String, title: String, tier: int, price: int, lines: Array, owned := 0, most := 0) -> Dictionary:
	return {"id": id, "glyph": id, "title": title, "tier": tier, "lines": lines, "price": price,
		"locked": false, "sold": false, "owned": owned, "max": most}


static func offers() -> Array:
	return [
		offer("钉", "铁钉弹", 0, 24, [line("伤害 +8%")]),
		offer("履", "草上履", 0, 30, [line("移动速度 +10%"), line("生命上限 −1", false)], 1),
		offer("镜", "照妖镜", 1, 58, [line("暴击率 +12%"), line("拾取范围 +1 米"), line("射速 −6%", false)], 0, 3),
		offer("雷", "掌心雷", 2, 96, [line("击破引爆率 +25%"), line("炮火范围 +20%"), line("闪避率 −5%", false)], 1, 2),
	]


static func long_offers() -> Array:
	return [
		offer("钟", "金钟罩", 1, 132, [line("每回合开始时获得 1 层护盾"), line("生命上限 +2"), line("移动速度 −8%", false)], 2, 4),
		offer("樞", "天枢齿轮组", 2, 188, [line("射速 +18%"), line("穿透 +1 个目标"), line("暴击率 +6%"), line("核心受到的伤害 +10%", false)], 1),
		offer("凰", "涅槃凤凰羽衣", 3, 420, [line("备用机甲 +1"), line("每回合开始时核心恢复 12 点耐久"), line("对被克制的敌人伤害 +35%"), line("每回合结束时的收入 −40 文", false)], 0, 1),
		offer("帥", "帅印", 3, 365, [line("僚机 +1，最多 4 架"), line("僚机伤害 +2")], 0, 1),
	]


static func owned(kinds: int) -> Array:
	const GLYPHS := "钉履镜雷钟樞凰帥弦盾鏡刃甲符鼎劍弓爐鈴燈傘扇琴棋書畫茶酒玉珠絲竹石瓦鐵銅錫鹽糖米"
	var list := []
	for i in kinds:
		list.append({"id": "item%d" % i, "glyph": GLYPHS[i % GLYPHS.length()], "title": "道具之%s" % GLYPHS[i % GLYPHS.length()],
			"tier": [0, 1, 0, 2, 0, 1, 3, 0, 1, 2][i % 10], "count": [1, 1, 3, 1, 2, 12][i % 6]})
	return list


static func sheet(values: Array) -> Array:
	var rows := []
	for i in values.size():
		rows.append({"name": STATS[i], "value": values[i], "good": not values[i].begins_with("−")})
	return rows


static func early() -> Dictionary:
	return {"round": 1, "rounds": 10, "wallet": 46, "stock": [2, 0, 1, 3, 0], "prices": [18, 16, 20, 14, 22],
		"turn_price": 10, "call_price": 36, "called": -1, "offers": offers(), "reroll_price": 8, "owned": owned(2), "message": "", "shopping": true,
		"sheet": sheet(["+0%", "+0%", "+0%", "+0", "+0%", "+0%", "+10%", "+0%", "−1", "+0", "+0", "+0 米", "+0%", "+0%"])}


static func late() -> Dictionary:
	var state := early()
	state.merge({"round": 9, "wallet": 1386, "stock": [12, 7, 104, 0, 9], "prices": [31, 28, 35, 24, 38], "offers": long_offers(),
		"reroll_price": 46, "owned": owned(40), "message": "涅槃凤凰羽衣已锁定，下回合还在这里。",
		"sheet": sheet(["+185%", "+64%", "+38%", "+3", "+45%", "+70%", "−14%", "+42%", "+9", "+2", "+3", "+4.5 米", "−10%", "+35%"])}, true)
	state.offers[2].locked = true
	return state


static func sold_out() -> Dictionary:
	var state := early()
	state.merge({"round": 4, "wallet": 3, "stock": [0, 0, 0, 0, 0], "owned": owned(17), "message": "买下掌心雷。"}, true)
	for each: Dictionary in state.offers:
		each.sold = true
	return state


static func overview() -> Dictionary:
	var state := late()
	state.merge({"round": 5, "shopping": false, "message": "", "offers": offers(), "owned": owned(23)}, true)
	state.offers[1].sold = true
	return state
