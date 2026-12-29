extends RefCounted
## The pieces of the mode 造字 and the characters that they form. Only data and what follows from it.
## A character is written down as it stands on the board: `rows` from top to bottom, the pieces of a row
## from left to right. Of two rows the shorter one may stand over or under either end of the longer one.
## `frame` instead means that the first piece holds the second one, in one cell.

const ELEMENTS := ["木", "火", "土", "金", "水"]
const Say := preload("res://tongue/say.gd")
const Wuxing := preload("res://wuxing/wuxing.gd")
const FRAMES := ["囗", "门"]
## Price, and with it the first round in which the shop has a piece.
const FROM := {2: 1, 3: 2, 4: 4, 5: 6}
## How often a piece of each price comes, from the given round on.
const CHANCES := [
	[1, {2: 100}],
	[2, {2: 68, 3: 32}],
	[4, {2: 44, 3: 38, 4: 18}],
	[6, {2: 32, 3: 34, 4: 24, 5: 10}],
	[8, {2: 24, 3: 30, 4: 27, 5: 19}],
]
## `aside` is the shape of a piece on the left side of a character.
const PIECES := {
	"木": {"element": "木", "price": 2},
	"口": {"element": "金", "price": 2},
	"火": {"element": "火", "price": 2},
	"人": {"element": "土", "price": 2, "aside": "亻"},
	"日": {"element": "火", "price": 2},
	"月": {"element": "水", "price": 2},
	"土": {"element": "土", "price": 3},
	"水": {"element": "水", "price": 3, "aside": "氵"},
	"石": {"element": "土", "price": 3},
	"山": {"element": "土", "price": 3},
	"禾": {"element": "木", "price": 3},
	"囗": {"element": "金", "price": 3},
	"雨": {"element": "水", "price": 4},
	"田": {"element": "土", "price": 4},
	"门": {"element": "木", "price": 4},
	"包": {"element": "金", "price": 4},
	"金": {"element": "金", "price": 5},
	"車": {"element": "金", "price": 5},
	"马": {"element": "火", "price": 5},
}
## What a piece does as long as it belongs to no character.
const ALONE := {"木": 5, "火": 3, "土": 6, "金": 3, "水": 1}
const ALONE_TEXT := {
	"木": "核心耐久 +%d", "火": "开场让对面燃烧 %d 点", "土": "开场给核心 %d 点盾",
	"金": "所有打击 +%d%%", "水": "每 3 秒回 %d 点",
}
## cd: seconds between two actions, in tenths. act: what happens then. The kinds are in fight.gd.
## Without `act`: always: what works all the time. short: for a cell of the board, at most 5 characters.
## line: one line, {cd} seconds, {0}, {1} ... the numbers of act and then always, {0s} tenths as seconds.
const WORDS := {
	"杏": {"rows": ["木", "口"], "element": "木", "cd": 40, "act": [["heal", 9]],
		"short": "回血", "line": "杏林春暖：每 {cd} 秒给核心回 {0} 点"},
	"呆": {"rows": ["口", "木"], "element": "木", "cd": 50, "act": [["hit", 8], ["stun", 18]],
		"short": "定住一个", "line": "每 {cd} 秒打 {0} 点，让对面随机一个字发呆 {1s} 秒"},
	"林": {"rows": ["木木"], "element": "木", "cd": 28, "act": [["grove", 3]],
		"short": "连打", "line": "每 {cd} 秒打 {0} 点，场上每有一个木行的字再多 1 点"},
	"休": {"rows": ["人木"], "element": "木", "cd": 40, "act": [["heal", 6], ["rouse", 5]],
		"short": "回血提速", "line": "靠着树歇口气：每 {cd} 秒回 {0} 点，相邻的字提前 {1s} 秒出手"},
	"困": {"frame": "囗木", "element": "木", "cd": 65, "act": [["hit", 7], ["root", 28]],
		"short": "缠住一个", "line": "每 {cd} 秒打 {0} 点，缠住对面出手最快的字 {1s} 秒"},
	"森": {"rows": ["木", "木木"], "element": "木", "cd": 30, "act": [["hit", 9], ["heal", 4]],
		"short": "重打回血", "line": "每 {cd} 秒打 {0} 点，同时给核心回 {1} 点"},
	"炎": {"rows": ["火", "火"], "element": "火", "cd": 30, "act": [["burn", 7]],
		"short": "点燃", "line": "每 {cd} 秒点燃对面，慢慢烧掉 {0} 点，盾挡不住"},
	"明": {"rows": ["日月"], "element": "火", "cd": 40, "act": [["hit", 5], ["light", 5]],
		"short": "全队提速", "line": "日月同辉：每 {cd} 秒打 {0} 点，己方全体提前 {1s} 秒出手并解除定身"},
	"灶": {"rows": ["火土"], "element": "火", "cd": 40, "act": [["burn", 7]], "always": ["stove", 1],
		"short": "给邻居添火", "line": "每 {cd} 秒点燃 {0} 点；相邻的字每次出手，也点燃 {1} 点"},
	"炮": {"rows": ["火包"], "element": "火", "cd": 35, "act": [["hit", 7], ["burn", 4]],
		"short": "炮击点燃", "line": "每 {cd} 秒炮击 {0} 点，再点燃 {1} 点"},
	"焚": {"rows": ["木木", "火"], "element": "火", "cd": 40, "act": [["kindle", 40], ["burn", 12]],
		"short": "火上浇油", "line": "每 {cd} 秒让对面身上的火旺 {0}%，再点燃 {1} 点"},
	"焱": {"rows": ["火", "火火"], "element": "火", "cd": 30, "act": [["burn", 14]],
		"short": "烈火", "line": "每 {cd} 秒点燃对面，慢慢烧掉 {0} 点，盾挡不住"},
	"闯": {"frame": "门马", "element": "火", "cd": 30, "act": [["ram", 7]], "ready": true,
		"short": "破盾冲撞", "line": "开场就动手，每 {cd} 秒撞 {0} 点，无视盾"},
	"从": {"rows": ["人人"], "element": "土", "cd": 40, "act": [["hit", 5]], "always": ["follow", 3],
		"short": "跟着打", "line": "每 {cd} 秒打 {0} 点；相邻的字每次出手，跟着打 {1} 点"},
	"圭": {"rows": ["土", "土"], "element": "土", "cd": 45, "act": [["shield", 12]], "always": ["guard", 18],
		"short": "开场有盾", "line": "玉圭护身：每 {cd} 秒加 {0} 点盾，开场先有 {1} 点"},
	"和": {"rows": ["禾口"], "element": "土", "cd": 40, "act": [["harmony", 3]],
		"short": "五行回血", "line": "以和为贵：每 {cd} 秒回血，己方的字每有一种五行就回 {0} 点"},
	"仙": {"rows": ["人山"], "element": "土", "cd": 45, "act": [["heal", 6]], "always": ["ward", 25],
		"short": "危急救命", "line": "每 {cd} 秒回 {0} 点；核心第一次低于三成时，立刻回 {1}%"},
	"岩": {"rows": ["山", "石"], "element": "土", "cd": 40, "act": [["shield", 14]],
		"short": "加盾", "line": "每 {cd} 秒给核心加 {0} 点盾"},
	"砲": {"rows": ["石包"], "element": "土", "cd": 45, "act": [["smash", 15]],
		"short": "砸盾", "line": "每 {cd} 秒抛石砸 {0} 点，砸在盾上算双倍"},
	"众": {"rows": ["人", "人人"], "element": "土", "cd": 30, "act": [["crowd", 3, 2]],
		"short": "人多力大", "line": "人多势众：每 {cd} 秒打 {0} 点，己方每有一个字再多 {1} 点"},
	"磊": {"rows": ["石", "石石"], "element": "土", "cd": 45, "act": [["shield", 16], ["hurl", 50]],
		"short": "拿盾砸人", "line": "每 {cd} 秒加 {0} 点盾，再按现有盾的 {1}% 砸向对面"},
	"囚": {"frame": "囗人", "element": "金", "cd": 85, "act": [["hit", 7], ["jail", 40]],
		"short": "关住最强", "line": "每 {cd} 秒打 {0} 点，把对面最贵的字关 {1s} 秒"},
	"秋": {"rows": ["禾火"], "element": "金", "cd": 35, "act": [["harvest", 4, 3]],
		"short": "越久越狠", "line": "秋后算账：每 {cd} 秒打 {0} 点，开打后每过 {1} 秒再多 1 点"},
	"闪": {"frame": "门人", "element": "金", "cd": 45, "act": [["hit", 6], ["dodge", 1]],
		"short": "闪避", "line": "每 {cd} 秒打 {0} 点，并躲开对面接下来的 {1} 次打击"},
	"轟": {"rows": ["車", "車車"], "element": "金", "cd": 40, "act": [["salvo", 12, 3]],
		"short": "三连轰", "line": "三車齐发：每 {cd} 秒轰 {1} 下，每下 {0} 点"},
	"鑫": {"rows": ["金", "金金"], "element": "金", "cd": 30, "act": [["grow", 10, 5]],
		"short": "利滚利", "line": "利滚利：每 {cd} 秒打 {0} 点，每出手一次再多 {1} 点"},
	"沐": {"rows": ["水木"], "element": "水", "cd": 35, "act": [["heal", 6], ["wash", 5]],
		"short": "回血灭火", "line": "每 {cd} 秒回 {0} 点，冲掉自己身上 {1} 点燃烧"},
	"回": {"frame": "囗口", "element": "水", "cd": 45, "act": [["heal", 5]], "always": ["thorns", 15],
		"short": "原样奉还", "line": "每 {cd} 秒回 {0} 点；每次挨打，把 {1}% 还给对面"},
	"雷": {"rows": ["雨", "田"], "element": "水", "cd": 30, "act": [["bolt", 4, 18]],
		"short": "看运气劈", "line": "每 {cd} 秒劈一道雷，{0} 到 {1} 点，看运气"},
	"霖": {"rows": ["雨", "木木"], "element": "水", "cd": 30, "act": [["heal", 12], ["water", 4]],
		"short": "润木回血", "line": "久旱逢霖：每 {cd} 秒回 {0} 点，木行的字提前 {1s} 秒出手"},
	"淼": {"rows": ["水", "水水"], "element": "水", "cd": 40, "act": [["hit", 14], ["soak", 5]],
		"short": "冲慢全场", "line": "每 {cd} 秒冲 {0} 点，对面所有的字推迟 {1s} 秒出手"},
}

static var _patterns := {} # First piece -> [three pieces, two pieces], each a list of [word, cells].


static func is_frame(piece: String) -> bool:
	return piece in FRAMES


## The character of a frame with a piece in it, "" if there is none.
static func framed(content: String) -> String:
	for word: String in WORDS:
		if WORDS[word].get("frame") == content:
			return word
	return ""


## The pieces of a character, from top to bottom and from left to right.
static func parts(word: String) -> String:
	return WORDS[word].get("frame", "".join(WORDS[word].get("rows", [])))


## What all pieces in a text cost together.
static func price(pieces: String) -> int:
	var sum := 0
	for piece in pieces:
		sum += PIECES[piece].price
	return sum


## The characters without a frame that begin with `piece`: the first cell in reading order holds it.
## Each cell is [column, row, piece], counted from the first one.
static func beginning_with(piece: String) -> Array:
	if _patterns.is_empty():
		for word: String in WORDS:
			if WORDS[word].has("rows"):
				for cells in shapes(word):
					var list: Array = _patterns.get_or_add(cells[0][2], [[], []])[0 if cells.size() == 3 else 1]
					# Left and right comes before top and bottom.
					if WORDS[word].rows.size() == 1:
						list.push_front([word, cells])
					else:
						list.append([word, cells])
	return _patterns.get(piece, [[], []])


## All ways to lay out a character with rows.
static func shapes(word: String) -> Array:
	var rows: Array = WORDS[word].rows
	var widest := 0
	for row: String in rows:
		widest = maxi(widest, row.length())
	var found := []
	for shift in widest:
		var cells := []
		var moved := false
		for y in rows.size():
			var row: String = rows[y]
			var narrow: bool = row.length() < widest
			moved = moved or narrow
			for x in row.length():
				cells.append([x + (shift if narrow else 0), y, row[x]])
		if shift > 0 and not moved:
			break
		var first: int = cells[0][0]
		for cell: Array in cells:
			cell[0] -= first
		found.append(cells)
	return found


## How the character is put together, for the player. The pieces stay characters in every language: a StringName is
## not translated.
static func recipe(word: String) -> String:
	var data: Dictionary = WORDS[word]
	if data.has("frame"):
		return Say.put("%s 里放 %s", ["方框" if data.frame[0] == "囗" else StringName(data.frame[0]), StringName(data.frame[1])])
	var rows: Array = data.rows
	if rows.size() == 1:
		return Say.put("左 %s 右 %s", [StringName(rows[0][0]), StringName(rows[0][1])])
	return Say.put("上 %s 下 %s", [StringName(" ".join(rows[0].split())), StringName(" ".join(rows[1].split()))])


static func line(word: String) -> String:
	var data: Dictionary = WORDS[word]
	var numbers := []
	for part: Array in data.act + ([data.always] if data.has("always") else []):
		numbers.append_array(part.slice(1))
	var text: String = Say.of(data.line).replace("{cd}", _seconds(data.cd))
	for i in numbers.size():
		text = text.replace("{%ds}" % i, _seconds(numbers[i])).replace("{%d}" % i, str(numbers[i]))
	return text


static func alone(piece: String) -> String:
	var element: String = PIECES[piece].element
	return Say.put(ALONE_TEXT[element], ALONE[element])


static func color(element: String) -> Color:
	return Wuxing.element_color(element)


static func _seconds(tenths: int) -> String:
	return str(tenths / 10) if tenths % 10 == 0 else "%d.%d" % [tenths / 10, tenths % 10]
