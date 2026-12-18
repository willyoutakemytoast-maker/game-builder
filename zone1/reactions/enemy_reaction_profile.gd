class_name EnemyReactionProfile
extends Resource
# Reusable template configuration for an enemy type's damage reaction systems:
#   - Forward-leaning hit stun (light & deep leans, feet planted)
#   - Airborne launch arc (recoil, rise, fall, pavement impact, bounce, settle)
#   - Grounded knockdown (deep lean -> kneeling -> flat prone -> get-up recovery)
#   - Grounded stomp acceptance (strictly flat prone, once per knockdown)
#   - Defeated state (airborne KO completes arc & settles; ground KO stays down through fade)
#
# Any future enemy type can instantiate EnemyReactionProfile with its own textures
# (or call create_generic() to use a fallback hurt/base sprite with the exact same
# state machine, timings, signals, and rules).

const DEFAULT_THUG_LEAN := preload("res://reactions/Thug-Lean.png")
const DEFAULT_THUG_LAUNCH := preload("res://reactions/Thug-Launch.png")
const DEFAULT_THUG_GROUND := preload("res://reactions/Thug-Reactions.png")
const DEFAULT_THUG_HURT := preload("res://street/thug_hurt.png")

# Base/idle sprite anchor restored on recovery.
@export var base_offset := Vector2(0, -50)
@export var shadow_radius := Vector2(28.0, 5.0)
@export var shadow_color := Color(0.086, 0.078, 0.149, 0.58)

# Forward-leaning damage reactions (Thug-Lean.png: 2x1 cells of 128x128, pivot (64, 128)).
@export var lean_texture: Texture2D = null
@export var lean_hframes := 2
@export var lean_vframes := 1
@export var lean_offset := Vector2(0, -64)
@export var lean_frames: Array[int] = [0, 1]
@export var lean_default_duration := 0.34

# Airborne launch reaction (Thug-Launch.png: 3x2 cells of 128x128, pivot (64, 128)).
@export var launchable := true
@export var launch_texture: Texture2D = null
@export var launch_hframes := 3
@export var launch_vframes := 2
@export var launch_offset := Vector2(0, -64)
@export var launch_recoil_time := 0.07
@export var launch_peak := 85.0
@export var launch_distance := 104.0
@export var launch_duration := 0.68
@export var launch_bounce_duration := 0.16
@export var launch_bounce_peak := 6.0

# Grounded knockdown, prone, stomp and get-up (Thug-Reactions.png: 4x1 cells of 160x128, offset -54).
@export var knockdownable := true
@export var ground_texture: Texture2D = null
@export var ground_hframes := 4
@export var ground_vframes := 1
@export var ground_offset := Vector2(0, -54)
@export var kneel_frame := 2
@export var prone_frame := 3
@export var fall_duration := 0.16
@export var fall_lean_threshold := 0.09
@export var knockdown_duration := 0.78
@export var stomp_hold_duration := 0.85
@export var getup_kneel_threshold := 0.26
@export var getup_lean_threshold := 0.13
@export var recovery_pause := 0.12
@export var stomp_flash_duration := 0.13

# Defeated hold + fade timing.
@export var defeated_stomp_hold := 0.45
@export var defeated_ground_hold := 0.18
@export var defeated_launch_hold := 0.28
@export var defeated_fade_duration := 0.16

# Optional fallback hurt sheet for enemy types without dedicated reaction sheets yet.
@export var fallback_hurt_texture: Texture2D = null
@export var fallback_hurt_hframes := 4
@export var fallback_hurt_vframes := 1

static func create_thug_default() -> EnemyReactionProfile:
	var p := EnemyReactionProfile.new()
	p.base_offset = Vector2(0, -50)
	p.lean_texture = DEFAULT_THUG_LEAN
	p.lean_hframes = 2
	p.lean_vframes = 1
	p.lean_offset = Vector2(0, -64)
	p.lean_frames = [0, 1]
	p.launch_texture = DEFAULT_THUG_LAUNCH
	p.launch_hframes = 3
	p.launch_vframes = 2
	p.launch_offset = Vector2(0, -64)
	p.ground_texture = DEFAULT_THUG_GROUND
	p.ground_hframes = 4
	p.ground_vframes = 1
	p.ground_offset = Vector2(0, -54)
	p.fallback_hurt_texture = DEFAULT_THUG_HURT
	p.fallback_hurt_hframes = 4
	p.fallback_hurt_vframes = 1
	return p

static func create_generic(
	hurt_tex: Texture2D = null,
	sprite_base_offset: Vector2 = Vector2(0, -50),
	hurt_hframes: int = 4,
	hurt_vframes: int = 1
) -> EnemyReactionProfile:
	var p := EnemyReactionProfile.new()
	p.base_offset = sprite_base_offset
	p.lean_offset = sprite_base_offset
	p.launch_offset = sprite_base_offset
	p.ground_offset = sprite_base_offset
	p.fallback_hurt_texture = hurt_tex
	p.fallback_hurt_hframes = maxi(1, hurt_hframes)
	p.fallback_hurt_vframes = maxi(1, hurt_vframes)
	return p
