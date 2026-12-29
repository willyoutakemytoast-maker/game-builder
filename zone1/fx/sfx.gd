extends Node
# Hit sounds (arcade classics polish, part 1 #1): short synthesized clips in
# res://sfx/, played from a small pool so overlapping hits don't cut each
# other off. Each play gets a little random pitch so repeats don't drone.
# Same switch style as fx/juice.gd: sound_on = false is the old silent game.

static var sound_on := true
const GameStateScript := preload("res://game_state.gd")

const CLIPS := {
	"hit_light": preload("res://sfx/hit_light.wav"),
	"hit_heavy": preload("res://sfx/hit_heavy.wav"),
	"hit_finisher": preload("res://sfx/hit_finisher.wav"),
	"hit_block": preload("res://sfx/hit_block.wav"),
	"hero_hurt": preload("res://sfx/hero_hurt.wav"),
	"thud": preload("res://sfx/thud.wav"),
	"break": preload("res://sfx/break.wav"),
	"heartbeat": preload("res://sfx/heartbeat.wav"),   # LAST CALL, 1 HP
}
# Loudness per clip (dB) and the shortest gap between two plays of one clip.
const VOLUME := {"hit_light": -7.0, "hit_heavy": -5.0, "hit_finisher": -3.0, "hit_block": -8.0,
	"hero_hurt": -5.0, "thud": -9.0, "break": -6.0, "heartbeat": -12.0}
const MIN_GAP_MS := 45
const VOICES := 8

var _pool: Array[AudioStreamPlayer] = []
var _last_ms := {}
var plays := 0                    # for tests
var last_clip := ""               # for tests


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameStateScript.ensure_settings()
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = GameStateScript.SFX_BUS
		add_child(p)
		_pool.append(p)


func play(clip: String, pitch_jitter: float = 0.06, volume_add: float = 0.0) -> void:
	if not sound_on or not CLIPS.has(clip):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_ms.get(clip, -100000)) < MIN_GAP_MS:
		return
	_last_ms[clip] = now
	var p: AudioStreamPlayer = null
	for cand in _pool:
		if not cand.playing:
			p = cand
			break
	if p == null:
		p = _pool[plays % _pool.size()]
	p.stream = CLIPS[clip]
	p.volume_db = float(VOLUME.get(clip, -6.0)) + volume_add
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()
	plays += 1
	last_clip = clip
