extends Node
## Original theatrical cues. A quarter beat is 125 ms. Each scene has 40 ticks.
const SCORES := {
	&"white_snake": "D..tD.g...t.D.t.G...t.t.D.g.D.t.G.......",
	&"liang_zhu": "g...c.c...d.c...g...c...c.c.d...g.......",
	&"mulan": "D.D.ttD.D.ttD.t.DtttG...c...d...g.......",
}
const RATE := 24000
static var samples := {}
var voices := {}
var tick := -1

func _ready() -> void:
	for id in ["G","g","D","d","t","c"]:
		if not samples.has(id): samples[id] = _synthesize(id)
		var v := AudioStreamPlayer.new()
		v.stream = samples[id]
		v.max_polyphony = 4
		add_child(v)
		voices[id] = v

func cue(play: StringName, seconds: float) -> void:
	var target := floori(seconds * 8)
	if target < tick: tick = -1
	var score: String = SCORES[play]
	while tick < target:
		tick += 1
		if tick < score.length() and score[tick] != ".": voices[score[tick]].play()

static func _synthesize(id: String) -> AudioStreamWAV:
	var gong := id in ["g","G"]
	var wood := id == "c"
	var hz: float = {"G":174.0,"g":397.0,"D":104.0,"d":156.0,"t":273.0,"c":866.0}[id]
	var frames := int(RATE * (1.55 if gong else (0.12 if wood else 0.36)))
	var bytes := PackedByteArray()
	bytes.resize(frames*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 243
	for i in frames:
		var t := float(i)/RATE
		var a := TAU*hz*t
		var noise := rng.randf_range(-1,1)
		var y: float
		if gong:
			var p := a*(1.0 + (0.095 if id=="G" else -0.072)*exp(-6*t))
			y = (sin(p)*0.40+sin(p*1.567)*0.24+sin(p*2.43)*0.16+sin(p*3.76)*0.13+sin(p*1.013)*0.18)*exp(-2.8*t)
			y += (noise*0.34+sin(a*5.37)*0.21+sin(a*6.89)*0.16)*exp(-16*t)
		else:
			var p := a + (2.0 if wood else 12.0)*(1.0-exp(-42*t))
			y = (sin(p)*0.76+sin(p*1.59)*0.25+sin(p*2.13)*0.16)*exp((-47 if wood else -16)*t)
			y += noise*exp(-93*t)*0.58
		var gain := 0.29 if id in ["G","D"] else 0.16
		bytes.encode_s16(i*2,roundi(32767*gain*y*minf(t*2800,1.0)*minf(1.0,(frames-i)/500.0)))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	return stream
