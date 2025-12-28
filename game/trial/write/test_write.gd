extends SceneTree
## 边走边写: which side writes what, that both sides can be walked to, the third part, the cards and the last line.
## godot --headless --fixed-fps 60 --path game -s res://trial/write/test_write.gd

const Book := preload("res://trial/write/book.gd")
const Trial := preload("res://trial/trial.gd")
const Drone := preload("res://wave/drone.gd")
const Tally := preload("res://trial/tally.gd")
var bad := 0
var app: Node
var rules: Node


func _initialize() -> void:
	_run.call_deferred()


func check(good: bool, what: String) -> void:
	if not good:
		bad += 1
		push_error("FAILED: " + what)


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func _run() -> void:
	seed(5)
	var temp := DirAccess.create_temp("write")
	Tally.Slot.folder = temp.get_current_dir()
	_book()
	Trial.kind = "write"
	app = load("res://trial/trial.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	await frames(3)
	rules = app.rules
	check(rules.parts.size() == 2 and rules.can_write() == false, "two parts lie ready")
	check(app.notice_time > 0.0, "it says what to do")
	await _sides()
	check(app.notice.begins_with("呆"), "and then what was written: " + app.notice)
	await _held()
	await _third()
	await _supply()
	_cards()
	_last_line()
	print("test_write: %s" % ("ok" if bad == 0 else "%d failed" % bad))
	quit(mini(bad, 1))


func _book() -> void:
	check(Book.sides("木", "口") == {Vector2.UP: "杏", Vector2.DOWN: "呆"}, "木 over 口 is 杏, under it 呆")
	check(Book.sides("口", "木") == {Vector2.UP: "呆", Vector2.DOWN: "杏"}, "the other way round")
	check(Book.sides("人", "木") == {Vector2.LEFT: "休"} and Book.sides("木", "人") == {Vector2.RIGHT: "休"}, "人 stands on the left")
	check(Book.sides("人", "口").is_empty(), "these two give nothing")
	for part: String in Book.PARTS:
		check(Book.PARTS.keys().any(func(other: String) -> bool: return Book.fits(part, other)), part + " has a partner")
	for word: String in Book.WORDS:
		check(Book.WORDS[word].does.length() <= 4, word + " says little")
		check(Book.recipe(word) != "", word + " can be told")
		check(not Book.WORDS[word].has("of") or Book.grown(Book.WORDS[word].of[0], Book.WORDS[word].of[1]) == word, word + " grows")


## Puts 口 on an empty board, walks 木 to one side of it and waits for the character.
func _sides() -> void:
	for side: Vector2 in [Vector2.UP, Vector2.DOWN]:
		_clear()
		rules.hand = "木"
		rules.parts.append({"piece": "口", "at": Vector2(9, 0), "from": Vector3(9, 0, 0), "age": 1.0, "left": 9.0})
		_stand(Vector2(9, 0) + side * (rules.STEP + 1.2))
		await frames(3)
		check(rules.words.is_empty(), "beside the square nothing happens")
		_stand(Vector2(9, 0) + side * rules.STEP)
		await frames(3)
		check(rules.words.size() == 1 and rules.words[0].glyph == ("杏" if side == Vector2.UP else "呆"), "the side %s decides" % side)
		check(rules.hand == "" and rules.parts.is_empty(), "both parts are used")
		await frames(60)
		check(rules.here().distance_to(rules.words[0].at) > 2.0, "the mech does not stand in it")


func _third() -> void:
	_clear()
	rules._write("林", Vector2(8, 8), [])
	await frames(60)
	rules.hand = "木"
	_stand(Vector2(8, 10.5))
	await frames(60)
	check(rules.words.size() == 1 and rules.words[0].glyph == "森" and rules.words[0].big, "a third 木 makes 森")
	check(app.evolved, "and the mech changes")
	for i in 7:
		rules._write("呆", Vector2(-8 + i * 2, -8), [])
	check(rules.words.size() == rules.MOST, "never more than four")
	check(rules.words.any(func(word: RefCounted) -> bool: return word.glyph == "森"), "the large one stays")


## Whoever is held shows it, may be hit meanwhile, and looks as before when it is over.
func _held() -> void:
	_clear()
	var foe := Drone.new()
	app.waves.add_child(foe)
	app.waves.add_foe(foe)
	foe.deploy(false, 1.0)
	foe.attune("", 9)
	foe.global_position = Vector3(12, 0, 12)
	rules.grip.hold([foe], 0.3)
	await frames(5)
	check(is_equal_approx(foe.figure.z, 2.0), "ice: %s" % foe.figure.z)
	foe.take_hit(1)
	await frames(2)
	check(foe.figure.z > 2.5 and foe.figure.z < 3.0, "a hit shows through the ice: %s" % foe.figure.z)
	await frames(30)
	check(foe.figure.z < 0.1, "it is over: %s" % foe.figure.z)
	foe.withdraw()


## With a part in hand a partner comes soon, whatever it is.
func _supply() -> void:
	for piece: String in rules.known:
		_clear()
		rules.hand = piece
		_stand(Vector2(-6, 9))
		for i in 90:
			await physics_frame
			if rules.can_write() or rules.hand == "":
				break
		check(rules.can_write() or rules.hand == "", piece + " gets a partner")


func _cards() -> void:
	for number in [1, 2]:
		var cards: Array = rules.offer(number)
		check(cards.size() == 3 and cards[0].kind == "weapon" and cards[2].kind == "boost", "a weapon and a boost")
		for card: Dictionary in cards:
			check(card.name.length() <= 6 and card.text.length() <= 10, "short: %s, %s" % [card.name, card.text])
		cards[0].take.call()
		check(rules.parts.size() == 2 and Book.fits(rules.parts[0].piece, rules.parts[1].piece), "what is new lies ready to be written")


func _last_line() -> void:
	_clear()
	rules._write("林", Vector2(5, 5), [])
	var told: Dictionary = rules.report(false)
	check(told.next == "再来一个木，林就长成森", "it says what was next: " + told.next)
	check(told.rows.size() >= 3, "and what was written")


func _clear() -> void:
	rules.words.clear()
	rules.parts.clear()
	rules.carriers.clear()
	rules.hand = ""
	rules._lock = 0.0


func _stand(at: Vector2) -> void:
	app.pilot.global_position = Vector3(at.x, 0, at.y)
