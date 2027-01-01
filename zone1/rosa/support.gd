extends Node2D
const CAST_FPS = 8.0
const IGNITION = 15.0 / CAST_FPS
const DURATION = 24.0 / CAST_FPS
const SYMBOL = preload("Rosa-Sigil.png")
const CAPS = {"miniboss": 0.15, "boss": 0.05}
const INTERVAL = 0.75
# Hellfire Rose upgrade (Kane, Mark's visual YES Dec 31). Art used unchanged.
const TALL = preload("tall_fire.png")          # 3x2 cells 240x512, pivot 120,508
const TALL_PIVOT = Vector2(120, 508)
const TALL_PEAK_H = 496.0                      # tallest frame: pivot y 508 - top 12
const TALL_HALF_W = 113.0                      # widest frame half width about the pivot
const TALL_TOP_Y = 52.0                        # keep the flame tips below the HUD
const TALL_OPEN = [0.25, 8.0]                  # start, fps (F1-6)
const TALL_EXIT = [2.5, 12.0]
const FLOWER = preload("hellfire_rose.png")    # 4x2 cells 224x224, pivot 112,112
const FLOWER_START = 1.675                     # F5 lands on ignition 1.875 at 20 fps
const FLOWER_FPS = 20.0
const FLOWER_SCALE = 0.83
const SPIRAL_BACK = preload("spiral_back.png") # 8 cells 112x144, pivot 56,140
const SPIRAL_FRONT = preload("spiral_front.png")
const BURST_REAR = preload("burst_rear.png")   # 6 cells 160x192, pivot 80,188
const BURST_FRONT = preload("burst_front.png")
const BURST_SCALE = 0.74
var tall := Sprite2D.new()
var flower := Sprite2D.new()
var bursts: Array = []   # [{"rear", "front", "t", "fps", "frames"}]
var host
var pickup := Sprite2D.new()
var portrait := Sprite2D.new()
var portrait_texture: Texture2D = preload("icon32.png")
var hint := Button.new()
var requested := false
var rose := Sprite2D.new()
var seal := Sprite2D.new()
var clock := 0.0
var cast := -1.0
var stored := false
# Each collected support pickup adds one charge. stored stays true while charges remain.
var charges := 0
var previous := false
var drop := Vector2(268, 396)

func _ready():
	host = get_parent()
	pickup.texture = preload("pickup.png")
	pickup.hframes = 8
	pickup.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(pickup)
	portrait.texture = preload("icon32.png")
	portrait.position = Vector2(26, 66)
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.get_node("HUD").add_child(portrait)
	hint.position = Vector2(48, 48)
	hint.custom_minimum_size = Vector2(211, 36)
	hint.focus_mode = Control.FOCUS_NONE
	hint.pressed.connect(func():
		if is_equipped():
			requested = true
		elif host.equipped_support != null and host.equipped_support.has_method("request_activation"):
			host.equipped_support.request_activation()
		elif host.has_method("activate_support"):
			host.activate_support()
	)
	hint.modulate = Color("acff68")
	host.get_node("HUD").add_child(hint)
	rose.texture = preload("summon.png")
	rose.hframes = 6
	rose.vframes = 4
	rose.offset = Vector2(32, -57)
	rose.z_index = 3
	rose.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(rose)
	seal.texture = SYMBOL
	seal.hframes = 16
	seal.flip_h = false
	seal.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rose.add_child(seal)
	# Tall summoning fire: rear layer behind Rosa and her circle, pivot on her foot.
	tall.texture = TALL
	tall.hframes = 3
	tall.vframes = 2
	tall.centered = false
	tall.offset = -TALL_PIVOT
	tall.position = Vector2(0, 0)   # summon origin is Rosa's foot - 1, so this is foot + 1
	tall.show_behind_parent = true
	tall.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rose.add_child(tall)
	# Hellfire rose: behind the hand circle and Rosa, centered on the circle.
	flower.texture = FLOWER
	flower.hframes = 4
	flower.vframes = 2
	flower.position = Vector2(80, -82)
	flower.scale = Vector2.ONE * FLOWER_SCALE
	flower.show_behind_parent = true
	flower.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rose.add_child(flower)
	rose.move_child(flower, 0)
	rose.move_child(tall, 0)
	reset()

func can_activate() -> bool:
	return stored   # usable with no enemies on screen

func consume_charge() -> void:
	charges = maxi(0, charges - 1)
	stored = charges > 0
	if stored:
		hint.text = ("SUPPORT   •   " + load("res://controls.gd").hint("support", true) + "")
		return
	portrait.hide()
	hint.text = "ROSA   •   TOSS"

# Called by the zone when the player collects a dropped support pickup.
func grant_charge() -> void:
	charges += 1
	stored = true
	portrait.show()
	hint.text = ("SUPPORT   •   " + load("res://controls.gd").hint("support", true) + "")

# Replaced by a different support: drop unused charges and HUD, but let an
# active summon and its flames finish (see advance_background).
func clear_charges() -> void:
	charges = 0
	stored = false
	portrait.hide()
	if cast < 0:
		hint.text = "SUPPORT   •   EMPTY"

func set_charges(count: int) -> void:
	charges = maxi(0, count)
	stored = charges > 0
	portrait.visible = stored
	hint.text = ("SUPPORT   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY"

func is_equipped() -> bool:
	return host == null or not ("equipped_support" in host) or host.equipped_support == self

# Keep a replaced Rosa's summon, seal and burns running without touching input,
# the coin toss or the shared Support HUD.
func advance_background(dt: float) -> void:
	if cast >= 0:
		var old := cast
		cast += dt
		rose.frame = mini(23, int(cast * CAST_FPS))
		_step_layers()
		seal.visible = rose.frame >= 12 and rose.frame <= 19
		seal.frame = floori((cast - 1.5) * 18) % 16 if seal.visible else 0
		var growth: float = smoothstep(1.5, 1.75, cast) * (1.0 - smoothstep(2.3, 2.5, cast))
		seal.scale = Vector2(0.72, 1.0) * growth
		seal.position = Vector2(80, -82)
		if old < IGNITION and cast >= IGNITION:
			for enemy in host.enemies:
				ignite(enemy)
		if cast >= DURATION:
			rose.hide()
			seal.hide()
			tall.hide()
			flower.hide()
			cast = -1
	for e in host.enemies.duplicate():
		if is_instance_valid(e):
			tick(e, dt if cast < 0 else minf(dt, maxf(0, cast - IGNITION)))
	_step_bursts(dt)

func begin_cast():
	hint.text = "ROSA   •   CASTING"
	cast = 0
	var cam_x: float = host.get_node("Camera").position.x
	rose.position = Vector2(clampf(host.feet.x - 175, cam_x - 400, cam_x + 270), clampf(host.feet.y - 12, 374, 504))
	if host.has_method("apply_depth_scale"):
		host.apply_depth_scale(rose, rose.position.y)
	rose.frame = 0
	seal.hide()
	tall.hide()
	flower.hide()
	rose.show()
	_fit_tall()

# Stop the summon animation (and its summon protection) without touching charges
# or burns already lit. Called on hero switch, respawn and scene exit, like the other kits.
func cancel():
	cast = -1
	tall.hide()
	flower.hide()
	rose.hide()
	seal.hide()

func reset():
	if host != null and host.has_method("cancel_support_toss"):
		host.cancel_support_toss()
	elif host != null and host.get("toss") != null:
		host.toss.cancel()
	hint.disabled = true
	requested = false
	previous = false
	clock = 0
	cast = -1
	stored = false
	charges = 0
	clear_bursts()
	rose.hide()
	seal.hide()
	portrait.hide()
	hint.text = "SUPPORT   •   PICK UP DROPS"
	# Support pickups now drop from defeated enemies; nothing is pre-placed.
	pickup.hide()
	pickup.position = drop - Vector2(0, 160)

func advance(dt: float, pressed: bool):
	clock += dt
	pickup.frame = int(clock * 10) % 8
	pickup.position = drop - Vector2(0, 24 + round(136 * pow(maxf(0, 1 - clock / 0.65), 2)))
	if pickup.visible and clock >= 0.65 and absf(host.feet.x - drop.x) < 36 and absf(host.feet.y - drop.y) < 34:
		pickup.hide()
		grant_charge()
	if (requested or (pressed and not previous)) and can_activate():
		host.activate_support()
	previous = pressed
	requested = false
	var tossing: bool = host.is_support_tossing() if host.has_method("is_support_tossing") else host.toss.elapsed >= 0
	if is_equipped():
		hint.disabled = not can_activate() or tossing
	else:
		var other = host.equipped_support
		var other_ready: bool = other != null and is_instance_valid(other) and other.has_method("can_activate") and other.can_activate()
		hint.disabled = not other_ready or tossing
	var pending := cast < 0
	if host.has_method("step_support_toss"):
		host.step_support_toss(dt)
	else:
		host.toss.step(dt)
	if pending and cast == 0:
		dt = 0
	if cast >= 0:
		var old := cast
		cast += dt
		rose.frame = mini(23, int(cast * CAST_FPS))
		_step_layers()
		seal.visible = rose.frame >= 12 and rose.frame <= 19
		seal.frame = floori((cast - 1.5) * 18) % 16 if seal.visible else 0
		var growth: float = smoothstep(1.5, 1.75, cast) * (1.0 - smoothstep(2.3, 2.5, cast))
		seal.scale = Vector2(0.72, 1.0) * growth
		seal.position = Vector2(80, -82)
		if old < IGNITION and cast >= IGNITION:
			for enemy in host.enemies:
				ignite(enemy)
		if cast >= DURATION:
			rose.hide()
			seal.hide()
			tall.hide()
			flower.hide()
			cast = -1
			hint.text = ("SUPPORT   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY"
	for e in host.enemies.duplicate():
		if is_instance_valid(e):
			tick(e, dt if cast < 0 else minf(dt, maxf(0, cast - IGNITION)))
	_step_bursts(dt)

# Tall fire opens with the circle and rises again on exit; the rose blooms into ignition.
func _step_layers() -> void:
	var f := -1
	if cast >= TALL_OPEN[0]:
		f = int((cast - TALL_OPEN[0]) * TALL_OPEN[1])
		if f > 5:
			f = -1
	if cast >= TALL_EXIT[0]:
		f = mini(5, int((cast - TALL_EXIT[0]) * TALL_EXIT[1]))
	tall.visible = f >= 0
	tall.frame = maxi(0, f)
	var g := int((cast - FLOWER_START) * FLOWER_FPS) if cast >= FLOWER_START else -1
	flower.visible = g >= 0 and g <= 7
	flower.frame = clampi(g, 0, 7)

# One stable uniform scale per cast: the tallest frame stays below y 52 and the
# widest frame stays on screen. Never above native size, never stretched.
func _fit_tall() -> void:
	var xf := get_viewport().get_canvas_transform() * rose.get_global_transform()
	var foot := xf * Vector2.ZERO
	var per_unit := xf.get_scale().y   # screen px per local unit of rose
	var room_y := maxf(0.0, foot.y - TALL_TOP_Y) / TALL_PEAK_H
	var view_w := get_viewport().get_visible_rect().size.x
	var room_x := maxf(0.0, minf(foot.x, view_w - foot.x)) / TALL_HALF_W
	var s := minf(1.0, minf(room_y, room_x))
	tall.scale = Vector2.ONE * (s / maxf(0.001, per_unit))

func _add_burst(e, frames: Array, fps: float) -> void:
	var rear := _burst_sprite(BURST_REAR, frames[0])
	rear.show_behind_parent = true
	e.add_child(rear)
	var front := _burst_sprite(BURST_FRONT, frames[0])
	front.z_index = 4   # above the green burn reaction (z 3)
	e.add_child(front)
	bursts.append({"rear": rear, "front": front, "t": 0.0, "fps": fps, "frames": frames})

func _burst_sprite(tex: Texture2D, frame: int) -> Sprite2D:
	var b := Sprite2D.new()
	b.texture = tex
	b.hframes = 6
	b.frame = frame
	b.centered = false
	b.offset = -Vector2(80, 188)
	b.scale = Vector2.ONE * BURST_SCALE
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return b

func _step_bursts(dt: float) -> void:
	for b in bursts.duplicate():
		b["t"] += dt
		var i := int(b["t"] * b["fps"])
		var alive: bool = is_instance_valid(b["rear"]) and is_instance_valid(b["front"])
		if not alive or i >= b["frames"].size():
			for k in ["rear", "front"]:
				if is_instance_valid(b[k]):
					b[k].queue_free()
			bursts.erase(b)
			continue
		b["rear"].frame = b["frames"][i]
		b["front"].frame = b["frames"][i]

func clear_bursts() -> void:
	for b in bursts:
		for k in ["rear", "front"]:
			if is_instance_valid(b[k]):
				b[k].queue_free()
	bursts.clear()

func ignite(e):
	if e.has_meta("burn_time"):
		return
	# Spiral witchfire: the back half draws behind the enemy, the front half (its
	# child, one z higher) in front. The burn reaction hides/shows this node as before.
	var fx := _spiral_sprite(SPIRAL_BACK)
	fx.show_behind_parent = true
	var front := _spiral_sprite(SPIRAL_FRONT)
	front.z_index = 1
	fx.add_child(front)
	fx.set_meta("front", front)
	e.add_child(fx)
	e.set_meta("fire", fx)
	e.set_meta("burn_time", 0.0)
	e.set_meta("ticks", 0)
	var rank = e.get_meta("rank", "normal")
	var limit := 0
	if CAPS.has(rank):
		var max_hp: float = float(e.get_meta("max_hp", e.get_meta("max_life", e.get_meta("life"))))
		limit = floori(max_hp * CAPS[rank])
		if limit == 0:
			extinguish(e)
			return
	e.set_meta("limit", limit)
	_add_burst(e, [0, 1, 2, 3, 4, 5], 18.0)
	# Rosa's fire is green: play the burn reaction in green (no extra damage; the ticks deal it).
	if host != null and host.has_method("fire_strike") and limit == 0 and str(rank) == "normal":
		var dir := 1 if e.global_position.x >= rose.global_position.x else -1
		host.fire_strike(e, 0, dir, true)

func _spiral_sprite(tex: Texture2D) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.hframes = 8
	s.centered = false
	s.offset = -Vector2(56, 140)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return s

func extinguish(e):
	if e.has_meta("fire") and is_instance_valid(e.get_meta("fire")):
		e.get_meta("fire").queue_free()
	for key in ["fire", "ticks", "burn_time", "limit"]:
		if e.has_meta(key):
			e.remove_meta(key)

func tick(e, dt):
	if not e.has_meta("burn_time"):
		return
	var t: float = e.get_meta("burn_time") + dt
	e.set_meta("burn_time", t)
	var fx = e.get_meta("fire")
	fx.frame = int(t * 13) % 8
	fx.get_meta("front").frame = fx.frame
	var count: int = e.get_meta("ticks")
	var limit: int = e.get_meta("limit")
	while t >= (count + 1) * INTERVAL:
		count += 1
		var damage := 1 if limit == 0 else floori(limit * count / 5.0) - floori(limit * (count - 1) / 5.0)
		if damage > 0:
			_add_burst(e, [1, 2, 3, 4], 20.0)   # tick echo, no extra damage
		# any() instead of has(): host.enemies is a typed Array[Thug] and burn targets may be plain sprites.
		if host != null and host.has_method("hit_enemy") and host.enemies.any(func(other): return other == e):
			if host.hit_enemy(e, damage):
				extinguish(e)
				return
		else:
			# A defeated enemy demo.gd is still animating (corpse or rift sink) is not ours to free.
			if host != null and "corpses" in host and host.corpses.any(func(other): return other == e):
				extinguish(e)
				return
			if e.has_meta("rift_consumed"):
				extinguish(e)
				return
			var hp: int = e.get_meta("life") - damage
			e.set_meta("life", hp)
			if hp <= 0:
				if host != null:
					host.enemies.erase(e)
				e.queue_free()
				return
		if limit > 0 and count == 5:
			extinguish(e)
			return
	e.set_meta("ticks", count)
