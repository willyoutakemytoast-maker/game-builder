extends Node2D
# Afterburn: once an enemy gets up from the burn it smoulders for a few
# seconds, then the fire dies out. Orange for ordinary fire, green for Rosa's.
# Clean, arcade-style read:
#  - a heat flicker on the enemy's own sprite (its colours pulse toward the
#    fire colour and back), easing off as it cools;
#  - three small crisp pixel flames sitting ON the silhouette - head and both
#    shoulders - found from the enemy's current animation frame, so they ride
#    the body as it walks and punches;
#  - a few embers and a thin wisp of smoke.
# Cosmetic only. A child of the enemy (origin at its feet, scales with depth).

const DURATION := 3.0
const FADE := 1.0
const PALETTES := {
	false: [Color("5a0e08"), Color("d2401a"), Color("ff9a2a"), Color("ffe58a")],   # outline, body, inner, core
	true: [Color("0d3a12"), Color("2fb43a"), Color("8cf04a"), Color("eaffb0")],
}
const TINT := {false: Color(1.0, 0.62, 0.38), true: Color(0.66, 1.0, 0.5)}

var green := false
var age := 0.0
var _rng := RandomNumberGenerator.new()
var _embers: Array = []        # [pos, vel, life, max_life]
var _smoke: Array = []         # [pos, life, max_life]
var _ember_t := 0.0
var _smoke_t := 0.0
var _spots: Array = []         # flame anchor points on the silhouette (local px)
var _seed := [0.0, 1.3, 2.1, 3.4, 4.3]
const FRACS := [0.24, 0.38, 0.5, 0.62, 0.76]          # across the body: shoulder .. head .. shoulder
const SIZES := [[14.0, 9.0], [20.0, 11.0], [26.0, 13.0], [20.0, 11.0], [14.0, 9.0]]   # [height, width] art px
var _host: Sprite2D
static var _tops_cache := {}    # "texture rid:frame" -> [left, head, right] tops


func _ready() -> void:
	_rng.randomize()
	z_index = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_host = get_parent() as Sprite2D
	for i in _seed.size():
		_seed[i] = _rng.randf() * TAU


func _process(dt: float) -> void:
	step(dt)


func _exit_tree() -> void:
	if is_instance_valid(_host):
		_host.self_modulate = Color(1, 1, 1, _host.self_modulate.a)


func strength_now() -> float:
	return clampf((DURATION - age) / FADE, 0.0, 1.0)


func step(dt: float) -> void:
	age += dt
	var s := strength_now()
	# Heat flicker on the enemy's own sprite.
	if is_instance_valid(_host):
		var pulse := 0.5 + 0.5 * sin(age * 11.0)
		var k := (0.38 + 0.3 * pulse) * s
		var t: Color = TINT[green]
		_host.self_modulate = Color(lerpf(1.0, t.r, k), lerpf(1.0, t.g, k), lerpf(1.0, t.b, k), _host.self_modulate.a)
	_spots = _silhouette_spots()
	_ember_t += dt
	while _ember_t >= 0.09:
		_ember_t -= 0.09
		if _rng.randf() < s and not _spots.is_empty():
			var p: Vector2 = _spots[_rng.randi() % _spots.size()]
			_embers.append([p + Vector2(_rng.randf_range(-3, 3), -6), Vector2(_rng.randf_range(-10, 10), _rng.randf_range(-40, -24)), 0.0, _rng.randf_range(0.4, 0.7)])
	_smoke_t += dt
	while _smoke_t >= 0.22:
		_smoke_t -= 0.22
		if not _spots.is_empty():
			_smoke.append([_spots[2] + Vector2(_rng.randf_range(-6, 6), -20), 0.0, 0.9])
	for em in _embers:
		em[0] += em[1] * dt
		em[2] += dt
	_embers = _embers.filter(func(em): return em[2] < em[3])
	for sm in _smoke:
		sm[0] += Vector2(sin(age * 3.0 + sm[0].x) * 6.0, -22.0) * dt
		sm[1] += dt
	_smoke = _smoke.filter(func(sm): return sm[1] < sm[2])
	queue_redraw()
	if age >= DURATION:
		queue_free()


# Head and shoulder points of the current frame: the top opaque pixel at the
# middle column and at a third of the way in from each side.
func _silhouette_spots() -> Array:
	if not is_instance_valid(_host) or _host.texture == null:
		return [Vector2(-18, -60), Vector2(-9, -70), Vector2(0, -80), Vector2(9, -70), Vector2(18, -60)]
	var key := "%d:%d:%d:%d" % [_host.texture.get_rid().get_id(), _host.frame, _host.hframes, _host.vframes]
	var tops: Array = _tops_cache.get(key, [])
	if tops.is_empty():
		tops = _measure_tops()
		_tops_cache[key] = tops
	var out: Array = []
	for t in tops:
		var p: Vector2 = t
		if _host.flip_h:
			p.x = -p.x
		out.append(p)
	return out


func _measure_tops() -> Array:
	var img: Image = _host.texture.get_image()
	if img == null:
		return [Vector2(-18, -60), Vector2(-9, -70), Vector2(0, -80), Vector2(9, -70), Vector2(18, -60)]
	if img.is_compressed():
		img.decompress()
	var fw := img.get_width() / maxi(1, _host.hframes)
	var fh := img.get_height() / maxi(1, _host.vframes)
	var fx := (_host.frame % maxi(1, _host.hframes)) * fw
	var fy := (_host.frame / maxi(1, _host.hframes)) * fh
	var used := img.get_region(Rect2i(fx, fy, fw, fh)).get_used_rect()
	if used.size.x <= 0:
		return [Vector2(-18, -60), Vector2(-9, -70), Vector2(0, -80), Vector2(9, -70), Vector2(18, -60)]
	var origin := Vector2(fw * 0.5, fh * 0.5) - _host.offset if _host.centered else -_host.offset
	var out: Array = []
	for frac in FRACS:
		var col := used.position.x + int(used.size.x * frac)
		var top := used.position.y
		for y in range(used.position.y, used.position.y + used.size.y):
			if img.get_pixel(fx + col, fy + y).a > 0.5:
				top = y
				break
		out.append(Vector2(col, top + 2) - origin)
	# Keep flames on the upper body: a column whose top is low (a leg in a
	# wide stride, an arm hanging down) borrows the nearest higher spot.
	var head_y: float = out[2].y
	var limit: float = head_y + used.size.y * 0.32
	for i in out.size():
		if out[i].y > limit:
			var j: int = i + 1 if i < 2 else i - 1
			out[i] = Vector2(lerpf(out[i].x, out[2].x, 0.5), out[j].y)
	return out


# One small pixel flame: a tapering tongue in 4 colour bands, flickering.
func _flame(at: Vector2, h: float, w: float, phase: float, s: float) -> void:
	var pal: Array = PALETTES[green]
	var hh := int(roundf(h * (0.75 + 0.25 * sin(age * 17.0 + phase)) * (0.45 + 0.55 * s)))
	if hh < 2:
		return
	var sway := sin(age * 9.0 + phase) * 1.5
	for row in hh:
		var u := float(row) / float(hh)               # 0 at the base, 1 at the tip
		# Tongue shape: full width at the base, tapering to a sharp tip, with a
		# little lick to one side near the top.
		var half := maxf(0.5, w * 0.5 * pow(1.0 - u, 0.9))
		var lick := sway * u * u * 2.0
		var x0 := roundf(at.x + lick - half)
		var x1 := roundf(at.x + lick + half)
		var y := roundf(at.y - row)
		draw_rect(Rect2(x0 - 1, y, x1 - x0 + 2, 1), Color(pal[0], 0.9 * s))
		draw_rect(Rect2(x0, y, x1 - x0, 1), Color(pal[1], s))
		if u < 0.75 and x1 - x0 >= 3:
			draw_rect(Rect2(x0 + 1, y, x1 - x0 - 2, 1), Color(pal[2], s))
		if u < 0.4 and x1 - x0 >= 5:
			draw_rect(Rect2(x0 + 2, y, x1 - x0 - 4, 1), Color(pal[3], s))


func _draw() -> void:
	var s := strength_now()
	if s <= 0.0 or _spots.size() < 5:
		return
	for sm in _smoke:
		var a := (1.0 - float(sm[1]) / float(sm[2])) * 0.35 * s
		var r := 3.0 + 5.0 * float(sm[1]) / float(sm[2])
		draw_rect(Rect2((sm[0] - Vector2(r, r)).round(), Vector2(r, r) * 2.0), Color(0.12, 0.1, 0.14, a))
	for i in mini(_spots.size(), SIZES.size()):
		_flame(_spots[i], SIZES[i][0], SIZES[i][1], _seed[i], s)
	var ember: Color = PALETTES[green][3]
	for em in _embers:
		var a := (1.0 - float(em[2]) / float(em[3])) * s
		draw_rect(Rect2(em[0].round(), Vector2(2, 2)), Color(ember, a))
