extends RefCounted

const GLYPHS := ["金", "木", "水", "火", "土"]
const COLORS := [Color("ffe18c"), Color("73edaa"), Color("64d5ff"), Color("ff7961"), Color("e7ad74")]
const KEYS := ["Z", "X", "C", "V", "B"]


static func song() -> Font:
	return preload("res://fonts/serif.tres")
