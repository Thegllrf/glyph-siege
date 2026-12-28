extends "res://trial/rules.gd"
## 边走边写. Only a stub until its group begins.

func stages() -> Array:
	return [{"seconds": 30.0, "crowd": 24, "beat": 1.8, "group": 6, "core": 0.4, "raiders": 4, "lanes": 1, "forms": ["file", "arc"],
		"crests": [{"arc": 12}], "knives": 0.0, "kin": 0.25, "elites": 0.0, "speed": 1.8, "health": [2, 2, 3, 5]},
		{"seconds": 30.0, "crowd": 34, "beat": 1.8, "group": 8, "core": 0.4, "raiders": 4, "lanes": 1, "forms": ["file", "arc"],
		"crests": [{"ring": 16}], "knives": 0.3, "kin": 0.35, "elites": 0.0, "speed": 1.8, "health": [2, 2, 3, 5]}]


func offer(_number: int) -> Array:
	return app.strikes.cards(2) + [{"kind": "boost", "glyph": "鋒", "name": "锋利", "text": "伤害 +30%", "take": func() -> void: app.weapon.damage += 0.3}]


func report(won: bool) -> Dictionary:
	return {"title": "守住了" if won else "倒下了", "line": "", "rows": [["击破", app.run.kills]], "next": "再写一个字就能变身"}
