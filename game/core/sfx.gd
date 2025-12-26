extends Node
## Short, synthesized non-musical cues. No streams are allocated during combat.
var voices: Array[AudioStreamPlayer] = []
var clips := {}
var index := 0
var muted := false:
	set(value):
		muted = value
		if muted:
			_silence()

func _silence() -> void:
	for voice in voices:
		voice.stop()
		voice.stream = null

func _exit_tree() -> void:
	_silence()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Accelerated headless matches can finish before the dummy mixer drains.
	# Never enqueue playback when the process has no audio output.
	if DisplayServer.get_name() == "headless" and AudioServer.get_driver_name() == "Dummy":
		return
	for i in 7:
		var player := AudioStreamPlayer.new()
		add_child(player)
		voices.append(player)
	clips["cannon"] = [_make(275,43,.24),-15]
	clips["spark"] = [_make(1320,119,.16),-16]
	clips["jump"] = [_make(270,640,.13),-17]
	clips["coin"] = [_texture("coin",.32),-14]
	clips["boom"] = [_texture("boom",.5),-11]
	clips["rain"] = [_texture("rain",.45),-14]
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

func _texture(id: String, seconds: float) -> AudioStreamWAV:
	# Local noise keeps presentation independent of wave and combat randomness.
	var noise := RandomNumberGenerator.new()
	noise.seed = 492
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 24000
	var count := int(seconds * wave.mix_rate)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var low := 0.0
	for i in count:
		var t := float(i) / wave.mix_rate
		var f := t / seconds
		var sample := noise.randf_range(-1.0,1.0)
		low = lerpf(low, sample, 0.09)
		match id:
			"coin":
				var age := t if t < 0.11 else t - 0.11
				sample = (0.53 * sin(11630 * age) + 0.29 * sin(17280 * age) + 0.14 * sample) * exp(-21.0 * age)
			"boom":
				sample = low * 1.6 + sin(450 * t - 300 * t * t) * 0.53 + sample * 0.15
			"rain":
				sample = (sample - low) * (0.44 + 0.27 * cos(59 * t))
		var volume := minf(t*540.,1.) * (1.-f)
		bytes.encode_s16(i*2, int(31000 * clampf(sample*volume,-1.,1.)))
	wave.data = bytes
	return wave

func cue(id: String) -> void:
	if muted or voices.is_empty():
		return
	var voice := voices[index]
	index=(index+1)%voices.size()
	voice.stream=clips[id][0]
	voice.volume_db=clips[id][1]
	voice.play()
