extends RefCounted
## The effects. music/effects.py makes them in layers (blow, body, tail), with several takes of whatever sounds often.

const Table := preload("res://audio/effects/table.gd")
const PLACE := "res://audio/effects/%s_%d.ogg"


static func cue_ids() -> PackedStringArray:
	return PackedStringArray(Table.SOUNDS.keys())


## Cue -> [its takes, volume in dB].
static func build_bank() -> Dictionary:
	var bank := {}
	for id: String in Table.SOUNDS:
		var takes: Array[AudioStream] = []
		for take in Table.SOUNDS[id][0]:
			takes.append(load(PLACE % [id, take + 1]))
		bank[id] = [takes, float(Table.SOUNDS[id][1])]
	return bank
