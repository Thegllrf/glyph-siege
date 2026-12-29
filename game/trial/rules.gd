extends Node3D
## What makes a short game: trial.gd has the board, the mech, the enemies, the clock and the pages, everything else is
## in a script that extends this one. It is a child of the arena, so it stands still in every pause.

const Say := preload("res://tongue/say.gd")
const EAST := ["zh", "zh-Hant", "ja"] # Who writes with these characters needs no explanation of them.

var app: Node3D # trial/trial.gd


## A character in a sentence. It looks as it does on the board, and whoever cannot read it gets its meaning beside it:
## 木 (Wood). It is a StringName because Say.put translates Strings, and this one is ready.
static func named(glyph: String) -> StringName:
	var means := glyph if Say.code in EAST else Say.word(glyph)
	return StringName(glyph if means == glyph else "%s (%s)" % [glyph, means])


## One line per stage in the form of ROUNDS in wave/director.gd, and `seconds`.
func stages() -> Array:
	return []


## Whether 太极核心 stands in the middle and has to be kept.
func has_core() -> bool:
	return true


## Everything is there, no enemy yet.
func setup() -> void:
	pass


## The enemies of stage `number` (from 1) begin to come.
func begin(_number: int) -> void:
	pass


## The time of the stage is over and its enemies are gone.
func finish(_number: int) -> void:
	pass


## In every step of the fight.
func step(_delta: float) -> void:
	pass


## An enemy has reached the mech. True: these rules have dealt with it, nobody loses health.
func hit(_amount: int) -> bool:
	return false


## After stage `number`: up to three cards of {kind, glyph, name, text, take: Callable}, and `color` if it has one. None:
## the next stage begins at once. kind: "weapon" is something new that can be seen at once, "boost" only a larger number.
## The page marks them 新武器 and 属性加强. name: up to 5 characters, text: up to 9, a boost says its number. The page also
## translates; only a text with a value in it is made with Say.put here.
func offer(_number: int) -> Array:
	return []


## The line over the cards.
func question(_number: int) -> String:
	return "选一样"


## What the strip at the lower edge of the picture shows, in `box`. `page` is trial/page.gd with its ways to draw.
func paint(_page: Control, _box: Rect2) -> void:
	pass


## Puts everything that these rules can show on the board at once: tools/web_probe.gd collects the shaders with it, so
## that a browser prepares them before the fight.
func parade() -> void:
	pass


## The last page: {title, line, rows: [[words, value], ...], next: what the player could do better the next time}.
func report(won: bool) -> Dictionary:
	return {"title": "守住了" if won else "倒下了", "line": "", "rows": [], "next": ""}
