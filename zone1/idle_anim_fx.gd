extends Node
# Pure pixel-art sprite-sheet idle animation controller for all 6 Zone 1 fighters:
#   - enter2credits: Playing with silver yo-yo (street/panda_idle_yoyo.png)
#   - mags_noctis:   Arms crossed, impatient foot tap (Mags/Mags-Idle.png)
#   - dark_kyubi:    Petting her floating shadow fox (Kyubi/Kyubi-Idle.png)
#   - comet_eclipse: Checking & scrolling smartphone (Comet/Comet-Idle.png)
#   - bowman:        Pulling out notebook & taking notes (Bowman/Bowman-Idle.png)
#   - e_va:          Jumping rope with neon-green plasma whip (EVa/EVa-Idle.png)
#
# Triggers after standing still for IDLE_DELAY seconds and cancels immediately on any action.

const Characters := preload("res://characters.gd")

const CREDITS_IDLE_TEX := preload("res://street/panda_idle_yoyo.png")
const MAGS_IDLE_TEX := preload("res://Mags/Mags-Idle.png")
const KYUBI_IDLE_TEX := preload("res://Kyubi/Kyubi-Idle.png")
const COMET_IDLE_TEX := preload("res://Comet/Comet-Idle.png")
const BOWMAN_IDLE_TEX := preload("res://Bowman/Bowman-Idle.png")
const EVA_IDLE_TEX := preload("res://EVa/EVa-Idle.png")

const IDLE_DELAY := 2.0

# Visual body scales so every fighter stands at least as tall as Comet Eclipse (108 px body)
const CHARACTER_VISUAL_SCALES := {
	Characters.ENTER2CREDITS_ID: 1.08,
	Characters.MAGS_NOCTIS_ID: 1.12,
	Characters.COMET_ECLIPSE_ID: 1.00,
	Characters.BOWMAN_ID: 1.02,
	Characters.EVA_ID: 1.20,
	Characters.DARK_KYUBI_ID: 1.08,
}

# Per-character keyframe choreography:
#   "tex": 3x2 Sprite2D sheet
#   "offset": Sprite2D offset aligning foot baseline to local y = 0
#   "intro": Array of [frame_idx, duration_s] played once on entry
#   "loop":  Array of [frame_idx, duration_s] repeated smoothly while idle
const IDLE_SPECS := {
	Characters.ENTER2CREDITS_ID: {
		"tex": CREDITS_IDLE_TEX,
		"offset": Vector2(0.0, -52.0),
		"intro": [[0, 0.14]],
		"loop": [
			[1, 0.11], [2, 0.22], [3, 0.28], [2, 0.12],
			[4, 0.11], [5, 0.20], [0, 0.34],
		],
	},
	Characters.MAGS_NOCTIS_ID: {
		"tex": MAGS_IDLE_TEX,
		"offset": Vector2(0.0, -84.0),
		"intro": [[0, 0.14], [1, 0.22]],
		"loop": [
			[2, 0.15], [3, 0.10], [1, 0.10],
			[2, 0.15], [3, 0.10], [1, 0.10],
			[4, 0.17], [3, 0.11], [1, 0.44],
		],
	},
	Characters.DARK_KYUBI_ID: {
		"tex": KYUBI_IDLE_TEX,
		"offset": Vector2(0.0, -84.0),
		"intro": [[0, 0.32], [1, 0.24]],
		"loop": [
			[2, 0.32], [3, 0.42], [4, 0.42], [3, 0.36],
			[4, 0.38], [5, 0.34], [0, 0.40], [1, 0.24],
		],
	},
	Characters.COMET_ECLIPSE_ID: {
		"tex": COMET_IDLE_TEX,
		"offset": Vector2(0.0, -84.0),
		"intro": [[0, 0.22], [1, 0.24]],
		"loop": [
			[2, 0.54], [3, 0.46], [4, 0.52], [3, 0.42],
			[2, 0.42], [5, 0.34], [0, 0.36], [1, 0.24],
		],
	},
	Characters.BOWMAN_ID: {
		"tex": BOWMAN_IDLE_TEX,
		"offset": Vector2(0.0, -84.0),
		"intro": [[0, 0.22], [1, 0.24]],
		"loop": [
			[2, 0.36], [3, 0.36], [2, 0.34], [3, 0.34],
			[4, 0.78], [2, 0.32], [3, 0.32], [5, 0.34], [0, 0.30], [1, 0.24],
		],
	},
	Characters.EVA_ID: {
		"tex": EVA_IDLE_TEX,
		"offset": Vector2(0.0, -84.0),
		"intro": [[0, 0.15], [1, 0.13]],
		"loop": [
			[2, 0.11], [3, 0.14], [4, 0.12], [5, 0.13], [1, 0.11],
		],
	},
}

var owner_actor: Node2D = null
var fighter_sprites: Dictionary = {} # character_id -> Sprite2D/AnimatedSprite2D
var kyubi_sprite: Node = null
var idle_sprite: Sprite2D = null

var idle_wait := 0.0
var idle_t := -1.0
var active_character := ""
# LAST CALL (Mark, 2026-12-28): at low health the hero's idle is Kane's
# worn-out loop (6 frames, 6 fps), starting soon after they stop. Only while
# idle, so fighting stays readable.
var low_health := false
var _mode := ""                  # "normal" or "low" for the idle playing now
const LOW_DELAY := 0.35
const LOW_FPS := 6.0
const LOW_IDLE_TEX := {
	Characters.ENTER2CREDITS_ID: "res://hud/last_call/panda_low_health_idle.png",
	Characters.MAGS_NOCTIS_ID: "res://hud/last_call/mags_low_health_idle.png",
	Characters.COMET_ECLIPSE_ID: "res://hud/last_call/comet_low_health_idle.png",
	Characters.BOWMAN_ID: "res://hud/last_call/bowman_low_health_idle.png",
	Characters.EVA_ID: "res://hud/last_call/eva_low_health_idle.png",
	Characters.DARK_KYUBI_ID: "res://hud/last_call/kyubi_low_health_idle.png",
}


func _low_ok(character_id: String) -> bool:
	return low_health and LOW_IDLE_TEX.has(character_id) and ResourceLoader.exists(LOW_IDLE_TEX[character_id])


func setup(
	actor_node: Node2D,
	p_hero: Sprite2D,
	p_mags: AnimatedSprite2D,
	p_comet: AnimatedSprite2D,
	p_bowman: AnimatedSprite2D,
	p_eva: AnimatedSprite2D,
	p_kyubi: AnimatedSprite2D
) -> void:
	owner_actor = actor_node
	kyubi_sprite = p_kyubi
	fighter_sprites = {
		Characters.ENTER2CREDITS_ID: p_hero,
		Characters.MAGS_NOCTIS_ID: p_mags,
		Characters.COMET_ECLIPSE_ID: p_comet,
		Characters.BOWMAN_ID: p_bowman,
		Characters.EVA_ID: p_eva,
		Characters.DARK_KYUBI_ID: p_kyubi,
	}

	idle_sprite = Sprite2D.new()
	idle_sprite.hframes = 3
	idle_sprite.vframes = 2
	idle_sprite.centered = true
	idle_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	idle_sprite.visible = false
	if owner_actor != null:
		owner_actor.add_child(idle_sprite)


func is_playing() -> bool:
	return idle_t >= 0.0 and not active_character.is_empty()


func _sample_frame(spec: Dictionary, elapsed: float) -> int:
	var intro: Array = spec["intro"]
	var loop_arr: Array = spec["loop"]
	var acc := 0.0
	for item in intro:
		var dur: float = float(item[1])
		if elapsed < acc + dur:
			return int(item[0])
		acc += dur
	var loop_len := 0.0
	for item in loop_arr:
		loop_len += float(item[1])
	if loop_len <= 0.0001:
		return 0
	var lt := fmod(elapsed - acc, loop_len)
	var lacc := 0.0
	for item in loop_arr:
		var dur: float = float(item[1])
		if lt < lacc + dur:
			return int(item[0])
		lacc += dur
	return int(loop_arr[loop_arr.size() - 1][0])


func step(dt: float, character_id: String, flip_h: bool, can_idle: bool) -> void:
	if not can_idle or not IDLE_SPECS.has(character_id) or (not active_character.is_empty() and active_character != character_id):
		if is_playing() or idle_wait > 0.0:
			cancel()
		return

	var want := "low" if _low_ok(character_id) else "normal"
	if is_playing() and _mode != want:
		cancel()
	if not is_playing():
		idle_wait += dt
		if idle_wait < (LOW_DELAY if want == "low" else IDLE_DELAY):
			return
		_begin(character_id, flip_h)

	idle_t += dt
	if _mode == "low":
		var lspr: Node = fighter_sprites.get(character_id, null)
		if lspr != null:
			lspr.visible = false
		if idle_sprite != null:
			idle_sprite.visible = true
			idle_sprite.flip_h = flip_h
			idle_sprite.frame = int(idle_t * LOW_FPS) % 6
		return
	var spec: Dictionary = IDLE_SPECS[character_id]
	var base_spr: Node = fighter_sprites.get(character_id, null)
	if base_spr != null:
		base_spr.visible = false
	if idle_sprite != null:
		idle_sprite.visible = true
		idle_sprite.flip_h = flip_h
		idle_sprite.frame = _sample_frame(spec, idle_t)
	if character_id == Characters.DARK_KYUBI_ID and kyubi_sprite != null and "idle_hide_front_beast" in kyubi_sprite:
		kyubi_sprite.idle_hide_front_beast = true
		kyubi_sprite.sync_beasts()


func _begin(character_id: String, flip_h: bool) -> void:
	active_character = character_id
	idle_t = 0.0
	var spec: Dictionary = IDLE_SPECS[character_id]
	var base_spr: Node = fighter_sprites.get(character_id, null)
	if base_spr != null:
		base_spr.visible = false
	_mode = "low" if _low_ok(character_id) else "normal"
	if idle_sprite != null:
		var vsc: float = float(CHARACTER_VISUAL_SCALES.get(character_id, 1.0))
		idle_sprite.hframes = 6 if _mode == "low" else 3
		idle_sprite.vframes = 1 if _mode == "low" else 2
		idle_sprite.texture = load(LOW_IDLE_TEX[character_id]) if _mode == "low" else spec["tex"]
		idle_sprite.offset = spec["offset"]
		idle_sprite.position = Vector2.ZERO
		idle_sprite.scale = Vector2(vsc, vsc)
		idle_sprite.flip_h = flip_h
		idle_sprite.frame = 0 if _mode == "low" else _sample_frame(spec, 0.0)
		idle_sprite.visible = true
	if character_id == Characters.DARK_KYUBI_ID and kyubi_sprite != null and "idle_hide_front_beast" in kyubi_sprite:
		kyubi_sprite.idle_hide_front_beast = true
		kyubi_sprite.sync_beasts()


func cancel() -> void:
	var prev := active_character
	idle_wait = 0.0
	idle_t = -1.0
	active_character = ""
	_mode = ""
	if idle_sprite != null:
		idle_sprite.visible = false
	if not prev.is_empty():
		var base_spr: Node = fighter_sprites.get(prev, null)
		if base_spr != null:
			base_spr.visible = true
	if prev == Characters.DARK_KYUBI_ID and kyubi_sprite != null and "idle_hide_front_beast" in kyubi_sprite:
		kyubi_sprite.idle_hide_front_beast = false
		kyubi_sprite.sync_beasts()


func cleanup() -> void:
	cancel()
	if is_instance_valid(idle_sprite):
		idle_sprite.queue_free()
