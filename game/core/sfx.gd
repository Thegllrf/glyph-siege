extends Node
## Short, synthesized non-musical cues. No streams are allocated during combat.
var voices: Array[AudioStreamPlayer] = []
var clips := {}
var index := 0
var muted := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 7:
		var player := AudioStreamPlayer.new()
		add_child(player)
		voices.append(player)
	clips["cannon"] = [_make(275,43,.24),-15]
	for item in [["bolt",680,130,.11,-20],["pierce",1400,200,.19,-18],["hit",190,41,.29,-11],["evolve",118,1570,.46,-14],["start",560,850,.083,-14],["end",380,68,.42,-12]]:
		clips[item[0]] = [_make(item[1],item[2],item[3]),item[4]]

func _make(from_hz: float, to_hz: float, seconds: float) -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.format=AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate=24000
	var count := int(seconds*wave.mix_rate)
	var bytes := PackedByteArray()
	bytes.resize(count*2)
	var phase := 0.0
	for i in count:
		var f := float(i)/count
		phase+=TAU*lerpf(from_hz,to_hz,sqrt(f))/wave.mix_rate
		var pulse := sin(phase)*.72 + sin(phase*2.14)*.23
		bytes.encode_s16(i*2,int(pulse*30000*minf(f*45,1.0)*(1.-f)*(1.-f)))
	wave.data=bytes
	return wave

func cue(id: String) -> void:
	if muted:
		return
	var voice := voices[index]
	index=(index+1)%voices.size()
	voice.stream=clips[id][0]
	voice.volume_db=clips[id][1]
	voice.play()
