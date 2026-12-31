extends Node2D
# Living backgrounds (Game Builder's L1Z1 spec, Mark approved Dec 30): small,
# reusable, phone-friendly motion for any zone backdrop. No WorldEnvironment
# glow, PointLight2D, GPUParticles2D or global CanvasModulate; nearest filtering.
#
# Built from a zone json "living" entry, all parts optional:
#   "layers":    [{"file", "x", "y", "scroll", "drift", "wrap", "z", "alpha", "blend"}]
#                alpha: node opacity (default 1); blend "add" for pure light.
#                "frames"/"fps": an animated strip that moves with this layer's
#                scroll (e.g. furnace flicker on the skyline); "pulse": amount
#                gives it the additive light pulse at that scroll.
#   "events":    [{"file", "x", "y", "scroll", "every": [min, max], "time",
#                "frames", "blend", "alpha"}]  rare one-shot (lightning, flash):
#                hidden, then plays once (fade in/out) at a random interval.
#                scroll < 1 trails the camera (far sky); drift px/s; wrap = width
#                to loop over (0 = no wrap). Only for Kane's painted-complete
#                layers, never a cut-out of a flat backdrop.
#   "ripple":    [{"file", "x", "y", "strength", "speed"}]  water / wet street, 1 px
#   "sway":      [{"file", "x", "y", "amp", "speed"}]        whole-pixel sway (sign)
#   "pulse":     [{"file", "x", "y", "amount", "speed"}]     additive light pulse
#   "spotlight": {"file", "y", "from", "to", "time", "every": [min, max], "alpha"}
# Coordinates are backdrop-local (top-left); TOP is the backdrop's world y.
# Everything here is cosmetic: it never touches gameplay, collision or timing.

const TOP := 44.0

const RIPPLE_CODE := """
shader_type canvas_item;
uniform float strength = 1.0;
uniform float speed = 2.0;
void fragment() {
	vec2 px = 1.0 / TEXTURE_PIXEL_SIZE;
	float wave = sin(UV.y * px.y * 0.33 + TIME * speed);
	float dx = floor(wave * strength + 0.5);
	COLOR = texture(TEXTURE, UV + vec2(dx * TEXTURE_PIXEL_SIZE.x, 0.0));
}
"""

const PULSE_CODE := """
shader_type canvas_item;
render_mode blend_add;
uniform float amount = 0.18;
uniform float speed = 1.6;
void fragment() {
	float p = 0.5 + 0.5 * sin(TIME * speed);
	float flick = 0.85 + 0.15 * sin(TIME * 7.3);
	vec4 t = texture(TEXTURE, UV);
	COLOR = vec4(t.rgb * amount * p * flick, t.a);
}
"""

const LEVEL_DIRS := {1: "res://stage/level1", 2: "res://stage/level2", 3: "res://stage/level3", 4: "res://stage/level4",
	5: "res://stage/level5", 6: "res://stage/level6", 7: "res://stage/level7", 8: "res://stage/level8"}

static var _ripple_shader: Shader
static var _pulse_shader: Shader

var layers: Array = []     # [{sprite, x, scroll, drift, wrap, off, fps, t}]
var events: Array = []     # [{sprite, cfg, wait, t}] rare one-shots (also in layers for placement)
var sways: Array = []      # [{sprite, base, amp, speed}]
var spot: Sprite2D = null
var spot_cfg := {}
var spot_t := -1.0         # >= 0 while sweeping
var spot_wait := 0.0
var _view_left := 0.0
var _clock := 0.0


static func ripple_material(strength := 1.0, speed := 2.0) -> ShaderMaterial:
	if _ripple_shader == null:
		_ripple_shader = Shader.new()
		_ripple_shader.code = RIPPLE_CODE
	var m := ShaderMaterial.new()
	m.shader = _ripple_shader
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("speed", speed)
	return m


static func pulse_material(amount := 0.18, speed := 1.6) -> ShaderMaterial:
	if _pulse_shader == null:
		_pulse_shader = Shader.new()
		_pulse_shader.code = PULSE_CODE
	var m := ShaderMaterial.new()
	m.shader = _pulse_shader
	m.set_shader_parameter("amount", amount)
	m.set_shader_parameter("speed", speed)
	return m


# The zone's "living" config and art folder, or {} when it has none, the
# switch is off, or any layer's art is missing (then the flat backdrop stays).
static func zone_config(level: int, zone: int) -> Dictionary:
	if not preload("res://fx/stage_dressing.gd").living_on or not LEVEL_DIRS.has(level):
		return {}
	var path: String = LEVEL_DIRS[level].path_join("zone%d.json" % zone)
	if not FileAccess.file_exists(path):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY or not data.has("living"):
		return {}
	var cfg: Dictionary = data["living"]
	var dir: String = LEVEL_DIRS[level].path_join(str(cfg.get("dir", "living")))
	for l in cfg.get("layers", []):
		if not _has_art(dir.path_join(str(l.get("file", "")))):
			push_warning("living background L%dZ%d: missing layer %s; keeping the flat backdrop" % [level, zone, str(l.get("file", ""))])
			return {}
	if cfg.get("layers", []).is_empty():
		return {}
	return {"cfg": cfg, "dir": dir}


# Swap a zone's flat backdrop for its living layers (or back). Returns the
# living node, or null when the zone has none. Pass the old node to replace it.
static func attach(host: Node2D, backdrop: Sprite2D, level: int, zone: int, old: Node2D) -> Node2D:
	if old != null and is_instance_valid(old):
		old.queue_free()
	var zc := zone_config(level, zone)
	backdrop.visible = zc.is_empty()
	if zc.is_empty():
		return null
	var n: Node2D = load("res://fx/living_bg.gd").new()
	host.add_child(n)
	host.move_child(n, backdrop.get_index() + 1)
	n.build(zc["cfg"], zc["dir"])
	return n


func clear() -> void:
	for c in get_children():
		c.queue_free()
	layers.clear()
	events.clear()
	sways.clear()
	spot = null
	spot_cfg = {}
	spot_t = -1.0


# cfg: the zone json's "living" dictionary; dir: folder its files live in.
func build(cfg: Dictionary, dir: String) -> void:
	clear()
	for l in cfg.get("layers", []):
		var s := _sprite(dir, l)
		if s == null:
			continue
		_layer_look(s, l)
		layers.append({"sprite": s, "x": float(l.get("x", 0)), "scroll": float(l.get("scroll", 1.0)),
			"drift": float(l.get("drift", 0.0)), "wrap": float(l.get("wrap", 0.0)), "off": 0.0,
			"fps": float(l.get("fps", 0.0)), "t": 0.0})
	for e in cfg.get("events", []):
		var s := _sprite(dir, e)
		if s == null:
			continue
		_layer_look(s, e)
		s.visible = false
		var entry := {"sprite": s, "x": float(e.get("x", 0)), "scroll": float(e.get("scroll", 1.0)),
			"drift": 0.0, "wrap": 0.0, "off": 0.0, "fps": float(e.get("fps", 0.0)), "t": 0.0}
		layers.append(entry)
		events.append({"sprite": s, "cfg": e, "wait": _rand_every(e), "t": -1.0, "alpha": s.modulate.a})
	for r in cfg.get("ripple", []):
		var s := _sprite(dir, r)
		if s != null:
			s.material = ripple_material(float(r.get("strength", 1.0)), float(r.get("speed", 2.0)))
	for w in cfg.get("sway", []):
		var s := _sprite(dir, w)
		if s != null:
			sways.append({"sprite": s, "base": s.position, "amp": float(w.get("amp", 1.0)), "speed": float(w.get("speed", 1.3))})
	for p in cfg.get("pulse", []):
		var s := _sprite(dir, p)
		if s != null:
			s.material = pulse_material(float(p.get("amount", 0.18)), float(p.get("speed", 1.6)))
			s.z_index = int(p.get("z", 0))
	var sp: Dictionary = cfg.get("spotlight", {})
	if not sp.is_empty():
		spot = _sprite(dir, {"file": sp.get("file", ""), "x": sp.get("from", 0), "y": sp.get("y", 0)})
		if spot != null:
			spot.material = CanvasItemMaterial.new()
			(spot.material as CanvasItemMaterial).blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			spot.visible = false
			spot.z_index = int(sp.get("z", 0))
			spot_cfg = sp
			_next_spot_wait()
	_place()


# Opacity, additive blend, animation frames or light pulse for a layer.
func _layer_look(s: Sprite2D, l: Dictionary) -> void:
	s.z_index = int(l.get("z", 0))
	s.hframes = maxi(1, int(l.get("frames", 1)))
	if s.has_meta("grid"):
		var g: Vector2i = s.get_meta("grid")
		s.hframes = g.x
		s.vframes = g.y
	s.set_meta("count", maxi(1, int(l.get("frames", 1))))
	s.modulate.a = float(l.get("alpha", 1.0))
	if l.has("pulse"):
		s.material = pulse_material(float(l.get("pulse", 0.18)), float(l.get("pulse_speed", 1.6)))
	elif str(l.get("blend", "")) == "add":
		var cm := CanvasItemMaterial.new()
		cm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		s.material = cm


static func _rand_every(e: Dictionary) -> float:
	var ev: Array = e.get("every", [40.0, 70.0])
	return randf_range(float(ev[0]), float(ev[1]))


static func _has_art(path: String) -> bool:
	return ResourceLoader.exists(path) or FileAccess.file_exists(path)


# Widest texture every phone GPU loads. Kane's animated strips wider than this
# (L5Z2 churns, L7Z1 cable packets: 9192-9600 px) are imported as Image
# resources (not textures) and their frames re-stacked into rows here on load. Same
# pixels, same frame order; only how the cells sit in GPU memory changes.
const MAX_TEX := 8192


# Texture for a layer, plus how its frames are laid out: [texture, cols, rows].
static func strip_texture(path: String, frames: int) -> Array:
	var tex: Texture2D = null
	var img: Image = null
	if ResourceLoader.exists(path):
		var r = load(path)
		if r is Image:                    # imported as "Image" (the wide strips)
			img = r
		elif r is Texture2D:
			tex = r
			if tex.get_width() <= MAX_TEX:
				return [tex, frames, 1]
			img = tex.get_image()
	if img == null and FileAccess.file_exists(path):
		img = Image.load_from_file(path)  # not imported (tests, user://)
	if img == null:
		return [tex, frames, 1]
	if img.get_width() <= MAX_TEX or frames <= 1:
		return [ImageTexture.create_from_image(img), frames, 1]
	var cw := img.get_width() / frames
	var cols := maxi(1, MAX_TEX / cw)
	var rows := ceili(float(frames) / float(cols))
	cols = ceili(float(frames) / float(rows))     # balance the rows
	var grid := Image.create_empty(cols * cw, rows * img.get_height(), false, img.get_format())
	for i in frames:
		grid.blit_rect(img, Rect2i(i * cw, 0, cw, img.get_height()),
			Vector2i((i % cols) * cw, (i / cols) * img.get_height()))
	return [ImageTexture.create_from_image(grid), cols, rows]


func _sprite(dir: String, d: Dictionary) -> Sprite2D:
	var path := dir.path_join(str(d.get("file", "")))
	if str(d.get("file", "")).is_empty() or not _has_art(path):
		if not str(d.get("file", "")).is_empty():
			push_warning("living background: missing %s; skipped" % path)
		return null
	var s := Sprite2D.new()
	var st := strip_texture(path, maxi(1, int(d.get("frames", 1))))
	s.texture = st[0]
	if int(st[2]) > 1:
		s.set_meta("grid", Vector2i(int(st[1]), int(st[2])))
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.position = Vector2(float(d.get("x", 0)), float(d.get("y", 0)) + TOP)
	add_child(s)
	return s


func _next_spot_wait() -> void:
	var ev: Array = spot_cfg.get("every", [40.0, 70.0])
	spot_wait = randf_range(float(ev[0]), float(ev[1]))


func set_view(left: float) -> void:
	_view_left = left
	_place()


# Whole-pixel placement so nothing shimmers.
func _place() -> void:
	for l in layers:
		var x: float = l["x"] + _view_left * (1.0 - l["scroll"]) + l["off"]
		if l["wrap"] > 0.0:
			# Wrap around the view (Game Builder fix): starts at its json x at
			# camera 0 and keeps crossing the visible 960 px at every camera.
			var w: float = float(l["sprite"].texture.get_width()) / float(l["sprite"].hframes)
			var span: float = maxf(l["wrap"], 960.0 + w)
			x = _view_left - w + fposmod(x - _view_left + w, span)
		l["sprite"].position.x = roundf(x)


func step(dt: float) -> void:
	_clock += dt
	for l in layers:
		if l["drift"] != 0.0:
			l["off"] += l["drift"] * dt
		var n: int = l["sprite"].get_meta("count", l["sprite"].hframes)
		if l["fps"] > 0.0 and n > 1:
			l["t"] += dt
			l["sprite"].frame = int(l["t"] * l["fps"]) % n
	for e in events:
		var sp: Sprite2D = e["sprite"]
		if e["t"] < 0.0:
			e["wait"] -= dt
			if e["wait"] <= 0.0:
				e["t"] = 0.0
				sp.visible = true
		else:
			e["t"] += dt
			var dur := maxf(0.01, float(e["cfg"].get("time", 0.4)))
			var a := clampf(e["t"] / dur, 0.0, 1.0)
			sp.modulate.a = e["alpha"] * minf(1.0, minf(a, 1.0 - a) * 5.0)
			var n: int = sp.get_meta("count", sp.hframes)
			if n > 1:
				sp.frame = mini(n - 1, int(a * n))
			if e["t"] >= dur:
				e["t"] = -1.0
				sp.visible = false
				e["wait"] = _rand_every(e["cfg"])
	for w in sways:
		w["sprite"].position = w["base"] + Vector2(roundf(sin(_clock * w["speed"]) * w["amp"]), 0)
	if spot != null:
		if spot_t < 0.0:
			spot_wait -= dt
			if spot_wait <= 0.0:
				spot_t = 0.0
				spot.visible = true
		else:
			spot_t += dt
			var dur := maxf(0.01, float(spot_cfg.get("time", 6.0)))
			var a := clampf(spot_t / dur, 0.0, 1.0)
			spot.position.x = roundf(lerpf(float(spot_cfg.get("from", 200)), float(spot_cfg.get("to", 2000)), a))
			# Fade in and out over the first and last fifth; subtle overall.
			var fade := minf(1.0, minf(a, 1.0 - a) * 5.0)
			spot.modulate.a = fade * float(spot_cfg.get("alpha", 0.6))
			if spot_t >= dur:
				spot_t = -1.0
				spot.visible = false
				_next_spot_wait()
	_place()
