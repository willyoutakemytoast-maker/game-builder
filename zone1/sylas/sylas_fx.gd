extends Node2D
# Sylas • The Outcast visual renderer for Zone 1.
# Draws Circle.png, rising emerald sparks (FX.png index 2), Sylas.png (3x2 of 160x160 at (0,-66)),
# charm-kiss projectiles (1.28-1.82s), bobbing charm hearts above charmed enemies (FX.png index 0),
# and impact bursts (FX.png index 1) when charmed enemies strike each other.

const CIRCLE_TEX := preload("res://sylas/Circle.png")
const SYLAS_TEX := preload("res://sylas/Sylas.png")
const FX_TEX := preload("res://sylas/FX.png")

var elapsed := -1.0
var charm_ref = null
var kiss_targets: Array = []
var impact_flashes: Array = []  # [{"pos": Vector2, "age": float}]
var facing := 1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func start(spawn_global: Vector2, p_charm, initial_targets: Array, p_facing: int = 1) -> void:
	global_position = spawn_global
	charm_ref = p_charm
	kiss_targets = initial_targets.duplicate()
	impact_flashes.clear()
	facing = -1 if p_facing < 0 else 1
	elapsed = 0.0
	visible = true
	queue_redraw()


func add_impact_flash(world_pos: Vector2) -> void:
	impact_flashes.append({"pos": to_local(world_pos), "age": 0.0})


func cancel() -> void:
	elapsed = -1.0
	kiss_targets.clear()
	impact_flashes.clear()
	visible = false
	queue_redraw()


func step(dt: float) -> void:
	if elapsed < 0.0:
		return
	elapsed += dt
	for i in range(impact_flashes.size() - 1, -1, -1):
		impact_flashes[i]["age"] = float(impact_flashes[i]["age"]) + dt
		if float(impact_flashes[i]["age"]) >= 0.22:
			impact_flashes.remove_at(i)
	queue_redraw()


func _draw_fx_cell(idx: int, pos: Vector2, sc: float, alpha: float) -> void:
	if alpha <= 0.01:
		return
	var sz := Vector2(64.0, 64.0)
	var dst := sz * sc
	draw_texture_rect_region(
		FX_TEX,
		Rect2(pos - dst * 0.5, dst),
		Rect2(Vector2(idx * 64.0, 0.0), sz),
		Color(1.0, 1.0, 1.0, clampf(alpha, 0.0, 1.0))
	)


func _draw() -> void:
	if elapsed < 0.0:
		return
	var t := elapsed
	var fade := smoothstep(0.0, 0.32, t) * (1.0 - smoothstep(2.55, 3.08, t))
	if fade > 0.005:
		# Red ground summoning circle
		draw_texture(CIRCLE_TEX, Vector2(-112.0, -40.0), Color(1.0, 1.0, 1.0, fade))
		# Rising emerald sparks
		for k in 16:
			var q := fposmod(t * 0.85 + float(k) * 0.39, 1.0)
			var sp_pos := Vector2(sin(float(k) * 12.2 + t) * 78.0, -155.0 * q)
			_draw_fx_cell(2, sp_pos, 0.12 + 0.18 * q, fade * sin(q * PI))
		# Sylas 6-pose cast (0.58, 0.82, 1.12, 1.29, 2.13)
		var pose := 0 if t < 0.58 else (1 if t < 0.82 else (2 if t < 1.12 else (3 if t < 1.29 else (4 if t < 2.13 else 5))))
		var s_alpha := fade * smoothstep(0.14, 0.47, t)
		var src := Rect2(Vector2((pose % 3) * 160.0, floori(float(pose) / 3.0) * 160.0), Vector2(160.0, 160.0))
		draw_set_transform(Vector2(0.0, -66.0), 0.0, Vector2(float(facing), 1.0))
		draw_texture_rect_region(SYLAS_TEX, Rect2(-80.0, -80.0, 160.0, 160.0), src, Color(1.0, 1.0, 1.0, s_alpha))
		draw_set_transform(Vector2.ZERO)

	# Charm kiss & emerald spark trail flying from Sylas's hand to enemies (1.28 - 1.82s)
	if t > 1.28 and t < 1.82:
		var hand := Vector2(55.0 * float(facing), -111.0)
		for idx in kiss_targets.size():
			var e = kiss_targets[idx]
			if not is_instance_valid(e) or e.is_queued_for_deletion():
				continue
			var dest: Vector2 = to_local(e.global_position) + Vector2(0.0, -130.0)
			for k in 8:
				var u := clampf((t - 1.28) / 0.54 - float(k) * 0.024, 0.0, 1.0)
				if u <= 0.0:
					continue
				var p := hand.lerp(dest, u) - Vector2(0.0, sin(PI * u) * (74.0 + float(idx % 4) * 17.0))
				_draw_fx_cell(0 if k == 0 else 2, p, 0.95 if k == 0 else (0.38 - float(k) * 0.04), 1.0)

	# Bobbing charm hearts over currently charmed enemies
	if charm_ref != null and float(charm_ref.remaining) > 0.0:
		var rem: float = float(charm_ref.remaining)
		var heart_alpha := minf(1.0, rem * 4.0)
		for idx in charm_ref.marked.size():
			var e = charm_ref.marked[idx]
			if not charm_ref.active(e):
				continue
			var p: Vector2 = to_local(e.global_position) + Vector2(0.0, -130.0 + sin(t * 6.0 + float(idx)) * 3.0)
			_draw_fx_cell(0, p, 0.84 + 0.09 * sin(t * 9.0), heart_alpha)

	# Charmed enemy-vs-enemy impact flashes
	for fl in impact_flashes:
		var age: float = float(fl["age"])
		var alpha := clampf((0.22 - age) * 7.0, 0.0, 1.0)
		_draw_fx_cell(1, Vector2(fl["pos"]), 1.15, alpha)
