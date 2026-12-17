extends Node

# Short original synthesized Foley, generated once at startup.
const RATE := 22050
var enabled := true
var clips: Dictionary = {}
var players: Array[AudioStreamPlayer] = []
var next_player := 0

func _ready() -> void:
	for effect in ["slap", "bounce", "chew", "swallow", "burp"]:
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
	var duration: float = {"slap": 0.15, "bounce": 0.12, "chew": 0.65, "swallow": 0.23, "burp": 0.49}[effect]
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
			"slap":
				sample = (grit * 0.65 + sin(TAU * 135 * t) * 0.35) * exp(-t * 34)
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
