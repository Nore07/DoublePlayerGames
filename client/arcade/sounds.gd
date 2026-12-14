extends AudioStreamPlayer

# Short original synth cues. No audio decoding or file lookups on a beat.
const RATE := 22050
const PITCHES := [196.0, 293.66, 392.0, 493.88, 587.33, 783.99, 987.77]
static var samples: Array[AudioStreamWAV] = []


func _ready() -> void:
	max_polyphony = 4
	volume_db = -12
	if not samples.is_empty():
		return
	for hz in PITCHES:
		var sample := AudioStreamWAV.new()
		sample.mix_rate = RATE
		sample.format = AudioStreamWAV.FORMAT_16_BITS
		var data := PackedByteArray()
		var length := int(RATE * 0.145)
		data.resize(length * 2)
		for i in length:
			var t := float(i) / RATE
			var x: float = TAU * hz * t
			var envelope := minf(1, t * 300) * pow(1.0 - float(i) / length, 2)
			data.encode_s16(i * 2, int((sin(x) + 0.26 * sin(x * 2)) * 19000 * envelope))
		sample.data = data
		samples.append(sample)


func cue(note: int) -> void:
	stream = samples[clampi(note, 0, samples.size() - 1)]
	play()
