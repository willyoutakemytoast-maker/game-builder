extends Sprite2D
# Both sheets face left. The feet in each 112 x 104 cell end at y=102.
const WALK := preload("res://street/thug_walk.png")
const PUNCH := preload("res://street/thug_punch.png")
const HURT := preload("res://street/thug_hurt.png")
const DOWN_FRAME := 0.12
const DOWN_HOLD := 0.28
var walk_speed := 94.0
const STRIDE := 13.0
const PUNCH_FRAME := 0.075
const IMPACT := 4
const ATTACK_PERIOD := 1.05
const REACH := 64.0
const DEPTH_TOLERANCE := 18.0
const BODY_WIDTH := 32.0
var travel := 0.0
var punch_time := -1.0
var next_attack := 0.0
var stunned := 0.0
var stunned_total := 0.0
var down := false
var down_time := 0.0
var grounded := false
var grounded_time := 0.0
const KNOCKDOWN_TIME := 0.85
var base_tint := Color.WHITE

func _init() -> void:
	texture = PUNCH
	hframes = 4
	vframes = 2
	offset.y = -50
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func guard() -> void:
	texture = PUNCH
	hframes = 4
	vframes = 2
	frame = 0
	travel = 0.0

func show_hurt(index: int) -> void:
	texture = HURT
	hframes = 4
	vframes = 1
	frame = clampi(index, 0, 3)

func walk_to(goal: Vector2, dt: float) -> void:
	var before := position
	position = position.move_toward(goal, walk_speed * dt)
	var distance := before.distance_to(position)
	if distance < 0.001:
		guard()
		return
	texture = WALK
	hframes = 4
	vframes = 2
	travel = fmod(travel + distance, STRIDE * 8.0)
	frame = floori(travel / STRIDE)

func stagger(duration: float) -> void:
	if down or grounded:
		return
	punch_time = -1.0
	stunned = duration
	stunned_total = maxf(duration, 0.001)
	modulate = base_tint
	show_hurt(0)

func knock_down(duration: float = KNOCKDOWN_TIME) -> void:
	if down:
		return
	grounded = true
	grounded_time = duration
	punch_time = -1.0
	stunned = 0.0
	modulate = base_tint
	show_hurt(3)

func begin_knockdown(lying: bool = false) -> void:
	down = true
	grounded = false
	down_time = 0.0 if not lying else 3.0 * DOWN_FRAME
	punch_time = -1.0
	stunned = 0.0
	modulate = base_tint
	show_hurt(3 if lying else 0)

# Returns true when the knockdown has finished and the sprite can be removed.
func advance_knockdown(dt: float) -> bool:
	down_time += dt
	var index := mini(floori(down_time / DOWN_FRAME), 3)
	show_hurt(index)
	return down_time >= 4.0 * DOWN_FRAME + DOWN_HOLD

# True for just one update at contact. Lock facing during a swing, but test
# the player's current position on the extended fist, so dodges work.
func advance(dt: float, player: Vector2, goal: Vector2) -> bool:
	next_attack = maxf(0.0, next_attack - dt)
	if grounded:
		grounded_time -= dt
		if grounded_time <= 0.0:
			grounded = false
			grounded_time = 0.0
			guard()
			return false
		if grounded_time < 0.13:
			show_hurt(1)
		elif grounded_time < 0.26:
			show_hurt(2)
		else:
			show_hurt(3)
		return false
	stunned = maxf(0.0, stunned - dt)
	if stunned > 0.0:
		var progress := 1.0 - stunned / stunned_total
		show_hurt(0 if progress < 0.5 else 1)
		return false
	modulate = base_tint
	var gap := player - position
	if punch_time >= 0.0:
		var previous := frame
		punch_time += dt
		frame = mini(floori(punch_time / PUNCH_FRAME), 7)
		var contact := previous < IMPACT and frame >= IMPACT
		if punch_time >= 8 * PUNCH_FRAME:
			punch_time = -1.0
			guard()
		var forward := gap.x if flip_h else -gap.x
		return contact and forward >= 0 and forward < REACH and absf(gap.y) < DEPTH_TOLERANCE

	flip_h = gap.x > 0
	if absf(gap.x) < 58.0 and absf(gap.y) < DEPTH_TOLERANCE:
		guard()
		if next_attack <= 0.0:
			next_attack = ATTACK_PERIOD
			punch_time = 0.0
			# Preserve point-blank contact if the two bodies already overlap.
			if absf(gap.x) < BODY_WIDTH:
				punch_time = IMPACT * PUNCH_FRAME
				frame = IMPACT
				return true
	else:
		walk_to(goal, dt)
	return false
