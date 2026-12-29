extends Node
## The mode 造字 as a scene of its own: shop, fight, shop ... until ten wins or five losses.
## core/main.gd opens it from the title and gets the screen back with `_leave()`.
## Nothing here may be called weapon, run, forge, siege or menu: audio/ears.gd listens to what has these names.

const Run := preload("res://zaozi/run.gd")
const Shop := preload("res://zaozi/shop.gd")
const Duel := preload("res://zaozi/duel.gd")
const Field := preload("res://zaozi/field.gd")
const Codex := preload("res://zaozi/codex.gd")
const Finish := preload("res://zaozi/finish.gd")
const Ask := preload("res://zaozi/ask.gd")
const Book := preload("res://zaozi/book.gd")
const Tally := preload("res://strokes/tally.gd") # The ink of 永字八法.
const Effects := preload("res://core/sfx.gd")
const Options := preload("res://setup/options.gd")
const Names := preload("res://core/names.gd")
const Touch := preload("res://touch/touch.gd")
const Web := preload("res://web/bridge.gd")
const Say := preload("res://tongue/say.gd")
const TITLE := "res://core/main.tscn"
const MAIN := "res://core/main.gd"

var game: Run
var shop: Shop = _page("shop")
var duel: Duel = _page("duel")
var field := Field.new()
var codex: Codex = _page("codex")
var finish: Finish = _page("finish")
var ask: Ask = _page("ask")
var sfx := Effects.new()
var deeds := {} # Character -> everything that it did in this run.
var _leaving := false


## On a phone every page has a larger version.
static func _page(id: String) -> Control:
	return load("res://%s/%s.gd" % ["touch/zaozi" if Touch.on else "zaozi", id]).new()


func _ready() -> void:
	get_window().title = Say.of(Names.FULL)
	if Touch.on:
		Touch.widen(get_window())
	Options.load_once()
	Book.load_once()
	sfx.muted = load(MAIN).muted
	add_child(sfx)
	Options.route(sfx)
	add_child(field)
	field.hide()
	field.cue.connect(sfx.cue)
	duel.watch(field)
	var layer := CanvasLayer.new()
	add_child(layer)
	for page: Control in [shop, duel, finish, codex, ask]:
		page.hide()
		page.cue.connect(sfx.cue)
		layer.add_child(page)
	shop.fight.connect(_fight)
	shop.dictionary.connect(codex.open)
	shop.leave.connect(ask.show)
	duel.finished.connect(_after)
	duel.leave.connect(func() -> void:
		duel.stopped = true
		ask.show())
	ask.answered.connect(_answer)
	finish.again.connect(begin)
	finish.leave.connect(_leave)
	if Run.slot.look():
		_go_on()
	else:
		begin()


## A new run. A seed is only for tests and pictures.
func begin(start := 0) -> void:
	Run.slot.drop()
	game = Run.new(start if start else randi())
	deeds.clear()
	_enter()


## The run that waits, in the shop in which it was left.
func _go_on() -> void:
	var state := Run.slot.look()
	game = Run.unpack(state)
	deeds = state.deeds.duplicate()
	_enter()


func _enter() -> void:
	if not game.changed.is_connected(_keep):
		game.changed.connect(_keep)
	_show(shop)
	shop.open(game)
	_play("fight", "calm")
	_keep()


func _keep() -> void:
	if Run.Slot.open():
		Run.slot.keep(game.pack().merged({"deeds": deeds.duplicate()}))
		Web.tell(Say.put("重新加载以后，可以从第 %d 回合前的字铺继续。", game.number))


func _show(page: Control) -> void:
	for other: Control in [shop, duel, finish]:
		other.visible = other == page
	codex.hide()
	field.visible = page == duel


func _fight() -> void:
	var theirs: String = game.rival.name
	var result := game.fight()
	for unit: Dictionary in result.sides[0].units:
		if unit.word:
			deeds[unit.word] = deeds.get(unit.word, 0) + unit.damage + unit.heal + unit.guard
	_show(duel)
	duel.open(result, theirs, Say.put("%d 胜 %d 败", [game.wins, game.losses]))
	sfx.cue("round_start")
	_play("fight", "battle")


func _after() -> void:
	if game.is_over():
		Run.slot.drop() # Before anything is paid.
		Web.tell()
		var won := game.wins >= Run.WINS
		finish.ink = Tally.sum(Tally.spelling(game.wins, won))
		Tally.Book.earn(finish.ink)
		_show(finish)
		finish.open(game, deeds)
		_play("win" if won else "defeat", "calm" if won else "")
		return
	game.next()
	_enter()


func _answer(what: String) -> void:
	duel.stopped = false
	if what == "go":
		_leave()
	elif what == "new":
		begin()


## The music looks at the main scene for what to play, and this scene has nothing of what it looks for.
func _play(part: String, state: String) -> void:
	sfx.score.part = part
	sfx.score.state = state


func _leave() -> void:
	if not _leaving:
		_leaving = true
		# Deferred, because this comes from the page that will be freed.
		get_tree().change_scene_to_file.call_deferred(TITLE)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event.keycode == KEY_M:
		sfx.muted = not sfx.muted
		load(MAIN).muted = sfx.muted
