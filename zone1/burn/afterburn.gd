extends Node2D
# Afterburn: once an enemy gets up from the burn it keeps smouldering for a
# few seconds - flames licking up its body and embers drifting off it - then
# the fire dies down. Orange for ordinary fire, green when Rosa lit it.
# Cosmetic only (no damage). A child of the enemy, so it follows it and scales
# with depth like the enemy does; the enemy's origin is at its feet.

const ORANGE := preload("res://burn/AfterburnOrange.png")
const GREEN := preload("res://rosa/flames.png")   # Rosa's own flames
const FRAME := Vector2(80, 96)
const FRAMES := 8
const DURATION := 3.0
const FADE := 1.0            # the last second: flames shrink and thin out
const EMBER_EVERY := 0.07

var green := false
var age := 0.0
var _ember_t := 0.0
var _embers: Array = []      # [pos, vel, life, max_life]
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	z_index = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(dt: float) -> void:
	step(dt)


func step(dt: float) -> void:
	age += dt
	_ember_t += dt
	var strength := strength_now()
	while _ember_t >= EMBER_EVERY:
		_ember_t -= EMBER_EVERY
		if _rng.randf() < strength:
			_embers.append([Vector2(_rng.randf_range(-22.0, 22.0), _rng.randf_range(-70.0, -20.0)),
				Vector2(_rng.randf_range(-8.0, 8.0), _rng.randf_range(-46.0, -26.0)), 0.0, _rng.randf_range(0.45, 0.8)])
	for em in _embers:
		em[0] += em[1] * dt
		em[2] += dt
	_embers = _embers.filter(func(em): return em[2] < em[3])
	queue_redraw()
	if age >= DURATION:
		queue_free()


# 1 while smouldering, falling to 0 over the last FADE seconds.
func strength_now() -> float:
	return clampf((DURATION - age) / FADE, 0.0, 1.0)


func _draw() -> void:
	var s := strength_now()
	if s <= 0.0:
		return
	var tex: Texture2D = GREEN if green else ORANGE
	var f := int(age * 13.0) % FRAMES
	var src := Rect2(Vector2(f * FRAME.x, 0), FRAME)
	# Flames up the body: about 3/4 of the body width, a bit over half its
	# height, shrinking as they die down. Bottom edge at the feet.
	var w := FRAME.x * 0.72
	var h := FRAME.y * (0.42 + 0.22 * s)
	var flicker := 0.9 + 0.1 * sin(age * 23.0)
	draw_texture_rect_region(tex, Rect2(-w * 0.5, -h - 4.0, w, h), src, Color(1, 1, 1, 0.85 * s * flicker))
	var ember_col := Color("d9ff6a") if green else Color("ffc45a")
	for em in _embers:
		var a := (1.0 - float(em[2]) / float(em[3])) * s
		draw_rect(Rect2(em[0].round(), Vector2(2, 2)), Color(ember_col, a))
