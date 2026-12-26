extends SceneTree
## The simple bot plays whole runs. Prints how often it won in every round, and with every character.
## godot --headless --path game -s res://zaozi/tests/play_runs.gd -- runs=50 from=1

const Run := preload("res://zaozi/run.gd")
const Bot := preload("res://zaozi/tests/bot.gd")


func _initialize() -> void:
	var options := {"runs": 50, "from": 1}
	for text in OS.get_cmdline_user_args():
		if "=" in text:
			options[text.get_slice("=", 0)] = int(text.get_slice("=", 1))
	var rounds := {}
	var words := {}
	var ends := {}
	var finished := 0
	var time := 0
	var fights := 0
	for i: int in options.runs:
		var run := Run.new(options.from + i)
		while true:
			Bot.new().shop(run)
			var result := run.fight()
			var won := int(result.winner == 0)
			var entry: Array = rounds.get_or_add(run.number, [0, 0, 0])
			entry[0] += 1
			entry[1] += won
			entry[2] += result.ticks
			time += result.ticks
			fights += 1
			var seen := {}
			for unit: Dictionary in result.sides[0].units:
				if unit.word and not seen.has(unit.word):
					seen[unit.word] = true
					var word: Array = words.get_or_add(unit.word, {}).get_or_add(run.number, [0, 0])
					word[0] += 1
					word[1] += won
			if run.is_over():
				break
			run.next()
		finished += int(run.wins >= Run.WINS)
		ends[run.wins] = ends.get(run.wins, 0) + 1
	# One line of JSON, so that several processes can be added up. Characters are counted per round, as the later
	# rounds are harder for all of them.
	print("RESULT ", JSON.stringify({"runs": options.runs, "finished": finished, "rounds": rounds, "words": words, "ends": ends, "ticks": time, "fights": fights}))
	quit()
