extends Node2D
# Shyver • Jellyfish Blessing (Official Shyver-V3-Kit integration for Zone 1).
# Wraps verbatim res://shyver/shyver.gd with Shyver-V3-Cast.png, Geyser.png, and Jelly.png
# on Zone 1's $Actors world canvas (strictly below HUD), connected to the existing
# support pickup, HUD portrait/button, silver coin toss, and special meter recharge.

const ShyverV3Script := preload("res://shyver/shyver.gd")
const PICKUP_TEX := preload("res://shyver/pickup.png")
const ICON_TEX := preload("res://shyver/icon32.png")
const SHYVER_SCALE := 0.50
const GEYSER_SCALE := 0.55

var over_player: Node2D = null   # hat + jelly, drawn in front of the player
var host
var pickup := Sprite2D.new()
var portrait := Sprite2D.new()
var portrait_texture: Texture2D = ICON_TEX
var requested := false
var previous := false

var fx: Node2D = null
var stored := false
var charges := 0

var _gap_recorded := false
var _recharge_base := 0.0
var _recorded_gap := 0.0
var _recharge_frac := 0.0
var _recharges_completed := 0


func _ready() -> void:
	host = get_parent()
	pickup.texture = PICKUP_TEX
	pickup.hframes = 8
	pickup.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pickup.hide()
	add_child(pickup)

	portrait.texture = ICON_TEX
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.hide()
	add_child(portrait)

	# Attach verbatim shyver.gd to $Actors above the player in the same world canvas (demo off).
	fx = ShyverV3Script.new()
	fx.demo = false
	fx.head_offset = Vector2(4.0, -84.0)
	fx.z_index = 4
	fx.recharge.connect(_on_v3_recharge)
	fx.finished.connect(_on_v3_finished)
	if host != null and host.has_node("Actors"):
		host.get_node("Actors").add_child(fx)
	else:
		add_child(fx)
	# Must be called AFTER add_child() because NOTIFICATION_READY re-enables _process.
	fx.set_process(false)
	# The hat and jelly land on the player, so they draw on their own layer
	# in front of the player instead of sorting with Shyver behind them.
	over_player = Node2D.new()
	over_player.name = "ShyverOverPlayer"
	over_player.z_index = 1
	over_player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx.get_parent().add_child(over_player)
	for piece in [fx.hat, fx.gel]:
		fx.remove_child(piece)
		over_player.add_child(piece)
	fx.actor.scale = Vector2(SHYVER_SCALE, SHYVER_SCALE)
	fx.pool.scale = Vector2(GEYSER_SCALE, GEYSER_SCALE)
	reset()


func _exit_tree() -> void:
	cancel()
	if is_instance_valid(fx):
		fx.queue_free()


func is_equipped() -> bool:
	return host != null and ("equipped_support" in host) and host.equipped_support == self


func is_active() -> bool:
	return fx != null and is_instance_valid(fx) and float(fx.clock) >= 0.0


# Utility recharge support: usable anytime the player holds a charge (mid-wave or between waves).
func can_activate() -> bool:
	return stored and not is_active() and host != null


func request_activation() -> void:
	requested = true


func consume_charge() -> void:
	charges = maxi(0, charges - 1)
	stored = charges > 0
	_sync_hud_text("SHYVER   •   TOSS" if not stored else ("SHYVER   •   " + load("res://controls.gd").hint("support", true) + ""))


func grant_charge() -> void:
	charges += 1
	stored = true
	_sync_hud_text(("SHYVER   •   " + load("res://controls.gd").hint("support", true) + ""))


func set_charges(count: int) -> void:
	charges = maxi(0, count)
	stored = charges > 0
	_sync_hud_text(("SHYVER   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY")


func clear_charges() -> void:
	charges = 0
	stored = false
	if not is_active():
		_sync_hud_text("SUPPORT   •   EMPTY")


func _sync_hud_text(text: String) -> void:
	if not is_equipped() or host == null or not is_instance_valid(host.support):
		return
	host.support.hint.text = text
	host.support.portrait.texture = portrait_texture
	host.support.portrait.visible = stored
	host.support.hint.modulate = Color("8ce8ff")


func _head_offset_for_character() -> Vector2:
	if host == null:
		return Vector2(4.0, -84.0)
	var dscale: float = float(host.depth_scale(host.feet.y)) if host.has_method("depth_scale") else 0.78
	var h := 108.0 * dscale
	var flip: bool = host.hero.flip_h if "hero" in host and host.hero != null else false
	var ox := -4.0 if flip else 4.0
	return Vector2(ox, -roundf(h))


func _compute_spawn_global(origin: Vector2, facing: int) -> Vector2:
	# Rosa-style: the water circle opens beside the player, on the player's lane.
	if host != null and host.has_method("summon_point"):
		return host.summon_point()
	var cam_left := 0.0
	if host != null and host.has_node("Camera"):
		cam_left = float(host.get_node("Camera").position.x) - 480.0
	var bounds: Vector2 = host.wave_bounds() if host != null and host.has_method("wave_bounds") else Vector2(54.0, 2186.0)
	var min_x := maxf(bounds.x + 48.0, cam_left + 96.0)
	var max_x := minf(bounds.y - 48.0, cam_left + 864.0)
	# Visible circle location to either side of caller (matches README.md & MP4 ~220 px spacing)
	var prefer_x := origin.x + float(facing) * 210.0
	if prefer_x < min_x or prefer_x > max_x:
		prefer_x = origin.x - float(facing) * 210.0
	var sx := clampf(prefer_x, min_x, max_x)
	var sy := clampf(origin.y, 386.0, 504.0)
	return Vector2(sx, sy)


func begin_cast(caster_origin: Variant = null, caster_facing: int = 0) -> bool:
	if is_active() or fx == null or host == null or not is_instance_valid(host.actor):
		return false
	var caller: Node2D = host.actor
	var origin: Vector2 = caster_origin if caster_origin is Vector2 else caller.global_position
	var facing: int = (-1 if caster_facing < 0 else 1) if caster_facing != 0 else (host.player_facing() if host.has_method("player_facing") else 1)
	fx.head_offset = _head_offset_for_character()
	_gap_recorded = false
	_recharge_base = 0.0
	_recorded_gap = 0.0
	_recharge_frac = 0.0

	var spawn_global := _compute_spawn_global(origin, facing)
	var ok: bool = fx.cast(caller, spawn_global)
	if ok:
		_sync_hud_text("SHYVER   •   WATER SUMMON")
	return ok


func trigger_for_player(origin: Vector2, facing: int) -> bool:
	if is_active():
		return false
	return begin_cast(origin, facing)


func cancel() -> void:
	if is_instance_valid(fx) and float(fx.clock) >= 0.0:
		fx.clear_fx()
	_gap_recorded = false
	_recharge_base = 0.0
	_recorded_gap = 0.0
	_recharge_frac = 0.0


func reset() -> void:
	cancel()
	requested = false
	previous = false
	stored = false
	charges = 0
	_recharges_completed = 0


func _on_v3_recharge(player: Node2D, fraction: float) -> void:
	if host == null or player != host.actor:
		return
	if not _gap_recorded:
		_gap_recorded = true
		_recharge_base = float(host.bonk_charges)
		_recorded_gap = float(maxi(0, int(host.MAX_BONKS) - int(host.bonk_charges)))
		_recharge_frac = 0.0
		_sync_hud_text("SHYVER   •   RECHARGING")
	_recharge_frac = minf(1.0, _recharge_frac + maxf(0.0, fraction))
	var target_charges: int = mini(int(host.MAX_BONKS), int(floor(_recharge_base + _recorded_gap * _recharge_frac + 0.0001)))
	if _recharge_frac >= 0.999:
		target_charges = int(host.MAX_BONKS)
		_recharges_completed += 1
		_sync_hud_text("SHYVER   •   SPECIAL FULL!")
	if host.has_method("set_player_special_charges"):
		host.set_player_special_charges(target_charges)
	elif "bonk_charges" in host:
		host.bonk_charges = target_charges


func _on_v3_finished() -> void:
	_gap_recorded = false
	_recharge_base = 0.0
	_recorded_gap = 0.0
	_recharge_frac = 0.0
	if is_equipped():
		_sync_hud_text(("SHYVER   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY")


func _step_v3(dt: float) -> void:
	if not is_active():
		return
	fx.head_offset = _head_offset_for_character()
	fx._process(dt)
	if is_instance_valid(over_player):
		over_player.global_transform = fx.global_transform
	if is_active():
		fx.actor.scale = Vector2(SHYVER_SCALE, SHYVER_SCALE)
		fx.pool.scale = Vector2(GEYSER_SCALE, GEYSER_SCALE)
		var t: float = float(fx.clock)
		if t >= 1.53 and t < 3.95 and is_instance_valid(fx.target):
			var v := clampf((t - 2.91) / 1.04, 0.0, 1.0)
			var grow := smoothstep(1.53, 2.49, t)
			var lift := smoothstep(1.88, 2.28, t)
			var toss := smoothstep(2.72, 2.91, t)
			var half_hand := Vector2(
				(1.0 if fx.actor.flip_h else -1.0) * (19.0 + 16.0 * lift + 7.0 * toss),
				-54.0 - 13.0 * lift - 19.0 * toss
			) * SHYVER_SCALE
			var head: Vector2 = fx.to_local(fx.target.global_position) + fx.head_offset
			fx.hat.position = (fx.origin + half_hand).lerp(head, v) - Vector2(0.0, 320.0 * v * (1.0 - v))
			fx.hat.scale = Vector2.ONE * maxf(0.001, 0.44 * grow + 0.44 * v)
		elif t >= 3.95:
			fx.hat.scale = Vector2.ONE * 0.88
		if t >= 1.53 and t < 2.91:
			_sync_hud_text("SHYVER   •   JELLY GIFT")
		elif t >= 2.91 and t < 3.95:
			_sync_hud_text("SHYVER   •   JELLY TOSS")


func advance(dt: float, pressed: bool) -> void:
	if (requested or (pressed and not previous)) and can_activate():
		host.activate_support()
	previous = pressed
	requested = false

	var tossing: bool = host.is_support_tossing() if host != null and host.has_method("is_support_tossing") else false
	if is_equipped() and host != null and is_instance_valid(host.support):
		host.support.hint.disabled = not can_activate() or tossing or is_active()
		host.support.portrait.texture = portrait_texture
		host.support.portrait.visible = stored
		host.support.hint.modulate = Color("8ce8ff")
		if not is_active() and not tossing:
			host.support.hint.text = ("SHYVER   •   " + load("res://controls.gd").hint("support", true) + "") if stored else "SUPPORT   •   EMPTY"

	var was_active := is_active()
	if host != null and host.has_method("step_support_toss"):
		host.step_support_toss(dt)
	if not was_active and is_active():
		dt = 0.0
	_step_v3(dt)


func advance_background(dt: float) -> void:
	_step_v3(dt)
