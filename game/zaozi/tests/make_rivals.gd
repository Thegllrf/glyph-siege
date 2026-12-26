extends SceneTree
## Makes the boards of zaozi/rivals.gd: bots build them with the money of each round, by the rules of the shop.
## 1. Bots with different tastes shop through all rounds:  -s res://zaozi/tests/make_rivals.gd -- shop from=0 count=9
## 2. The boards of a round fight each other, and those of chosen strengths are kept:  -- pick <file with the lines of step 1> 1 14
##    (from the first to the last round, or some of them)

const Run := preload("res://zaozi/run.gd")
const Bot := preload("res://zaozi/tests/bot.gd")
const Board := preload("res://zaozi/board.gd")
const Fight := preload("res://zaozi/fight.gd")
const Words := preload("res://zaozi/words.gd")
const FIGHTS := 24 # Of every board against others.
const KEPT := 5
## The share of the others that the weakest and the strongest kept board beat, in the first and in the last round.
const EASY := [0.05, 0.40]
const HARD := [0.35, 0.85]


func _initialize() -> void:
	var words := OS.get_cmdline_user_args()
	if words[0] == "shop":
		for i in int(words[2].get_slice("=", 1)):
			_shop(int(words[1].get_slice("=", 1)) + i)
	else:
		var pool := {}
		for line in FileAccess.get_file_as_string(words[1]).split("\n"):
			if line.begins_with("POOL "):
				pool.get_or_add(int(line.get_slice(" ", 1)), []).append(line.get_slice(" ", 2))
		for number in range(int(words[2]), int(words[3]) + 1):
			_pick(number, pool[number])
	quit()


func _shop(who: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 90 + who
	var bot := Bot.new()
	for element: String in Words.ELEMENTS:
		bot.taste[element] = dice.randf_range(0.65, 1.4)
	for word: String in Words.WORDS:
		if dice.randf() < 0.2:
			bot.taste[word] = 1.5
	var run := Run.new(700000 + who)
	for n in Run.ROUNDS:
		bot.shop(run)
		print("POOL %d %s" % [run.number, run.board.to_text()])
		run.next()


func _pick(number: int, texts: Array) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = number
	var pool := texts.map(Board.from_text)
	var strength := []
	for i in pool.size():
		var won := 0
		for k in FIGHTS:
			var other: Board = pool[(i + 1 + dice.randi_range(0, pool.size() - 2)) % pool.size()]
			var left := k % 2 == 0
			var result := Fight.fight(pool[i] if left else other, other if left else pool[i], number, dice.randi())
			won += int(result.winner == (0 if left else 1))
		strength.append([float(won) / FIGHTS, i])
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
