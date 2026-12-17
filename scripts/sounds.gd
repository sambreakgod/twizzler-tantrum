extends Node

# Short original synthesized Foley, generated once at startup.
const RATE := 22050
var enabled := true
var clips: Dictionary = {}
var players: Array[AudioStreamPlayer] = []
var next_player := 0

func _ready() -> void:
	for effect in ["microwave", "appliance_button", "blender", "sizzle", "twizzler_voice", "slap", "heavy_slap", "sob", "jordan_shout", "jordan_praise", "bounce", "chew", "swallow", "burp"]:
		clips[effect] = _make_clip(effect)
	for index in range(5):
		var player := AudioStreamPlayer.new()
		player.volume_db = -8.0
		add_child(player)
		players.append(player)

func play(effect: String) -> void:
	if not enabled:
		return
	var player := players[next_player]
	next_player = (next_player + 1) % players.size()
	player.stream = clips[effect]
	player.play()

func stop() -> void:
	for player in players:
		player.stop()

func _make_clip(effect: String) -> AudioStreamWAV:
	var duration: float = {"microwave": 2.1, "appliance_button": 0.23, "blender": 1.95, "sizzle": 0.55, "twizzler_voice": 0.70, "slap": 0.18, "heavy_slap": 0.27, "sob": 0.79, "jordan_shout": 0.75, "jordan_praise": 0.62, "bounce": 0.12, "chew": 0.65, "swallow": 0.23, "burp": 0.49}[effect]
	var pcm := PackedByteArray()
	pcm.resize(int(duration * RATE) * 2)
	var noise := RandomNumberGenerator.new()
	noise.seed = 529
	var phase := 0.0
	for index in range(pcm.size() / 2):
		var t := float(index) / RATE
		var fade := clampf((duration - t) * 55, 0, 1) * minf(t * 400, 1)
		var sample := 0.0
		var grit := noise.randf_range(-1, 1)
		match effect:
			"appliance_button", "microwave":
				var beat := fmod(t, 0.23)
				var beep := sin(TAU * 830 * t) * exp(-beat * 38) * 0.25
				var motor := sin(TAU * 88 * t) * 0.09 if effect == "microwave" else 0.0
				sample = beep + motor
			"blender":
				phase += TAU * (115 + sin(t * 8) * 36 + t * 90) / RATE
				sample = (sin(phase) * 0.19 + sin(phase * 3) * 0.12 + grit * 0.14) * minf(t * 6, 1)
			"sizzle":
				sample = grit * (0.14 + 0.35 * absf(sin(t * t * 830))) * exp(-t * 4)
			"twizzler_voice":
				phase += TAU * (375 - t * 120 + sin(t * 25) * 42) / RATE
				sample = (sin(phase) * 0.27 + sin(phase * 3) * 0.14) * absf(sin(t * 16))
			"slap", "heavy_slap":
				var heavy := effect == "heavy_slap"
				phase += TAU * lerpf(185, 64 if heavy else 94, minf(1, t * 14)) / RATE
				var crack := grit * 0.65 * exp(-t * 86)
				var thud := sin(phase) * (0.55 if heavy else 0.33) * exp(-t * 19)
				var ring := sin(phase * 2.5) * 0.16 * exp(-t * 26)
				sample = crack + thud + ring
			"jordan_shout", "jordan_praise", "sob":
				var pleading := effect == "sob"
				var pitch := 305.0 if pleading else 120.0
				var beat := fmod(t, 0.19 if pleading else 0.15)
				var shape := sin(PI * beat / (0.19 if pleading else 0.15))
				phase += TAU * (pitch + (42 if effect == "jordan_praise" else 28) * sin(t * 16)) / RATE
				var vowel := sin(phase) * 0.24 + sin(phase * 3) * 0.12 + sin(phase * 5) * 0.05
				sample = (vowel + grit * 0.04) * shape
			"bounce":
				phase += TAU * lerpf(390, 130, t / duration) / RATE
				sample = sin(phase) * exp(-t * 35) * 0.45
			"chew":
				var pulse := fmod(t, 0.22)
				sample = (grit * 0.33 + sin(TAU * 105 * t) * 0.25) * exp(-pulse * 35)
			"swallow":
				phase += TAU * (210 + sin(t * 14) * 140) / RATE
				sample = sin(phase) * exp(-t * 11) * 0.36
			"burp":
				phase += TAU * (68 + 25 * sin(t * 17)) / RATE
				sample = (sin(phase) + 0.55 * sin(phase * 2.0) + 0.16 * grit) * 0.32
		pcm.encode_s16(index * 2, int(sample * fade * 27500))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	clip.data = pcm
	return clip
