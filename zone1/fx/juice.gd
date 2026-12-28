extends Node2D
# Game feel ("juice"): hit-stop, particle bursts, afterimages and glow, shared
# by every level. The game (demo.gd) owns one of these and calls it; each
# effect has an on/off switch below so the old feel is one change away (see
# BALANCE_NOTES.md).
#
#   hit_stop(seconds)     freeze the action for a few frames on a solid hit
#   sparks(pos, color)    a burst of bright pixels where a hit lands
#   dust(pos)             puffs where someone lands or is knocked down
#   droplets(pos, color)  a splash of liquid (juice, acid, sea water)
#   embers(pos)           rising sparks from fire
#   afterimage(sprite)    a fading copy left behind by fast movers
#
# Particles are CPUParticles2D (they run on the phone renderer too); pixels are
# drawn as small squares to match the art.

# On/off switches (static so a test or the F2 panel can flip them live).
static var hit_stop_on := true
static var particles_on := true
static var afterimages_on := true
static var glow := true          # additive glow layer on fire (burn/burn.gd)
static var defeat_blink_on := true
static var drawn_hits_on := true     # Kane's drawn hit flashes (fx/hits/) when present   # defeated enemies blink out instead of fading

# Hit-stop: the engine clock runs at STOP_SCALE for the stop, measured in real
# time; never twice within STOP_GAP of real time, so multi-hit specials don't
# stutter.
const STOP_SCALE := 0.05
const STOP_GAP := 0.10
const STOP_MAX := 0.12
var _stop_left := 0.0
var _since_stop := 99.0
var stops_started := 0           # for tests

const SPARK := Color("fff1c2")
const DUST := Color("cbb39a")
const FIRE := Color("ff9a2e")

var _spawned: Array = []         # [node, real seconds left]


func _exit_tree() -> void:
	Engine.time_scale = 1.0


# Call once per frame from the game with the frame's delta (scaled by the
# engine clock); counts the stop down in real time.
func step(delta: float) -> void:
	var real_dt := delta / maxf(Engine.time_scale, 0.001)
	_since_stop += real_dt
	if _stop_left > 0.0:
		_stop_left -= real_dt
		if _stop_left <= 0.0:
			_stop_left = 0.0
			Engine.time_scale = 1.0
	for entry in _spawned.duplicate():
		entry[1] = float(entry[1]) - real_dt
		if float(entry[1]) <= 0.0:
			_spawned.erase(entry)
			if is_instance_valid(entry[0]):
				entry[0].queue_free()


func stopping() -> bool:
	return _stop_left > 0.0


func hit_stop(seconds: float) -> void:
	if not hit_stop_on or seconds <= 0.0:
		return
	if _stop_left > 0.0:
		_stop_left = maxf(_stop_left, minf(seconds, STOP_MAX))
		return
	if _since_stop < STOP_GAP:
		return
	_stop_left = minf(seconds, STOP_MAX)
	_since_stop = 0.0
	stops_started += 1
	Engine.time_scale = STOP_SCALE


func cancel_stop() -> void:
	_stop_left = 0.0
	Engine.time_scale = 1.0


# ----------------------------------------------------------------- particles

func _burst(pos: Vector2, amount: int, life: float, dir: Vector2, spread: float,
		speed: Vector2, gravity: Vector2, size: Vector2, from: Color, to: Color) -> CPUParticles2D:
	if not particles_on:
		return null
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.95
	p.local_coords = false
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = speed.x
	p.initial_velocity_max = speed.y
	p.gravity = gravity
	p.damping_min = 20.0
	p.damping_max = 60.0
	p.scale_amount_min = size.x
	p.scale_amount_max = size.y
	var ramp := Gradient.new()
	ramp.set_color(0, from)
	ramp.set_color(1, Color(to, 0.0))
	p.color_ramp = ramp
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(p)
	p.emitting = true
	_spawned.append([p, life + 0.2])
	return p


func sparks(pos: Vector2, color: Color = SPARK, big: bool = false) -> void:
	_burst(pos, 14 if big else 8, 0.22, Vector2(0, -1), 180.0, Vector2(140, 300 if big else 230),
		Vector2(0, 520), Vector2(2.0, 3.0), Color.WHITE, color)


func dust(pos: Vector2, big: bool = false) -> void:
	_burst(pos + Vector2(0, -4), 14 if big else 9, 0.45, Vector2(0, -1), 75.0, Vector2(35, 95),
		Vector2(0, 30), Vector2(3.0, 5.0), Color(DUST, 0.85), DUST)


func droplets(pos: Vector2, color: Color) -> void:
	_burst(pos + Vector2(0, -10), 14, 0.5, Vector2(0, -1), 55.0, Vector2(120, 260),
		Vector2(0, 760), Vector2(2.0, 3.0), color.lightened(0.3), color)


func embers(pos: Vector2) -> void:
	_burst(pos + Vector2(0, -30), 10, 0.7, Vector2(0, -1), 40.0, Vector2(40, 110),
		Vector2(0, -60), Vector2(2.0, 3.0), Color("ffe08a"), FIRE)


# --------------------------------------------------------------- afterimages

# A tinted copy of the sprite's current frame that fades out where it stood.
func afterimage(src: Sprite2D, tint: Color = Color(1.0, 0.85, 0.6, 0.55), life: float = 0.18) -> void:
	if not afterimages_on or not is_instance_valid(src) or src.texture == null:
		return
	var a := Sprite2D.new()
	a.texture = src.texture
	a.hframes = src.hframes
	a.vframes = src.vframes
	a.frame = src.frame
	a.flip_h = src.flip_h
	a.offset = src.offset
	a.centered = src.centered
	a.region_enabled = src.region_enabled
	a.region_rect = src.region_rect
	a.global_position = src.global_position
	a.scale = src.global_scale
	a.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	a.modulate = tint
	a.z_index = -1
	a.material = null
	add_child(a)
	a.global_position = src.global_position
	var tw := a.create_tween()
	tw.tween_property(a, "modulate:a", 0.0, life).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_spawned.append([a, life + 0.1])


# An expanding gold ring on the floor (the continue burst).
func shockwave(pos: Vector2, radius: float = 300.0, life: float = 0.45) -> void:
	var ring := Node2D.new()
	ring.position = pos
	ring.set_meta("r", 10.0)
	ring.set_meta("a", 1.0)
	ring.draw.connect(func():
		var r: float = ring.get_meta("r")
		var a: float = ring.get_meta("a")
		ring.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.32))
		ring.draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(1.0, 0.8, 0.45, a), 6.0)
		ring.draw_arc(Vector2.ZERO, r * 0.82, 0.0, TAU, 48, Color(1.0, 1.0, 0.85, a * 0.6), 2.0)
		ring.draw_set_transform(Vector2.ZERO))
	add_child(ring)
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_method(func(v: float):
		ring.set_meta("r", v)
		ring.queue_redraw(), 10.0, radius, life).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float): ring.set_meta("a", v), 1.0, 0.0, life).set_ease(Tween.EASE_IN)
	_spawned.append([ring, life + 0.1])


func live_count() -> int:
	return _spawned.size()


# Drawn hit flashes (arcade polish #2): res://fx/hits/<kind>.png, one strip of
# square cells, played once at 30 fps, centred on the hit. Missing file =
# nothing drawn (the pixel sparks still show). kinds: hit_light, hit_heavy,
# hit_finisher, hit_block, hit_fire, hit_ice, hit_shock.
const HIT_FPS := 30.0
var _hit_sheets := {}
var drawn_hits := 0               # for tests
var _hits_layer: Node2D = null


func _hit_sheet(kind: String) -> Texture2D:
	if not _hit_sheets.has(kind):
		var path := "res://fx/hits/%s.png" % kind
		_hit_sheets[kind] = load(path) if ResourceLoader.exists(path) else null
	return _hit_sheets[kind]


func hit_flash(pos: Vector2, kind: String, flip: bool = false) -> bool:
	if not drawn_hits_on:
		return false
	var tex := _hit_sheet(kind)
	if tex == null:
		return false
	var s := Sprite2D.new()
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var cell := tex.get_height()
	var count := maxi(1, int(tex.get_width() / maxi(1, cell)))
	s.hframes = count
	s.position = pos
	s.flip_h = flip
	s.z_index = 5
	if _hits_layer == null:
		_hits_layer = Node2D.new()
		_hits_layer.name = "DrawnHits"
		add_child(_hits_layer)
	_hits_layer.add_child(s)
	drawn_hits += 1
	var tw := s.create_tween()
	for i in count:
		tw.tween_callback(func(): s.frame = i)
		tw.tween_interval(1.0 / HIT_FPS)
	tw.tween_callback(s.queue_free)
	return true


# Play a strip of equal square-ish cells once at pos (Kane's effect art).
# parent = null puts it in the drawn-hits layer; a node makes it follow that
# node (e.g. an enemy's head). Returns false if the art isn't there.
func play_once(path: String, pos: Vector2, frames: int, fps: float, parent: Node2D = null) -> bool:
	if not ResourceLoader.exists(path):
		return false
	var tex: Texture2D = load(path)
	var s := Sprite2D.new()
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.hframes = maxi(1, frames)
	s.position = pos
	s.z_index = 5
	if parent != null:
		parent.add_child(s)
	else:
		if _hits_layer == null:
			_hits_layer = Node2D.new()
			_hits_layer.name = "DrawnHits"
			add_child(_hits_layer)
		_hits_layer.add_child(s)
	var tw := s.create_tween()
	for i in s.hframes:
		tw.tween_callback(func(): s.frame = i)
		tw.tween_interval(1.0 / fps)
	tw.tween_callback(s.queue_free)
	return true
