extends SceneTree

const Schedule := preload("res://wave/encounters.gd")
var failures := 0
var checks := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)


func _initialize() -> void:
	var book := Schedule.new()
	book.begin(60)
	check(book.poll(45, true).is_empty(), "Short mode stays unchanged")
	book.begin(30)
	check(book.drill and book.poll(0.0,true).is_empty(), "Brief delay before first target")
	check(book.poll(0.8,true) == "奶奶", "Coin enemy opens the drill")
	check(book.poll(10.0,true).is_empty(), "Concurrent event blocked")
	book.depart(10.0,true)
	book.depart(10.0,true)
	check(book.defeated == 1, "No duplicate score")
	check(book.poll(11.0,true).is_empty(), "Allow time to collect")
	check(book.poll(14.5,true) == "熙", "Second encounter")
	book.depart(15.0,false)
	check(book.poll(17.0,true) == "雨", "Third encounter")
	book.depart(24.0,true)
	book.poll(26.0,true)
	check(book.ended and book.defeated == 2, "Escape does not count as a kill")
	for rng_seed in 12:
		seed(rng_seed)
		book.begin(180)
		check(not book.drill and not book.ended and book.defeated == 0, "Clean restart")
		var seen: Array[String] = []
		for start in Schedule.SURVIVAL_TIMES:
			check(book.poll(start - 0.1,true).is_empty(), "Early spawn")
			check(book.poll(start,false).is_empty(), "Full arena")
			var next := book.poll(start + 0.2,true)
			check(next in Schedule.ROSTER and not seen.has(next), "Expected distinct rare")
			seen.append(next)
			book.depart(start+8.0,true)
		check(book.poll(175.0,true).is_empty() and book.ended, "Table cannot wrap")
	print("Encounter schedule: ", checks, " checks, ", failures, " failed")
	quit(1 if failures else 0)
