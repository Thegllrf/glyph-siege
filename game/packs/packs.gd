extends Node
## In the browser the game begins with a small pack. The large files that nobody needs at first are cut out of it by
## tools/web_split.py, the page (web/page.html) fetches them while the player is on the title or in the fight, and
## here they are put in, at a moment when nobody plays. Everywhere else nothing is missing and main.gd does without it.
##
## Until then each file has a stand-in, so that every `preload` is valid. Its content is replaced in place.

const Pieces := preload("res://audio/score/pieces.gd")
const Stage := preload("res://audio/score/stage.gd")
const Director := preload("res://wave/director.gd")
const Siege := preload("res://core/drive/siege.gd")
const Run := preload("res://round/run.gd")
const Options := preload("res://setup/options.gd")
const Plate := preload("res://packs/plate.gd")
const Say := preload("res://tongue/say.gd")
## Name of a pack -> its files, in the order in which they are fetched. JSON, read by tools/web_split.py. With the
## full name, or the stand-in would stay. "unused" is left out of the web version.
const LIST := {
	"gear": ["bone/gear.glb"],
	"馬": ["bone/horse.glb"],
	"炮": ["bone/cannon.glb"],
	"象": ["bone/elephant.glb"],
	"boss": ["audio/score/pieces/c/walk.ogg", "audio/score/pieces/c/storm.ogg", "audio/score/pieces/c/hymn.ogg", "audio/score/pieces/c/general.ogg"],
	"snow": ["scene/snow/rim.glb", "scene/snow/pass.glb"],
	"foundry": ["scene/foundry/rim.glb", "scene/foundry/hall.glb"],
	"unused": ["glyph/models/bow.glb", "glyph/models/draw.glb", "glyph/models/maw.glb", "glyph/models/reaper.glb", "glyph/models/husk.glb"],
}
const FIELDS := [[], ["snow"], ["foundry"]] ## What each difficulty needs, see scene/fields.gd.
const REST := 2 # Frames between two steps, so that the picture goes on.

static var page: Object ## The object `battle` of the page. Tests put another one here.
static var trouble := false ## The connection is broken. The page goes on trying.
static var _shares := {} # Packs that are not in yet -> how much of them has come.
static var lazy := PackedStringArray() ## Packs that only come when they are wanted: on a phone.
static var wish := "" ## A mech that was chosen before it was there: it is taken as soon as it comes.
static var _news := true ## Something else is to be told on the cards of the mechs.
static var _landed: Array[String] = []
static var _mounted: Array[String] = [] # The page gives each of them once.
static var _calls: Array[JavaScriptObject] = [] # Must live as long as the page.

var main: Node
var _steps: Array[Callable] = []
var _frames := 0
var _needs: Array = []
var _then := Callable()
var _plate := Plate.new()


## Whether this game gets its files in pieces.
static func open() -> bool:
	if page == null and OS.has_feature("web"):
		page = JavaScriptBridge.get_interface("battle")
		if page == null or not page.packs:
			page = null
			return false
		for hook: Array in [["move", _move], ["land", _land], ["fail", _fail]]:
			var call: JavaScriptObject = JavaScriptBridge.create_callback(func(given: Array) -> void: hook[1].callv(given))
			_calls.append(call)
			page.set(hook[0], call)
		expect(String(page.packs).split(" ", false))
		lazy = String(page.lazy).split(" ", false)
		page.listen()
	return page != null


static func expect(names: PackedStringArray) -> void:
	for name in names:
		_shares[name] = 0.0


static func has(name: String) -> bool:
	return not _shares.has(name)


## Asks for it now, before the others.
static func want(name: String) -> void:
	if page and not has(name) and not name in _landed:
		page.want(name)
		_news = true
		if name in lazy:
			lazy.remove_at(lazy.find(name))


## For the card of a mech. "" when it is there.
static func words(name: String) -> String:
	if has(name):
		return ""
	if name in lazy:
		return Say.of("点选下载")
	return Say.of("网络断了") if trouble and _shares[name] < 1.0 else Say.put("下载中 %d%%", int(_shares[name] * 100.0))


static func share(names: Array) -> float:
	var sum := 0.0
	for name: String in names:
		sum += _shares.get(name, 1.0)
	return sum / maxf(1.0, names.size())


static func for_start(seconds: int, glyph: String) -> Array:
	var needs := [glyph]
	if seconds == 30: # The rare ones, one after the other.
		needs.append("rare")
	if seconds == Run.SIEGE:
		needs.append_array(FIELDS[Options.tier])
	return needs


static func for_round(number: int) -> Array:
	var needs := []
	if number % Director.ROUNDS.size() in Director.RARE_ROUNDS:
		needs.append("rare")
	if number % Siege.GIANT_ROUND == 0:
		needs.append("boss")
	return needs


static func _move(name: String, part: float) -> void:
	if _shares.has(name):
		_shares[name] = clampf(part, 0.0, 1.0)
	trouble = false
	_news = true


static func _land(name: String) -> void:
	_move(name, 1.0)
	if _shares.has(name) and not name in _landed:
		_landed.append(name)


static func _fail() -> void:
	trouble = true
	_news = true


func _init() -> void:
	process_mode = PROCESS_MODE_ALWAYS


func _ready() -> void:
	main = get_parent()
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	layer.add_child(_plate)
	main.menu.tiers.chosen.connect(release)


## True when something is missing. Then the player is told, and `then` is called as soon as it is there.
func hold(needs: Array, then: Callable) -> bool:
	_needs = needs.filter(func(name: String) -> bool: return not has(name))
	_then = then if _needs else Callable()
	for name: String in _needs:
		want(name)
	_plate.visible = holding()
	return holding()


func holding() -> bool:
	return _then.is_valid()


func release() -> void:
	_then = Callable()
	_plate.hide()


func _process(_delta: float) -> void:
	if _news and main.mode == main.Mode.TITLE and main.menu.is_visible_in_tree():
		_news = false
		main.menu.queue_redraw()
	if holding():
		_plate.tell(share(_needs), trouble)
		if main.menu.setup.is_visible_in_tree(): # Or the round would begin below the settings.
			release()
	_frames += 1
	if _frames <= REST or main.mode in [main.Mode.RUNNING, main.Mode.LEAVING]:
		return
	_frames = 0
	if lazy and main.siege and main.siege.bag.count("type"): # 活字印 changes into all of them.
		for name: String in ["馬", "炮", "象"]:
			want(name)
	if _steps:
		_steps.pop_front().call()
	elif _landed:
		var next := _landed.filter(func(name: String) -> bool: return name in _needs)
		_unpack(next[0] if next else _landed[0])
	elif holding() and _needs.all(has):
		var then := _then
		release()
		then.call()


# One thing in a frame. It stays in _landed until the end: who leaves the game in between begins again in the next one.
func _unpack(name: String) -> void:
	if not name in _mounted:
		_steps.append(func() -> void:
			if ProjectSettings.load_resource_pack(page.take(name)):
				_mounted.append(name)
				return
			push_error("This pack cannot be read: " + name)
			_steps.clear()
			_landed.erase(name)
			_shares[name] = 0.0
			_news = true
			page.again(name))
	for file: String in LIST[name]:
		_steps.append(func() -> void:
			if ResourceLoader.has_cached("res://" + file):
				ResourceLoader.load("res://" + file, "", ResourceLoader.CACHE_MODE_REPLACE))
	_steps.append(_hand_out.bind(name))


func _hand_out(name: String) -> void:
	_landed.erase(name)
	_shares.erase(name)
	match name:
		"馬", "炮", "象":
			for rack: Node in [main.rack, main.arena._rack]:
				if is_instance_valid(rack):
					rack.join(name)
			main.menu.queue_redraw()
			if name == wish:
				main._select_chassis(name)
		"gear":
			if is_instance_valid(main.growth):
				main.growth.setup(main.rack, main.siege.bag)
		"snow", "foundry":
			if main.mode == main.Mode.TITLE:
				main.arena.field = -1 # It builds the battlefield again.
		"boss": # What was replaced has forgotten that it is a loop.
			var shelf: Dictionary = Stage.shared().shelf
			if shelf.has("c"):
				for part: String in Pieces.LIST.c.loops:
					shelf.c.loops[part].loop = true
