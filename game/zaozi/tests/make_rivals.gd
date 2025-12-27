extends SceneTree
## Makes the boards of zaozi/rivals.gd: bots build them with the money of each round, by the rules of the shop.
## 1. Bots shop through all rounds, those from number 100 on without a taste of their own:
##    godot --headless --path game -s res://zaozi/tests/make_rivals.gd -- shop from=0 count=36     and   shop from=100 count=40
## 2. The boards with a taste fight those without, and boards of chosen strengths are kept, here for rounds 1 to 14:
##    -- pick <file with the lines of step 1> 1 14

const Run := preload("res://zaozi/run.gd")
const Bot := preload("res://zaozi/tests/bot.gd")
const Board := preload("res://zaozi/board.gd")
const Fight := preload("res://zaozi/fight.gd")
const Words := preload("res://zaozi/words.gd")
const KEPT := 5
const PLAIN := 100
## How often the weakest and the strongest kept board beat the plain bot, in the first and in the last round.
const EASY := [0.04, 0.30]
const HARD := [0.30, 0.65]


func _initialize() -> void:
	var words := OS.get_cmdline_user_args()
	if words[0] == "shop":
		for i in int(words[2].get_slice("=", 1)):
			_shop(int(words[1].get_slice("=", 1)) + i)
	else:
		var pool := {}
		var plain := {}
		for line in FileAccess.get_file_as_string(words[1]).split("\n"):
			if line.begins_with("POOL "):
				pool.get_or_add(int(line.get_slice(" ", 1)), []).append(line.get_slice(" ", 2))
			elif line.begins_with("PLAIN "):
				plain.get_or_add(int(line.get_slice(" ", 1)), []).append(line.get_slice(" ", 2))
		for number in range(int(words[2]), int(words[3]) + 1):
			_pick(number, pool[number], plain[number])
	quit()


func _shop(who: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 90 + who
	var bot := Bot.new()
	if who < PLAIN:
		for element: String in Words.ELEMENTS:
			bot.taste[element] = dice.randf_range(0.65, 1.4)
		for word: String in Words.WORDS:
			if dice.randf() < 0.2:
				bot.taste[word] = 1.5
	var run := Run.new(700000 + who)
	for n in Run.ROUNDS:
		bot.shop(run)
		print("%s %d %s" % ["POOL" if who < PLAIN else "PLAIN", run.number, run.board.to_text()])
		run.next()


func _pick(number: int, texts: Array, against: Array) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = number
	var others := against.map(Board.from_text)
	var strength := []
	for i in texts.size():
		var won := 0
		for k in 2:
			for other: Board in others:
				won += Fight.fight(other, Board.from_text(texts[i]), number, dice.randi()).winner
		strength.append([won / 2.0 / others.size(), i])
	var share := (number - 1) / float(Run.ROUNDS - 1)
	var faces := {}
	var kept := PackedStringArray()
	for k in KEPT:
		var goal := lerpf(lerpf(EASY[0], HARD[0], share), lerpf(EASY[1], HARD[1], share), k / float(KEPT - 1))
		strength.sort_custom(func(a: Array, b: Array) -> bool: return absf(a[0] - goal) < absf(b[0] - goal))
		for entry: Array in strength:
			var face: String = Run.Rivals.meet(texts[entry[1]]).face
			# Every rival of a round has another strongest character.
			if face and not faces.has(face):
				faces[face] = true
				kept.append(texts[entry[1]])
				break
	print("BOARDS ", number, " ", " ".join(kept))
