extends RefCounted
## The pieces to choose from. All that the player has to know about one stands here, the sound itself in pieces/ (see music/README.md).
## beat: seconds. bar: beats. length: beats of every loop. volume: dB. lead: beats that a stroke needs before its bar line.

const FOLDER := "res://audio/score/pieces/"
const LOOPS := ["calm", "battle", "storm", "boss", "title"]
const TAKES := ["win", "defeat", "rise", "fall"]
const LIST := [
	{"id": "a", "name": "A 战鼓国乐", "beat": 60.0 / 112.5, "bar": 4, "length": 32, "volume": -11.0, "lead": 2},
	{"id": "b", "name": "B 赛博国风", "beat": 60.0 / 128.0, "bar": 4, "length": 32, "volume": -11.0, "lead": 2},
	{"id": "c", "name": "C 重装机甲", "beat": 60.0 / 75.0, "bar": 4, "length": 32, "volume": -11.0, "lead": 2},
	{"id": "", "name": "原来的"}, # The music before the trial, audio/music.gd.
]


static func path(id: String, part: String) -> String:
	return "%s%s/%s.ogg" % [FOLDER, id, part]


## A piece with its streams, and with the loops set to come round. The files end on the exact sample.
static func ready(piece: Dictionary, streams: Dictionary) -> Dictionary:
	for part: String in LOOPS:
		streams[part].loop = true
	return piece.merged({"streams": streams})
