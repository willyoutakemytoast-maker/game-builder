extends Node2D
# Interactive & destructible pixel-art street props with LIVE animated fire & electric effects
# rendered on a dedicated foreground child overlay (z_index = 2) ABOVE the prop sprite!

signal broken(prop: Node2D, kind: String, world_pos: Vector2)

const CRATE_TEX := preload("res://props/crate.png")
const HYDRANT_TEX := preload("res://props/hydrant.png")
const FUSEBOX_TEX := preload("res://props/fusebox.png")
const BARREL_TEX := preload("res://props/barrel.png")
const GOLD_ARCS_TEX := preload("res://reactions/shock/Gold-Arcs.png")

var kind := "crate"
var hp := 2
var intact := true
var fx_timer := 0.0
var flash_timer := 0.0
var clock := 0.0
var _jet_dir := 1
var sprite: Sprite2D = null
var fx_overlay: Node2D = null
var _embers: Array = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func setup(p_kind: String, pos: Vector2) -> void:
	kind = p_kind
	position = pos
	hp = 2 if (kind == "crate" or kind == "barrel") else 1
	intact = true
	fx_timer = 0.0
	flash_timer = 0.0
	clock = fmod(pos.x * 0.017, 6.28)
	_embers.clear()
	if kind == "barrel":
		for i in 10:
			_embers.append({"phase": float(i) / 10.0, "x": (float(i % 5) - 2.0) * 4.8})
	if sprite == null:
		sprite = Sprite2D.new()
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(sprite)
	if fx_overlay == null:
		fx_overlay = _PropFxOverlay.new()
		fx_overlay.owner_prop = self
		fx_overlay.z_index = 2
		fx_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(fx_overlay)
	var tex: Texture2D = CRATE_TEX
	if kind == "hydrant":
		tex = HYDRANT_TEX
	elif kind == "fusebox":
		tex = FUSEBOX_TEX
	elif kind == "barrel":
		tex = BARREL_TEX
	sprite.texture = tex
	sprite.position = Vector2(0.0, -float(tex.get_height()) * 0.5)
	sprite.visible = true
	sprite.modulate = Color.WHITE
	queue_redraw()
	if is_instance_valid(fx_overlay):
		fx_overlay.queue_redraw()


func take_hit(from_x: float) -> bool:
	if not intact:
		return false
	hp -= 1
	flash_timer = 0.14
	_jet_dir = 1 if position.x >= from_x else -1
	if hp <= 0:
		intact = false
		fx_timer = 1.6 if kind == "hydrant" else (0.75 if kind == "fusebox" else 0.50)
		if is_instance_valid(sprite):
			if kind == "crate" or kind == "barrel":
				sprite.visible = false
			else:
				sprite.modulate = Color(0.62, 0.62, 0.68)
		broken.emit(self, kind, position)
	queue_redraw()
	if is_instance_valid(fx_overlay):
		fx_overlay.queue_redraw()
	return not intact


func step(dt: float) -> void:
	clock += dt
	if flash_timer > 0.0:
		flash_timer = maxf(0.0, flash_timer - dt)
	if fx_timer > 0.0:
		fx_timer = maxf(0.0, fx_timer - dt)
	if is_instance_valid(sprite) and intact:
		sprite.modulate = Color(1.65, 1.55, 1.4) if flash_timer > 0.0 else Color.WHITE
	if is_instance_valid(fx_overlay):
		fx_overlay.queue_redraw()


func _draw() -> void:
	# Ground shadow sits underneath the prop sprite
	if intact or kind == "hydrant" or kind == "fusebox":
		draw_colored_polygon(PackedVector2Array([
			Vector2(-24, 3), Vector2(24, 3), Vector2(18, -3), Vector2(-18, -3)
		]), Color(0.02, 0.02, 0.06, 0.52))


class _PropFxOverlay extends Node2D:
	var owner_prop = null

	func _draw() -> void:
		if owner_prop == null:
			return
		var kind: String = owner_prop.kind
		var intact: bool = owner_prop.intact
		var clock: float = owner_prop.clock
		var fx_timer: float = owner_prop.fx_timer

		# LIVE animated fire rising cleanly OUT OF the open barrel top (drawn IN FRONT of sprite!)
		if kind == "barrel" and intact:
			var rim_y := -52.0
			var flick := 0.88 + 0.12 * sin(clock * 20.0)
			# Soft warm firelight glow
			draw_circle(Vector2(0, rim_y - 10), 26.0 * flick, Color(1.0, 0.44, 0.08, 0.22))
			# Glowing coals inside the open rim
			draw_colored_polygon(PackedVector2Array([
				Vector2(-12, rim_y + 1), Vector2(12, rim_y + 1),
				Vector2(10, rim_y - 4), Vector2(-10, rim_y - 4)
			]), Color(1.0, 0.42, 0.08, 0.92))
			# Layered pixel-stepped tongues of fire rising out of the open rim
			for i in 5:
				var ox := (float(i) - 2.0) * 4.5
				var sway := roundf(sin(clock * 15.0 + float(i) * 1.5) * 2.5)
				var h := roundf((18.0 + 8.0 * sin(clock * 21.0 + float(i) * 2.1)) * (1.0 - absf(float(i) - 2.0) * 0.20))
				draw_colored_polygon(PackedVector2Array([
					Vector2(ox - 4.5, rim_y),
					Vector2(ox + 4.5, rim_y),
					Vector2(ox + sway, rim_y - h)
				]), Color(1.0, 0.34, 0.05, 0.95))
				draw_colored_polygon(PackedVector2Array([
					Vector2(ox - 2.5, rim_y),
					Vector2(ox + 2.5, rim_y),
					Vector2(ox + sway * 0.6, rim_y - h * 0.62)
				]), Color(1.0, 0.86, 0.24, 0.98))
			# Rising sparks/embers
			for emb in owner_prop._embers:
				var u := fposmod(clock * 0.72 + float(emb["phase"]), 1.0)
				var ex := float(emb["x"]) + sin(clock * 5.0 + u * 8.0) * 4.0
				var ey := rim_y - 6.0 - u * 42.0
				draw_rect(Rect2(roundf(ex), roundf(ey), 2, 2), Color(1.0, 0.82, 0.30, (1.0 - u) * 0.92))

		# LIVE animated crackling Gold-Arcs electric sparks IN FRONT of the fuse box
		elif kind == "fusebox":
			var arc_tex: Texture2D = owner_prop.GOLD_ARCS_TEX
			var arc_cell := Vector2(arc_tex.get_width() / 4.0, arc_tex.get_height())
			if intact:
				var cycle := fmod(clock * 1.6, 1.0)
				if cycle < 0.45:
					var f := int(clock * 20.0) % 4
					var src := Rect2(Vector2(f * arc_cell.x, 0.0), arc_cell)
					draw_texture_rect_region(arc_tex, Rect2(-26, -70, 52, 52), src, Color(1.0, 0.96, 0.65, 0.95))
			elif fx_timer > 0.0:
				var alpha := fx_timer / 0.75
				var f := int(clock * 24.0) % 4
				var src := Rect2(Vector2(f * arc_cell.x, 0.0), arc_cell)
				draw_circle(Vector2(0, -42), 115.0 * (1.0 - alpha * 0.35), Color(1.0, 0.90, 0.25, 0.24 * alpha))
				draw_texture_rect_region(arc_tex, Rect2(-64, -106, 128, 128), src, Color(1.0, 0.96, 0.75, alpha))

		# Smashed crate / barrel burst
		elif (kind == "crate" or kind == "barrel") and not intact and fx_timer > 0.0:
			var u := 1.0 - fx_timer / 0.50
			var col := Color(0.55, 0.35, 0.18, 1.0 - u) if kind == "crate" else Color(1.0, 0.48, 0.12, 1.0 - u)
			for i in 5:
				var ang := -0.35 - float(i) * 0.62
				var p := Vector2(cos(ang), sin(ang)) * (42.0 * u) + Vector2(0, -22 + 30 * u * u)
				draw_rect(Rect2(p - Vector2(7, 3), Vector2(14, 6)), col)

		# Smashed hydrant pressurized water jet
		elif kind == "hydrant" and not intact and fx_timer > 0.0:
			var alpha := minf(1.0, fx_timer * 2.0)
			var wave := sin(clock * 32.0) * 6.0
			draw_rect(Rect2(-7, -104 + wave * 0.4, 14, 72), Color(0.56, 0.88, 1.0, 0.88 * alpha))
			draw_circle(Vector2(0, -105 + wave * 0.4), 19.0, Color(0.84, 0.96, 1.0, 0.78 * alpha))
			var jet_w := 170.0 * minf(1.0, (1.6 - fx_timer) * 6.0)
			var sx := 0.0 if int(owner_prop._jet_dir) > 0 else -jet_w
			draw_rect(Rect2(sx, -30, jet_w, 16), Color(0.58, 0.92, 1.0, 0.68 * alpha))
