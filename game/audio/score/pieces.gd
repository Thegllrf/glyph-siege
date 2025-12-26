extends RefCounted
## The three pieces. All that the players have to know about them stands here, the sound itself in pieces/ (see music/README.md).
## beat: seconds. loops: from quiet to strong, all of the same length. takes: played once, with the beats that each sounds before
## the bar line it leads to.

const FOLDER := "res://audio/score/pieces/"
const BAR := 4 # Beats.
const LENGTH := 32 # Beats of every loop.
const VOLUME := -11.0 # dB.
const LIST := {
	"a": {"beat": 60.0 / 112.5, "loops": ["calm", "theme", "bright"], "takes": {"start": 2, "win": 12}}, # 战鼓国乐
	"b": {"beat": 60.0 / 128.0, "loops": ["calm", "battle", "storm"], "takes": {"rise": 2, "fall": 0}}, # 赛博国风
	"c": {"beat": 60.0 / 75.0, "loops": ["walk", "storm", "hymn"], "takes": {"rise": 2, "general": 6, "down": 0, "away": 0, "defeat": 0}}, # 重装机甲
}


static func path(id: String, part: String) -> String:
	return "%s%s/%s.ogg" % [FOLDER, id, part]


static func parts(id: String) -> Array:
	return LIST[id].loops + LIST[id].takes.keys()


## What a deck plays: {beat, length, loops: name -> stream, takes: name -> {stream, lead}}, all times in seconds. The files of the
## loops end on the exact sample.
static func ready(id: String, streams: Dictionary) -> Dictionary:
	var beat: float = LIST[id].beat
	var piece := {"id": id, "beat": beat, "length": LENGTH * beat, "volume": VOLUME, "loops": {}, "takes": {}}
	for part: String in LIST[id].loops:
		streams[part].loop = true
		piece.loops[part] = streams[part]
	for part: String in LIST[id].takes:
		piece.takes[part] = {"stream": streams[part], "lead": LIST[id].takes[part] * beat}
	return piece
