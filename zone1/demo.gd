extends Node2D

# Scale ground travel only. Walk cycles use distance; combat uses real time.
const Characters := preload("res://characters.gd")
const PlayerInput := preload("res://player_input.gd")
const WALK_PACE := 0.85
const PLAYER_SPEED := Vector2(260, 145) * WALK_PACE
var follow_step := 2240.0
var feet := Vector2(152,397)
var hero := Sprite2D.new()
const BonkRainFx := preload("res://BonkRain/bonk_rain_fx.gd")
const BONK_RAIN_DAMAGE := 1
const BOSS_BONK_CAPS := {"miniboss": 0.15, "boss": 0.05}
var mags_sprite := preload("res://Mags/mags.gd").new()
var mags_bonk_rain = BonkRainFx.new()
var coop_bonk_rains: Dictionary = {}
var _bonk_rain_cast_counter := 0
var _bonk_rain_cast_id := ""
var _bonk_rain_cast_damage: Dictionary = {}
# cast_id -> {enemy instance id: true}; each enemy is hit once per rain.
var _bonk_rain_cast_hit: Dictionary = {}
var comet_sprite := preload("res://Comet/comet.gd").new()
const HolyLightFx := preload("res://Bowman/holy_light_fx.gd")
const HOLY_LIGHT_TICK_DAMAGE := 1
const HOLY_LIGHT_FREEZE_DURATION := 2.0
const HOLY_LIGHT_MINIBOSS_FREEZE := 1.0
const HOLY_LIGHT_BOSS_FREEZE := 0.5
var bowman_sprite := preload("res://Bowman/bowman.gd").new()
var bowman_holy_light = HolyLightFx.new()
var coop_holy_lights: Dictionary = {}
var _holy_light_cast_counter := 0
var _holy_light_cast_id := ""
var _holy_light_cast_damage: Dictionary = {}
var eva_sprite := preload("res://EVa/eva.gd").new()
const NullRiftFx := preload("res://EVa/null_rift_fx.gd")
const NULL_RIFT_TICK_DAMAGE := 1
var eva_null_rift = NullRiftFx.new()
var coop_null_rifts: Dictionary = {}
var _null_rift_cast_counter := 0
# Enemies consumed by any Null Rift: instance id -> {enemy, ctrl, credited}.
var _rift_sinking: Dictionary = {}
var _null_rift_credited: Dictionary = {}
var kyubi_sprite := preload("res://Kyubi/kyubi.gd").new()
const KyubiLegionFx := preload("res://Kyubi/legion_fx.gd")
var kyubi_legion = KyubiLegionFx.new()
var coop_kyubi_legions: Dictionary = {}
var _kyubi_legion_cast_counter := 0
var kyubi_struck := {}
var daggers: Array[Dictionary] = []
var actor := Node2D.new()
var character_id: String = Characters.ENTER2CREDITS_ID
var player_inputs: Array = [PlayerInput.create_default(0, false)]
var toss := preload("res://coin/toss.gd").new()
var support := preload("res://rosa/support.gd").new()
var equipped_support: Node = null
var _pending_support_action: Callable = Callable()
var _pending_support_consume := false

# Six camera-locked waves along zone 1, four thugs each, no reinforcements.
# camera is the locked left edge and moves 256 px per wave from 0 to 1280.
# Each thug is [life, tough, entry, lane]: entry is "left", "right" or "bottom".
# lanes: 0 is back by the shops, 1 is the middle, 2 is the front by the curb.
var waves := [
	{"trigger": 360.0, "camera": 0.0, "min_x": 54.0, "max_x": 900.0,
		"thugs": [[3, false, "right", 0], [3, false, "left", 2], [3, false, "bottom", 1], [3, false, "right", 1]]},
	{"trigger": 940.0, "camera": 256.0, "min_x": 310.0, "max_x": 1156.0,
		"thugs": [[3, false, "right", 2], [3, false, "bottom", 0], [3, false, "left", 1], [3, false, "right", 0]]},
	{"trigger": 1196.0, "camera": 512.0, "min_x": 566.0, "max_x": 1412.0,
		"thugs": [[3, false, "left", 0], [3, false, "right", 1], [3, false, "bottom", 2], [6, true, "right", 2]]},
	{"trigger": 1452.0, "camera": 768.0, "min_x": 822.0, "max_x": 1668.0,
		"thugs": [[3, false, "right", 0], [6, true, "left", 1], [3, false, "bottom", 2], [3, false, "left", 2]]},
	{"trigger": 1708.0, "camera": 1024.0, "min_x": 1078.0, "max_x": 1924.0,
		"thugs": [[6, true, "right", 1], [3, false, "bottom", 0], [3, false, "left", 2], [6, true, "bottom", 1]]},
	{"trigger": 1964.0, "camera": 1280.0, "min_x": 1334.0, "max_x": 2186.0,
		"thugs": [[6, true, "left", 0], [3, false, "right", 2], [6, true, "bottom", 1], [3, false, "bottom", 2]]},
]
var wave_kills := 0
var wave_index := 0
var wave_active := false

func _ready() -> void:
	silver.contact.connect(silver_hit)
	add_child(support)
	$Actors.add_child(actor)
	var shadow := Polygon2D.new()
	for i in 24:
		shadow.polygon = shadow.polygon + PackedVector2Array([Vector2.from_angle(TAU*i/24)*Vector2(38,6)])
	shadow.color = Color(0.025,0.02,0.08,0.58)
	actor.add_child(shadow)
	# One centered cell contains the fighter, cord and disc, all mirrored together.
	hero.texture = THROW_SHEET
	hero.hframes = 3
	hero.vframes = 4
	hero.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hero.position.y = -52
	actor.add_child(hero)
	mags_sprite.visible = false
	actor.add_child(mags_sprite)
	mags_sprite.sword_hit.connect(mags_hit)
	mags_sprite.summon_apex.connect(_on_mags_summon_apex)
	add_child(mags_bonk_rain)
	mags_bonk_rain.setup(actor, mags_sprite, self, depth_scale)
	mags_bonk_rain.rock_impact.connect(_on_mags_bonk_rain_impact)
	comet_sprite.visible = false
	actor.add_child(comet_sprite)
	comet_sprite.brawler_hit.connect(comet_hit)
	comet_sprite.summon_apex.connect(_on_comet_summon_apex)
	bowman_sprite.visible = false
	actor.add_child(bowman_sprite)
	bowman_sprite.dagger_fire.connect(bowman_fire)
	bowman_sprite.summon_apex.connect(_on_bowman_summon_apex)
	add_child(bowman_holy_light)
	bowman_holy_light.setup(actor, bowman_sprite, self, depth_scale)
	bowman_holy_light.target_frozen.connect(_on_bowman_holy_light_frozen)
	bowman_holy_light.target_burn.connect(_on_bowman_holy_light_burn)
	bowman_holy_light.target_released.connect(_on_bowman_holy_light_released)
	eva_sprite.visible = false
	actor.add_child(eva_sprite)
	eva_sprite.whip_hit.connect(eva_hit)
	eva_sprite.summon_apex.connect(_on_eva_summon_apex)
	add_child(eva_null_rift)
	eva_null_rift.setup(actor, eva_sprite, self, depth_scale)
	_connect_null_rift(eva_null_rift, func() -> String: return "p1_null_rift")
	kyubi_sprite.visible = false
	actor.add_child(kyubi_sprite)
	kyubi_sprite.sweep_started.connect(func(_stage): kyubi_struck.clear())
	kyubi_sprite.sweep_active.connect(kyubi_strike)
	kyubi_sprite.summon_apex.connect(_on_kyubi_summon_apex)
	add_child(kyubi_legion)
	kyubi_legion.setup(actor, kyubi_sprite, self, depth_scale)
	_connect_kyubi_legion(kyubi_legion, func() -> String: return "p1_legion")
	actor.add_child(toss)
	toss.apex.connect(_on_support_coin_apex)
	equip_support(support)
	support_drop_pool = [support]
	support_rng.randomize()
	refresh()

func is_mags() -> bool:
	return character_id == Characters.MAGS_NOCTIS_ID

func is_comet() -> bool:
	return character_id == Characters.COMET_ECLIPSE_ID

func is_bowman() -> bool:
	return character_id == Characters.BOWMAN_ID

func is_eva() -> bool:
	return character_id == Characters.EVA_ID

func is_kyubi() -> bool:
	return character_id == Characters.DARK_KYUBI_ID

func current_move_speed() -> Vector2:
	if is_eva():
		return eva_sprite.move_speed
	if is_kyubi():
		return kyubi_sprite.move_speed
	return PLAYER_SPEED

func get_character_info() -> Dictionary:
	return Characters.get_by_id(character_id)

func get_registered_characters() -> Array:
	return Characters.all()

func configure_multiplayer_inputs(player_count: int = 2) -> Array:
	var count := maxi(1, player_count)
	var mp := count > 1
	player_inputs.clear()
	for slot in count:
		player_inputs.append(PlayerInput.create_default(slot, mp))
	return player_inputs

func select_character(next_id: String) -> bool:
	if not Characters.is_registered(next_id):
		return false
	cancel_support_toss()
	silver.cancel()
	clear_daggers()
	mags_bonk_rain.cancel(false)
	bowman_holy_light.cancel(false)
	eva_null_rift.cancel(false)
	kyubi_legion.cancel(false)
	mags_sprite.reset_state()
	comet_sprite.reset_state()
	bowman_sprite.reset_state()
	eva_sprite.reset_state()
	kyubi_sprite.reset_state()
	kyubi_struck.clear()
	special_wind = 0.0
	special_hit_done = false
	yo_taps = 0
	bonk_tapped = false
	bonk_rain_pending = false
	holy_light_pending = false
	null_rift_pending = false
	kyubi_legion_pending = false
	walk_travel = 0.0
	character_id = next_id
	hero.visible = not is_mags() and not is_comet() and not is_bowman() and not is_eva() and not is_kyubi()
	mags_sprite.visible = is_mags()
	comet_sprite.visible = is_comet()
	bowman_sprite.visible = is_bowman()
	eva_sprite.visible = is_eva()
	kyubi_sprite.visible = is_kyubi()
	mags_sprite.flip_h = hero.flip_h
	comet_sprite.flip_h = hero.flip_h
	if not is_bowman_holy_light_active():
		bowman_sprite.flip_h = hero.flip_h
	if not is_eva_null_rift_active():
		eva_sprite.flip_h = hero.flip_h
	if not is_kyubi_legion_active():
		kyubi_sprite.flip_h = hero.flip_h
	kyubi_sprite.sync_beasts()
	hero.modulate = Color.WHITE
	mags_sprite.modulate = Color.WHITE
	comet_sprite.modulate = Color.WHITE
	bowman_sprite.modulate = Color.WHITE
	eva_sprite.modulate = Color.WHITE
	kyubi_sprite.modulate = Color.WHITE
	if not is_mags() and not is_comet() and not is_bowman() and not is_eva() and not is_kyubi():
		guard_pose()
	return true

func cycle_character() -> String:
	var next_idx := (Characters.index_of(character_id) + 1) % Characters.count()
	var next_id: String = Characters.get_by_index(next_idx)["id"]
	select_character(next_id)
	return character_id

func _exit_tree() -> void:
	clear_daggers()
	cancel_support_toss()

func equip_support(next_support: Node) -> void:
	cancel_support_toss()
	equipped_support = next_support

func is_support_tossing() -> bool:
	return toss.elapsed >= 0.0 or (is_mags() and mags_sprite.is_summoning()) or (is_comet() and comet_sprite.is_summoning()) or (is_bowman() and bowman_sprite.is_summoning()) or (is_eva() and eva_sprite.is_summoning()) or (is_kyubi() and kyubi_sprite.is_summoning())

func step_support_toss(dt: float) -> void:
	if is_mags():
		mags_sprite.step_summon(dt)
	elif is_comet():
		comet_sprite.step_summon(dt)
	elif is_bowman():
		bowman_sprite.step_summon(dt)
	elif is_eva():
		eva_sprite.step_summon(dt)
	elif is_kyubi():
		kyubi_sprite.step_summon(dt)
	else:
		toss.step(dt)

func cancel_support_toss() -> void:
	_pending_support_action = Callable()
	_pending_support_consume = false
	toss.cancel()
	mags_sprite.cancel_summon()
	comet_sprite.cancel_summon()
	bowman_sprite.cancel_summon()
	eva_sprite.cancel_summon()
	kyubi_sprite.cancel_summon()

func activate_support(trigger_callback: Callable = Callable()) -> bool:
	if is_support_tossing() or special_wind > 0.0 or is_mags_bonk_rain_active() or is_bowman_holy_light_active() or is_eva_null_rift_active() or is_kyubi_legion_active():
		return false
	var callback := trigger_callback
	var consume_from_equipped := false
	if not callback.is_valid():
		if equipped_support == null:
			return false
		if equipped_support.has_method("can_activate") and not equipped_support.can_activate():
			return false
		if not equipped_support.has_method("begin_cast"):
			return false
		consume_from_equipped = true
		callback = Callable(equipped_support, "begin_cast")
	_pending_support_action = callback
	silver.cancel()
	mags_sprite.cancel_combo()
	comet_sprite.cancel_combo()
	bowman_sprite.cancel_combo()
	eva_sprite.cancel_combo()
	kyubi_sprite.cancel_combo()
	kyubi_struck.clear()
	yo_taps = 0
	bonk_tapped = false
	if is_mags():
		_pending_support_consume = consume_from_equipped
		mags_sprite.flip_h = hero.flip_h
		mags_sprite.start_summon()
	elif is_comet():
		_pending_support_consume = consume_from_equipped
		comet_sprite.flip_h = hero.flip_h
		comet_sprite.start_summon()
	elif is_bowman():
		_pending_support_consume = consume_from_equipped
		bowman_sprite.flip_h = hero.flip_h
		bowman_sprite.start_summon()
	elif is_eva():
		_pending_support_consume = consume_from_equipped
		eva_sprite.flip_h = hero.flip_h
		eva_sprite.start_summon()
	elif is_kyubi():
		_pending_support_consume = consume_from_equipped
		kyubi_sprite.flip_h = hero.flip_h
		kyubi_sprite.start_summon()
	else:
		_pending_support_consume = false
		if consume_from_equipped and equipped_support.has_method("consume_charge"):
			equipped_support.consume_charge()
		toss.start(hero)
	return true

func _on_support_coin_apex() -> void:
	var action := _pending_support_action
	_pending_support_action = Callable()
	_pending_support_consume = false
	if action.is_valid():
		action.call()

func _on_mags_summon_apex() -> void:
	if _pending_support_consume:
		_pending_support_consume = false
		if equipped_support != null and is_instance_valid(equipped_support) and equipped_support.has_method("consume_charge"):
			equipped_support.consume_charge()
	var action := _pending_support_action
	_pending_support_action = Callable()
	if action.is_valid():
		action.call()

func _on_comet_summon_apex() -> void:
	_on_mags_summon_apex()

func _on_bowman_summon_apex() -> void:
	_on_mags_summon_apex()

func _on_eva_summon_apex() -> void:
	_on_mags_summon_apex()

func _on_kyubi_summon_apex() -> void:
	_on_mags_summon_apex()

# Support pickups drop from defeated enemies. Every entry is a support character
# node; add future supports here and they drop through the same logic.
const SUPPORT_DROP_CHANCE := 0.10
const SUPPORT_DROP_FALL := 0.65
const STREET_MIN_X := 54.0
const STREET_MAX_X := 2186.0
const STREET_TOP_Y := 373.0
const STREET_BOTTOM_Y := 520.0
var support_drop_pool: Array = []
var support_drops: Array[Sprite2D] = []
var support_rng := RandomNumberGenerator.new()

func support_drop_bounds() -> Rect2:
	# While a wave locks the camera the player cannot leave the wave's walls.
	var min_x := STREET_MIN_X
	var max_x := STREET_MAX_X
	if wave_active and wave_index < waves.size():
		min_x = maxf(min_x, waves[wave_index].min_x)
		max_x = minf(max_x, waves[wave_index].max_x)
	return Rect2(min_x, STREET_TOP_Y, max_x - min_x, STREET_BOTTOM_Y - STREET_TOP_Y)

func clamp_support_drop(at: Vector2) -> Vector2:
	var bounds := support_drop_bounds()
	return Vector2(clampf(at.x, bounds.position.x, bounds.end.x), clampf(at.y, bounds.position.y, bounds.end.y))

# Roll the 10% chance for one defeated enemy. Returns the drop or null.
func roll_support_drop(at: Vector2) -> Sprite2D:
	if support_drop_pool.is_empty():
		return null
	if support_rng.randf() >= SUPPORT_DROP_CHANCE:
		return null
	var who = support_drop_pool[support_rng.randi_range(0, support_drop_pool.size() - 1)]
	return spawn_support_drop(at, who)

func spawn_support_drop(at: Vector2, who) -> Sprite2D:
	var spot := clamp_support_drop(at)
	var drop := Sprite2D.new()
	if who != null and "pickup" in who and who.pickup is Sprite2D and who.pickup.texture != null:
		drop.texture = who.pickup.texture
		drop.hframes = who.pickup.hframes
	else:
		drop.texture = preload("res://rosa/pickup.png")
		drop.hframes = 8
	drop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	drop.set_meta("support", who)
	drop.set_meta("ground", spot)
	drop.set_meta("age", 0.0)
	drop.position = spot
	$Actors.add_child(drop)
	support_drops.append(drop)
	place_support_drop(drop)
	return drop

func place_support_drop(drop: Sprite2D) -> void:
	var spot: Vector2 = drop.get_meta("ground")
	var age: float = drop.get_meta("age")
	# Same fall-in as Rosa's original pickup, then a gentle bob.
	var lift := 24.0 + roundf(136.0 * pow(maxf(0.0, 1.0 - age / SUPPORT_DROP_FALL), 2.0))
	if age > SUPPORT_DROP_FALL:
		lift += roundf(3.0 * sin((age - SUPPORT_DROP_FALL) * 5.0))
	drop.frame = int(age * 10.0) % drop.hframes
	drop.position = spot - Vector2(0, lift)
	apply_depth_scale(drop, spot.y)

func step_support_drops(dt: float) -> void:
	for drop in support_drops.duplicate():
		if not is_instance_valid(drop):
			support_drops.erase(drop)
			continue
		drop.set_meta("age", float(drop.get_meta("age")) + dt)
		place_support_drop(drop)
		var spot: Vector2 = drop.get_meta("ground")
		# Never collect mid coin toss, so a pickup can't cancel or swap during the toss.
		if not is_support_tossing() and drop.get_meta("age") >= SUPPORT_DROP_FALL and absf(feet.x - spot.x) < 36.0 and absf(feet.y - spot.y) < 34.0:
			collect_support_drop(drop)

# One support slot: picking up a different support replaces the equipped one,
# clearing the old support's unused charges and giving the new one 1 charge.
# Picking up the same support again adds a charge.
func collect_support_drop(drop: Sprite2D) -> void:
	var who = drop.get_meta("support")
	support_drops.erase(drop)
	drop.queue_free()
	if who == null or not is_instance_valid(who):
		return
	var previous = equipped_support
	if previous != null and is_instance_valid(previous) and previous != who:
		clear_support_charges(previous)
		set_support_charges(who, 1)
		equip_support(who)
		refresh_support_hud()
		return
	grant_support_charge(who)
	if equipped_support == null:
		equip_support(who)
	refresh_support_hud()

func grant_support_charge(who) -> void:
	if who.has_method("grant_charge"):
		who.grant_charge()
	elif "charges" in who:
		who.charges = int(who.charges) + 1
		if "stored" in who:
			who.stored = true

func set_support_charges(who, count: int) -> void:
	if who.has_method("set_charges"):
		who.set_charges(count)
		return
	if "charges" in who:
		who.charges = count
	if "stored" in who:
		who.stored = count > 0

func clear_support_charges(who) -> void:
	if who == null or not is_instance_valid(who):
		return
	if who.has_method("clear_charges"):
		who.clear_charges()
		return
	set_support_charges(who, 0)

# Rosa owns the shared Support portrait/button, so mirror the equipped support there.
func refresh_support_hud() -> void:
	if not is_instance_valid(support):
		return
	var who = equipped_support
	if who == support or who == null:
		support.portrait.texture = support.portrait_texture
		support.portrait.visible = support.charges > 0
		return
	var charged := support_has_charge(who)
	support.portrait.visible = charged
	if who != null and is_instance_valid(who) and "portrait" in who and who.portrait is Sprite2D and who.portrait.texture != null:
		support.portrait.texture = who.portrait.texture
	support.hint.text = "SUPPORT   •   E / RT" if charged else "SUPPORT   •   EMPTY"
	var ready: bool = who != null and is_instance_valid(who) and who.has_method("can_activate") and who.can_activate()
	support.hint.disabled = not ready or is_support_tossing()

func support_has_charge(who) -> bool:
	if who == null or not is_instance_valid(who):
		return false
	if "charges" in who:
		return who.charges > 0
	if "stored" in who:
		return who.stored
	return who.has_method("can_activate") and who.can_activate()

func clear_support_drops() -> void:
	for drop in support_drops:
		if is_instance_valid(drop):
			drop.queue_free()
	support_drops.clear()

func step_support(dt: float, pressed: bool) -> void:
	if equipped_support != null and equipped_support.has_method("advance"):
		equipped_support.advance(dt, pressed)
	else:
		if pressed:
			activate_support()
		step_support_toss(dt)
	# A support replaced mid-summon keeps playing its cast and burns off screen-side.
	for who in support_drop_pool:
		if who != equipped_support and is_instance_valid(who) and who.has_method("advance_background"):
			who.advance_background(dt)

# A complete tap can arrive between display updates. Ignore key repeat.
var yo_taps := 0
var bonk_tapped := false
var restart_tapped := false
var support_tapped := false

func _input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo() or $HUD/Display.tuning or $HUD/Display.selecting_character:
		return
	if event is InputEventKey and event.keycode == KEY_TAB:
		cycle_character()
		return
	if event is InputEventKey and event.keycode == KEY_R:
		restart_tapped = true
	var p1 = player_inputs[0]
	p1.handle_event(event)
	yo_taps += p1.attack_taps
	p1.attack_taps = 0
	if p1.special_tapped:
		bonk_tapped = true
		p1.special_tapped = false
	if p1.support_tapped:
		support_tapped = true
		p1.support_tapped = false

func _process(delta: float) -> void:
	if $HUD/Display.tuning or $HUD/Display.selecting_character:
		yo_taps = 0
		bonk_tapped = false
		restart_tapped = false
		support_tapped = false
		return
	follow_step = 380 * delta
	var p1 = player_inputs[0]
	var move: Vector2 = p1.get_move_vector()
	var yo: bool = p1.is_attack_pressed()
	var bonk: bool = p1.is_special_pressed()
	var support_pressed: bool = support_tapped or p1.consume_support_pressed()
	support_tapped = false
	var tossing := is_support_tossing()
	var swinging := player_attacking()
	var starting_bonk := (bonk_tapped or (bonk and not bonk_held)) and bonk_ready
	if tossing or swinging or yo_taps > 0 or yo or starting_bonk:
		step = Vector2.ZERO
	else:
		if move.x != 0:
			hero.flip_h = move.x < 0
			if not is_mags_bonk_rain_active():
				mags_sprite.flip_h = hero.flip_h
			comet_sprite.flip_h = hero.flip_h
			if not is_bowman_holy_light_active():
				bowman_sprite.flip_h = hero.flip_h
			if not is_eva_null_rift_active():
				eva_sprite.flip_h = hero.flip_h
			if not is_kyubi_legion_active():
				kyubi_sprite.flip_h = hero.flip_h
		step = move.limit_length() * current_move_speed() * delta
		feet += step
	if restart_tapped or Input.is_key_pressed(KEY_R):
		reset_wave()
		feet = Vector2(152,397)
		hero.flip_h = false
		mags_sprite.flip_h = false
		comet_sprite.flip_h = false
		bowman_sprite.flip_h = false
		eva_sprite.flip_h = false
		kyubi_sprite.flip_h = false
		kyubi_sprite.sync_beasts()
		refresh()
		return
	refresh()
	step_support(delta, support_pressed)
	step_support_drops(delta)
	fight(delta, yo, bonk)

func refresh() -> void:
	if wave_active and enemies.is_empty():
		wave_active = false
		wave_index += 1
	if not wave_active and wave_index < waves.size() and feet.x >= waves[wave_index].trigger:
		start_wave()
	if wave_active:
		var wave: Dictionary = waves[wave_index]
		feet.x = clampf(feet.x, wave.min_x, wave.max_x)
	feet.x = clampf(feet.x,54,2186)
	feet.y = clampf(feet.y,373,520)
	actor.position = feet.round()
	apply_depth_scale(actor, feet.y)
	var left := clampf(actor.position.x-410,0,1280)
	if wave_active:
		left = waves[wave_index].camera
	if feet.x == 152 and wave_index == 0 and not wave_active:
		left = 0
	else:
		left = move_toward($Camera.position.x-480,left,ceilf(follow_step))
	$Camera.position.x = left+480
	$Street.set_view(left)
	if wave_index >= waves.size() and feet.x >= 2180 and not reached:
		reached = true
		zone_two_requested.emit()

signal zone_two_requested
const Thug := preload("res://thug.gd")
var enemies: Array[Thug] = []
var corpses: Array[Thug] = []
var reached := false
const MAX_HP := 6
# Playtest adjustments last through R, but never change the saved defaults.
const DEFAULT_DAMAGE := {"yoyo": 1, "bonk": 2, "enemy": 1}
var damage := DEFAULT_DAMAGE.duplicate()
# F2 tuning: extra HP added to every thug on top of its authored life.
# Regular thugs (3) and tough thugs (6) both get it, so tough stays tougher.
const MAX_ENEMY_BONUS := 9
var enemy_hp_bonus := 0
var hp := MAX_HP
var silver := preload("res://silver_combo.gd").new()
var hurt := 0.0
# The same stock lasts across all waves until the player loses a life.
const MAX_BONKS := 3
var bonk_charges := MAX_BONKS
var bonk_held := false
# Mags pressed K while no enemy was on screen yet and is still holding it.
var bonk_rain_pending := false
# Bowman pressed K while no enemy was on screen yet and is still holding it.
var holy_light_pending := false
# E-Va pressed K while no enemy was on screen yet and is still holding it.
var null_rift_pending := false
# Dark Kyubi pressed K while no enemy was on screen yet and is still holding it.
var kyubi_legion_pending := false
var bonk_ready: bool:
	get:
		if bonk_charges <= 0 or enemies.is_empty() or wave_index >= waves.size():
			return false
		if is_mags():
			# Ready only when at least one enemy is actually on screen to target.
			return not is_mags_bonk_rain_active() and not is_support_tossing() and not get_bonk_rain_targets(feet).is_empty()
		if is_bowman():
			# Ready only when at least one enemy is actually on screen to target.
			return not is_bowman_holy_light_active() and not is_support_tossing() and not get_holy_light_target_enemies(feet).is_empty()
		if is_eva():
			# Ready only when at least one enemy is actually on screen to target.
			return not is_eva_null_rift_active() and not is_support_tossing() and not get_null_rift_target_enemies(feet).is_empty()
		if is_kyubi():
			# Ready only when at least one enemy is actually on screen to target.
			return not is_kyubi_legion_active() and not is_support_tossing() and not get_kyubi_legion_target_enemies(feet).is_empty()
		if is_comet():
			return false
		return special_wind <= 0.0
var special_wind := 0.0
var special_hit_done := false
const SPECIAL_WIND := 0.72
const SPECIAL_HIT_T := 0.48

# The original guard is also used for the HUD portrait.
const THROW_SHEET := preload("street/panda_throw.png")
const WALK_SHEET := preload("street/panda_walk.png")
const BONK_SHEET := preload("street/panda_bonk.png")
const WALK_STRIDE := 22.0
var step := Vector2.ZERO
var walk_travel := 0.0

func use_sheet(sheet: Texture2D, columns: int, rows: int) -> void:
	if hero.texture == sheet:
		return
	hero.texture = sheet
	hero.hframes = columns
	hero.vframes = rows
	hero.frame = 0
	hero.position = Vector2(0, -60 if sheet == BONK_SHEET else -52)

func guard_pose() -> void:
	use_sheet(THROW_SHEET, 3, 4)
	hero.frame = 0

func update_bonk_pose() -> void:
	use_sheet(BONK_SHEET, 3, 4)
	var t := 1.0 - special_wind / SPECIAL_WIND
	hero.frame = clampi(floori(t * 12.0), 0, 11)


func update_pose() -> void:
	if special_wind > 0.0:
		update_bonk_pose()
		return
	if silver.frame >= 0:
		use_sheet(silver.SHEET, 4, 6)
		# Pivot (80, 180) in a centered 320 x 192 cell, mirrored about feet.
		hero.position = Vector2(-80 if hero.flip_h else 80, -84)
		hero.frame = silver.frame
		return
	if step.length() <= 0.001:
		walk_travel = 0.0
		guard_pose()
		return
	use_sheet(WALK_SHEET, 4, 2)
	walk_travel += step.length()
	hero.frame = int(walk_travel / WALK_STRIDE) % 8

func reset_wave() -> void:
	if is_instance_valid(support):
		support.reset()
	if equipped_support != null and equipped_support != support and is_instance_valid(equipped_support) and equipped_support.has_method("reset"):
		equipped_support.reset()
	for e in enemies:
		e.queue_free()
	enemies.clear()
	for e in corpses:
		if is_instance_valid(e):
			e.queue_free()
	corpses.clear()
	clear_daggers()
	clear_support_drops()
	wave_index = 0
	wave_active = false
	wave_kills = 0
	reached = false
	bonk_held = false
	bonk_rain_pending = false
	holy_light_pending = false
	null_rift_pending = false
	kyubi_legion_pending = false
	walk_travel = 0.0
	for slot in coop_bonk_rains:
		var ctrl = coop_bonk_rains[slot]
		if is_instance_valid(ctrl):
			ctrl.cancel(true, MAX_BONKS)
	for slot in coop_holy_lights:
		var ctrl = coop_holy_lights[slot]
		if is_instance_valid(ctrl):
			ctrl.cancel(true, MAX_BONKS)
	for slot in coop_null_rifts:
		var ctrl = coop_null_rifts[slot]
		if is_instance_valid(ctrl):
			ctrl.cancel(true, MAX_BONKS)
	for slot in coop_kyubi_legions:
		var ctrl = coop_kyubi_legions[slot]
		if is_instance_valid(ctrl):
			ctrl.cancel(true, MAX_BONKS)
	start_life(0.0)

func defeat() -> void:
	# Preserve the fight and held input: require a fresh press after respawn.
	start_life(1.25)

func start_life(recovery: float) -> void:
	hp = MAX_HP
	bonk_charges = MAX_BONKS
	hurt = recovery
	cancel_support_toss()
	silver.cancel()
	yo_taps = 0
	bonk_tapped = false
	restart_tapped = false
	support_tapped = false
	special_wind = 0.0
	special_hit_done = false
	hero.modulate = Color.WHITE
	mags_bonk_rain.cancel(true, MAX_BONKS)
	_bonk_rain_cast_damage.clear()
	_bonk_rain_cast_hit.clear()
	bowman_holy_light.cancel(true, MAX_BONKS)
	_holy_light_cast_damage.clear()
	eva_null_rift.cancel(true, MAX_BONKS)
	kyubi_legion.cancel(true, MAX_BONKS)
	mags_sprite.modulate = Color.WHITE
	mags_sprite.reset_state()
	comet_sprite.modulate = Color.WHITE
	comet_sprite.reset_state()
	bowman_sprite.modulate = Color.WHITE
	bowman_sprite.reset_state()
	eva_sprite.modulate = Color.WHITE
	eva_sprite.reset_state()
	kyubi_sprite.modulate = Color.WHITE
	kyubi_sprite.reset_state()
	kyubi_struck.clear()
	clear_daggers()
	if not is_mags() and not is_comet() and not is_bowman() and not is_eva() and not is_kyubi():
		guard_pose()

func lane_y(_x: float, lane: int) -> float:
	# Same three lanes across the zone, including the left stretch.
	return lerpf(384.0, 510.0, float(lane) / 2.0)

func depth_scale(y: float) -> float:
	# Smaller than the old 1.0 sprite. Front of the street (bottom) is larger.
	var t := clampf(inverse_lerp(373.0, 520.0, y), 0.0, 1.0)
	return lerpf(0.68, 0.86, t)

func apply_depth_scale(node: Node2D, y: float) -> void:
	var s := depth_scale(y)
	node.scale = Vector2(s, s)

func offscreen_x(from_left: bool, slot: int) -> float:
	var left: float = waves[wave_index].camera
	if from_left:
		return left - 80.0 - slot * 54.0
	return left + 960.0 + 80.0 + slot * 54.0

# Bottom entries start below the 540 px viewport and walk up onto the street.
const BOTTOM_ENTRY_Y := 600.0

func offscreen_bottom(slot: int, lane: int) -> Vector2:
	var left: float = waves[wave_index].camera
	# Spread across the locked view, clear of the very edges.
	var x := left + 200.0 + slot * 230.0 + lane * 40.0
	x = clampf(x, left + 140.0, left + 820.0)
	return Vector2(x, BOTTOM_ENTRY_Y + slot * 15.0)

func add_thug(x: float, lane: int, life: int, tough: bool) -> void:
	var entry := "right"
	if wave_active and x < waves[wave_index].camera:
		entry = "left"
	spawn_thug(Vector2(x, lane_y(x, lane)), lane, life, tough, entry)

func spawn_thug(at: Vector2, lane: int, life: int, tough: bool, entry: String) -> Thug:
	var e := Thug.new()
	e.walk_speed *= WALK_PACE
	e.position = at
	e.flip_h = at.x < feet.x
	# Offset the initial step so a group doesn't march in lockstep.
	e.travel = lane * 3 * Thug.STRIDE
	e.set_meta("base_life", life)
	e.set_meta("life", maxi(1, life + enemy_hp_bonus))
	e.set_meta("max_life", maxi(1, life + enemy_hp_bonus))
	e.set_meta("tough", tough)
	e.set_meta("lane", lane)
	e.set_meta("entry", entry)
	# Entered once the thug is on the street inside the wave walls; from then on
	# it stays inside the active wave bounds.
	var inside_x := at.x >= STREET_MIN_X and at.x <= STREET_MAX_X
	if wave_active:
		inside_x = at.x >= waves[wave_index].min_x and at.x <= waves[wave_index].max_x
	e.set_meta("entered", inside_x and at.y >= STREET_TOP_Y and at.y <= STREET_BOTTOM_Y)
	e.set_meta("flank_side", 0)
	e.base_tint = Color(1.0, 0.55, 0.42) if tough else Color.WHITE
	e.modulate = e.base_tint
	$Actors.add_child(e)
	enemies.append(e)
	apply_depth_scale(e, e.position.y)
	return e

func start_wave() -> void:
	wave_active = true
	wave_kills = 0
	var wave: Dictionary = waves[wave_index]
	var slots := {"left": 0, "right": 0, "bottom": 0}
	for spec in wave.thugs:
		var entry: String = spec[2]
		var lane: int = spec[3]
		var slot: int = slots[entry]
		slots[entry] = slot + 1
		if entry == "bottom":
			spawn_thug(offscreen_bottom(slot, lane), lane, spec[0], spec[1], entry)
		else:
			var x := offscreen_x(entry == "left", slot)
			spawn_thug(Vector2(x, lane_y(x, lane)), lane, spec[0], spec[1], entry)

func note_kill(_tough: bool) -> void:
	wave_kills += 1

func wave_bounds() -> Vector2:
	if wave_active and wave_index < waves.size():
		return Vector2(waves[wave_index].min_x, waves[wave_index].max_x)
	return Vector2(STREET_MIN_X, STREET_MAX_X)

# Keep entered thugs inside the active wave walls and the street band.
# Thugs still walking in from the sides or the bottom are left alone.
func contain_thug(e: Thug) -> void:
	if not e.get_meta("entered"):
		var bounds := wave_bounds()
		var on_street := e.position.y <= STREET_BOTTOM_Y and e.position.y >= STREET_TOP_Y
		if e.get_meta("entry") == "bottom":
			if e.position.y <= STREET_BOTTOM_Y:
				e.set_meta("entered", true)
		elif e.position.x >= bounds.x and e.position.x <= bounds.y and on_street:
			e.set_meta("entered", true)
	if e.get_meta("entered"):
		var bounds := wave_bounds()
		e.position.x = clampf(e.position.x, bounds.x, bounds.y)
		e.position.y = clampf(e.position.y, STREET_TOP_Y, STREET_BOTTOM_Y)

# Change the toughness bonus. Living thugs gain or lose the same HP on both
# current and max life, so damage already taken is kept. Lowering never kills:
# current life stays at least 1.
func set_enemy_hp_bonus(value: int) -> void:
	var next := clampi(value, 0, MAX_ENEMY_BONUS)
	if next == enemy_hp_bonus:
		return
	enemy_hp_bonus = next
	for e in enemies:
		if not is_instance_valid(e):
			continue
		var base: int = e.get_meta("base_life", e.get_meta("max_life"))
		var old_max: int = e.get_meta("max_life")
		var new_max := maxi(1, base + enemy_hp_bonus)
		var life: int = e.get_meta("life") + (new_max - old_max)
		e.set_meta("max_life", new_max)
		e.set_meta("life", clampi(life, 1, new_max))

var _next_attack_id := 0

func next_attack_id(tag: String = "atk") -> String:
	_next_attack_id += 1
	return "%s:%d" % [tag, _next_attack_id]

# Return true if the target was defeated, including overkill from tuned hits.
func hit_enemy(e: Sprite2D, amount: int, auto_knockdown: bool = true) -> bool:
	var life: int = e.get_meta("life") - amount
	if life > 0:
		e.set_meta("life", life)
		return false
	e.set_meta("life", 0)
	if e.has_method("clear_all_freezes"):
		e.clear_all_freezes()
	if e.has_method("clear_all_legion_grabs"):
		e.clear_all_legion_grabs()
	var drop_at := e.position
	enemies.erase(e)
	if null_rift_try_swallow(e):
		note_kill(e.get_meta("tough", false))
		roll_support_drop(drop_at)
		return true
	if auto_knockdown and e.has_method("begin_knockdown"):
		e.begin_knockdown()
	elif "down" in e:
		e.down = true
	corpses.append(e)
	note_kill(e.get_meta("tough", false))
	roll_support_drop(drop_at)
	return true

# Reusable enemy-agnostic reaction strike resolver. Works for Thug and any future
# enemy Sprite2D that owns an EnemyReaction child named/bound as `reaction`.
func apply_reaction_strike(e: Sprite2D, mode: String, facing: int, dmg: int, opts: Dictionary = {}) -> bool:
	if not is_instance_valid(e) or not enemies.has(e):
		return false
	var rx: EnemyReaction = e.get("reaction") if "reaction" in e else null
	var attack_id: Variant = opts.get("attack_id", null)
	if rx != null:
		if not rx.can_accept_attack(attack_id):
			return false
		if mode == "stomp":
			if not rx.can_accept_stomp():
				return false
		elif not opts.get("allow_grounded", false) and not rx.can_accept_standing_hit():
			return false
	elif mode == "stomp":
		return false

	var ko := hit_enemy(e, dmg, false)
	var wall: float = opts.get("wall", STREET_MIN_X if facing < 0 else STREET_MAX_X)
	var knockback: float = opts.get("knockback", 0.0)

	match mode:
		"lean":
			if ko:
				if rx != null:
					rx.mark_attack_applied(attack_id)
					rx.start_defeated(false, facing)
				elif e.has_method("begin_knockdown"):
					e.begin_knockdown(false)
			else:
				if knockback > 0.0:
					var space := maxf(0.0, (wall - e.position.x) * facing)
					e.position.x += facing * minf(knockback, space)
				var level: int = opts.get("lean_level", 0)
				var duration: float = opts.get("duration", 0.34)
				if e.has_method("apply_lean"):
					e.apply_lean(level, facing, duration, attack_id)
				elif rx != null:
					rx.start_lean(level, facing, duration, attack_id)
		"launch":
			if e.has_method("apply_launch"):
				e.apply_launch(facing, ko, attack_id)
			elif rx != null:
				rx.start_launch(facing, ko, attack_id)
		"knockdown":
			var down_dur: float = opts.get("duration", 0.78)
			var fall_dur: float = opts.get("fall_duration", 0.16)
			if e.has_method("apply_knockdown"):
				e.apply_knockdown(facing, down_dur, fall_dur, ko, attack_id)
			elif rx != null:
				rx.start_knockdown(facing, down_dur, fall_dur, ko, attack_id)
		"stomp":
			if e.has_method("apply_stomp"):
				e.apply_stomp(facing, ko, attack_id)
			elif rx != null:
				rx.start_stomp(facing, ko, attack_id)
	return true

func targets_in_forward_box(origin: Vector2, facing: int, reach: float, lane_tol: float) -> Array[Sprite2D]:
	var sc := depth_scale(origin.y)
	var world_reach := reach * sc
	var world_lane := lane_tol * sc
	var out: Array[Sprite2D] = []
	for e in enemies.duplicate():
		if not is_instance_valid(e):
			continue
		var diff: Vector2 = e.position - origin
		var forward := diff.x * float(facing)
		if forward >= 0.0 and forward <= world_reach and absf(diff.y) <= world_lane:
			if not out.has(e):
				out.append(e)
	return out

# Co-op / multiplayer strike resolver so independent player characters can combine
# attacks (e.g., Player 1 Mags launch -> settle -> Player 2 Comet stomp).
func resolve_coop_strike(attacker_id: String, strike_number: int, origin: Vector2, facing: int, attack_id: Variant = null) -> Array[Sprite2D]:
	var dir := -1 if facing < 0 else 1
	var wall: float = STREET_MIN_X if dir < 0 else STREET_MAX_X
	if wave_active:
		wall = waves[wave_index].min_x if dir < 0 else waves[wave_index].max_x
	var aid: Variant = attack_id if attack_id != null else next_attack_id("%s_%d" % [attacker_id, strike_number])
	var struck: Array[Sprite2D] = []
	if attacker_id == Characters.MAGS_NOCTIS_ID:
		var strike_dmg: int = mags_sprite.get_strike_damage(strike_number, damage.yoyo)
		var knockback: float = mags_sprite.get_strike_knockback(strike_number)
		var stagger_time: float = maxf(mags_sprite.get_strike_stagger(strike_number), 0.34)
		var targets := targets_in_forward_box(origin, dir, mags_sprite.sword_reach, mags_sprite.lane_tolerance)
		var mode := "launch" if strike_number == 3 else "lean"
		for e in targets:
			if apply_reaction_strike(e, mode, dir, strike_dmg, {
				"attack_id": aid,
				"wall": wall,
				"knockback": knockback if strike_number < 3 else 0.0,
				"lean_level": clampi(strike_number - 1, 0, 1),
				"duration": stagger_time,
			}):
				struck.append(e)
	elif attacker_id == Characters.COMET_ECLIPSE_ID:
		var strike_dmg: int = comet_sprite.get_strike_damage(strike_number, damage.yoyo)
		var knockback: float = comet_sprite.get_strike_knockback(strike_number)
		var targets := targets_in_forward_box(origin, dir, comet_sprite.brawler_reach, comet_sprite.lane_tolerance)
		var mode := "stomp" if strike_number == 3 else ("knockdown" if strike_number == 2 else "lean")
		for e in targets:
			if apply_reaction_strike(e, mode, dir, strike_dmg, {
				"attack_id": aid,
				"wall": wall,
				"knockback": knockback if strike_number == 1 else 0.0,
				"lean_level": 0,
				"duration": 0.78 if strike_number == 2 else 0.34,
				"fall_duration": 0.16,
			}):
				struck.append(e)
	return struck

func is_mags_bonk_rain_active() -> bool:
	return mags_bonk_rain != null and mags_bonk_rain.is_active()

# Living enemies currently on screen (inside the camera view). The rain drops
# exactly one smaller BONK asteroid per on-screen enemy.
func bonk_rain_screen_rect() -> Rect2:
	var cam: Vector2 = $Camera.position
	return Rect2(cam - Vector2(480.0, 270.0), Vector2(960.0, 540.0))

# An enemy counts as on screen when any part of its sprite is visible in the
# camera view. Thugs walk in from the sides with their feet just past the edge
# (e.g. x 1040 or x -80 in Wave 1) while their bodies are already visible, and
# bottom entries rise into view from below, so testing the feet alone missed them.
func bonk_rain_enemy_on_screen(e: Sprite2D, view: Rect2) -> bool:
	if view.has_point(e.position):
		return true
	if e.texture == null:
		return false
	var local := e.get_rect()
	var body := Rect2(e.position + local.position * e.scale, local.size * e.scale)
	return view.intersects(body)

func get_bonk_rain_target_enemies(origin: Vector2 = feet) -> Array[Sprite2D]:
	var view := bonk_rain_screen_rect()
	var living: Array[Sprite2D] = []
	for e in enemies:
		if is_instance_valid(e) and bonk_rain_enemy_on_screen(e, view):
			living.append(e)
	living.sort_custom(func(a: Sprite2D, b: Sprite2D) -> bool:
		return a.position.distance_squared_to(origin) < b.position.distance_squared_to(origin)
	)
	return living

func get_bonk_rain_targets(origin: Vector2 = feet) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for e in get_bonk_rain_target_enemies(origin):
		out.append(e.position)
	return out

func cast_mags_bonk_rain(targets_override: Array[Vector2] = [], facing_override: int = 0) -> bool:
	if not is_mags() or bonk_charges <= 0 or is_mags_bonk_rain_active() or is_support_tossing():
		return false
	var targets: Array[Vector2] = get_bonk_rain_targets(feet)
	if targets.is_empty():
		return false
	mags_sprite.cancel_combo()
	mags_bonk_rain.set_charges(bonk_charges)
	var facing := facing_override if facing_override != 0 else player_facing()
	if not mags_bonk_rain.cast(targets, facing):
		return false
	bonk_charges = mags_bonk_rain.get_charges()
	_bonk_rain_cast_counter += 1
	_bonk_rain_cast_id = "p1_bonk_rain_%d" % _bonk_rain_cast_counter
	_bonk_rain_cast_damage[_bonk_rain_cast_id] = {}
	_bonk_rain_cast_hit[_bonk_rain_cast_id] = {}
	mags_bonk_rain.assign_enemies(get_bonk_rain_target_enemies(feet))
	return true

func create_coop_bonk_rain(slot: int, anchor: Node2D, sprite: Node = null) -> Node:
	if coop_bonk_rains.has(slot) and is_instance_valid(coop_bonk_rains[slot]):
		coop_bonk_rains[slot].cleanup()
		coop_bonk_rains[slot].queue_free()
	var ctrl = BonkRainFx.new()
	add_child(ctrl)
	ctrl.setup(anchor, sprite, self, depth_scale)
	ctrl.set_charges(MAX_BONKS)
	ctrl.set_meta("cast_id", "")
	ctrl.rock_impact.connect(func(point: Vector2, radius: float, rock_index: int, facing: int) -> void:
		_resolve_bonk_rain_impact(point, radius, rock_index, facing, str(ctrl.get_meta("cast_id", "coop_%d" % slot)))
	)
	coop_bonk_rains[slot] = ctrl
	return ctrl

func cast_coop_bonk_rain(slot: int, origin: Vector2, facing: int, targets_override: Array[Vector2] = []) -> bool:
	if not coop_bonk_rains.has(slot) or not is_instance_valid(coop_bonk_rains[slot]):
		return false
	var ctrl = coop_bonk_rains[slot]
	if ctrl.is_active() or ctrl.get_charges() <= 0:
		return false
	var targets: Array[Vector2] = get_bonk_rain_targets(origin)
	if targets.is_empty():
		return false
	if not ctrl.cast(targets, facing):
		return false
	_bonk_rain_cast_counter += 1
	var cid := "coop_%d_bonk_rain_%d" % [slot, _bonk_rain_cast_counter]
	ctrl.set_meta("cast_id", cid)
	_bonk_rain_cast_damage[cid] = {}
	_bonk_rain_cast_hit[cid] = {}
	ctrl.assign_enemies(get_bonk_rain_target_enemies(origin))
	return true

func _on_mags_bonk_rain_impact(point: Vector2, radius: float, rock_index: int, facing: int) -> void:
	_resolve_bonk_rain_impact(point, radius, rock_index, facing, _bonk_rain_cast_id)

func _resolve_bonk_rain_impact(point: Vector2, radius: float, rock_index: int, facing: int, cast_id: String) -> Array[Sprite2D]:
	var struck: Array[Sprite2D] = []
	var aid := next_attack_id("%s_rock_%d" % [cast_id, rock_index])
	var wall: float = STREET_MIN_X if facing < 0 else STREET_MAX_X
	if wave_active:
		wall = waves[wave_index].min_x if facing < 0 else waves[wave_index].max_x
	if not _bonk_rain_cast_damage.has(cast_id):
		_bonk_rain_cast_damage[cast_id] = {}
	var cast_dmg: Dictionary = _bonk_rain_cast_damage[cast_id]
	if not _bonk_rain_cast_hit.has(cast_id):
		_bonk_rain_cast_hit[cast_id] = {}
	var cast_hit: Dictionary = _bonk_rain_cast_hit[cast_id]
	for e in enemies.duplicate():
		if not is_instance_valid(e) or not enemies.has(e):
			continue
		if e.position.distance_to(point) > radius:
			continue
		if cast_hit.has(e.get_instance_id()):
			continue
		var rank: String = str(e.get_meta("rank", "normal"))
		var dmg := BONK_RAIN_DAMAGE
		if BOSS_BONK_CAPS.has(rank):
			var max_hp := float(e.get_meta("max_hp", e.get_meta("max_life", e.get_meta("life", 1))))
			var cap := maxi(1, floori(max_hp * float(BOSS_BONK_CAPS[rank])))
			var used := int(cast_dmg.get(e.get_instance_id(), 0))
			dmg = mini(dmg, maxi(0, cap - used))
			if dmg <= 0:
				continue
			cast_dmg[e.get_instance_id()] = used + dmg
		var rx: EnemyReaction = e.get("reaction") if "reaction" in e else null
		var can_kd := (rank != "boss") and (rx == null or rx.profile == null or rx.profile.knockdownable)
		var mode := "knockdown" if can_kd else "lean"
		var kd_dur := 0.35 if rank == "miniboss" else 0.78
		var fall_dur := 0.12 if rank == "miniboss" else 0.16
		if apply_reaction_strike(e, mode, facing, dmg, {
			"attack_id": aid,
			"wall": wall,
			"duration": kd_dur if mode == "knockdown" else 0.24,
			"fall_duration": fall_dur,
			"lean_level": 1,
			"allow_grounded": true,
		}):
			cast_hit[e.get_instance_id()] = true
			struck.append(e)
	return struck


# ---------------------------------------------------------------- E-Va NULL RIFT V2
func is_eva_null_rift_active() -> bool:
	return eva_null_rift != null and eva_null_rift.is_active()

# Same visible-on-screen targeting as BONK Rain / HOLY LIGHT.
func get_null_rift_target_enemies(origin: Vector2 = feet) -> Array[Sprite2D]:
	return get_bonk_rain_target_enemies(origin)

func _connect_null_rift(ctrl, cast_key: Callable) -> void:
	ctrl.target_held.connect(func(target: Node) -> void:
		_resolve_null_rift_held(target, ctrl, cast_key.call())
	)
	ctrl.target_pulse.connect(func(target: Node, dmg: int, tick_index: int, facing: int) -> void:
		_resolve_null_rift_pulse(target, dmg, tick_index, facing, ctrl, cast_key.call())
	)
	ctrl.target_freed.connect(func(target: Node) -> void:
		_resolve_null_rift_freed(target, ctrl)
	)
	ctrl.removed_sink.connect(func(target: Node) -> void:
		_finish_null_rift_sink(target)
	)
	ctrl.cast_finished.connect(func() -> void:
		_finish_null_rift_cast(ctrl)
	)

func cast_eva_null_rift(facing_override: int = 0) -> bool:
	if not is_eva() or bonk_charges <= 0 or is_eva_null_rift_active() or is_support_tossing():
		return false
	var targets: Array = get_null_rift_target_enemies(feet)
	if targets.is_empty():
		return false
	eva_sprite.cancel_combo()
	eva_null_rift.set_charges(bonk_charges)
	var facing := facing_override if facing_override != 0 else player_facing()
	if not eva_null_rift.cast(targets, facing):
		return false
	bonk_charges = eva_null_rift.get_charges()
	_null_rift_cast_counter += 1
	eva_null_rift.set_meta("cast_no", _null_rift_cast_counter)
	return true

func create_coop_null_rift(slot: int, anchor: Node2D, sprite: Node = null) -> Node:
	if coop_null_rifts.has(slot) and is_instance_valid(coop_null_rifts[slot]):
		coop_null_rifts[slot].cleanup()
		coop_null_rifts[slot].queue_free()
	var ctrl = NullRiftFx.new()
	add_child(ctrl)
	ctrl.setup(anchor, sprite, self, depth_scale)
	ctrl.set_charges(MAX_BONKS)
	ctrl.set_meta("cast_no", 0)
	_connect_null_rift(ctrl, func() -> String: return "coop_%d_null_rift" % slot)
	coop_null_rifts[slot] = ctrl
	return ctrl

func cast_coop_null_rift(slot: int, origin: Vector2, facing: int) -> bool:
	if not coop_null_rifts.has(slot) or not is_instance_valid(coop_null_rifts[slot]):
		return false
	var ctrl = coop_null_rifts[slot]
	if ctrl.is_active() or ctrl.get_charges() <= 0:
		return false
	var targets: Array = get_null_rift_target_enemies(origin)
	if targets.is_empty():
		return false
	if not ctrl.cast(targets, facing):
		return false
	_null_rift_cast_counter += 1
	ctrl.set_meta("cast_no", _null_rift_cast_counter)
	return true

func _null_rift_source(ctrl) -> String:
	return "null_rift_%d" % int(ctrl.get_meta("cast_no", 0))

func _resolve_null_rift_held(target: Node, ctrl, _key: String) -> void:
	if not is_instance_valid(target) or not enemies.has(target):
		return
	if target.has_method("apply_rift_hold"):
		target.apply_rift_hold(_null_rift_source(ctrl))

func _rift_is_held_by_any(e: Node) -> bool:
	return e.has_method("is_rift_held") and e.is_rift_held()

func _resolve_null_rift_pulse(target: Node, amount: int, tick_index: int, facing: int, ctrl, key: String) -> bool:
	if not is_instance_valid(target) or not enemies.has(target):
		return false
	var e := target as Sprite2D
	if e == null:
		return false
	var rank: String = str(e.get_meta("rank", "normal"))
	var dmg := maxi(1, amount)
	if BOSS_BONK_CAPS.has(rank):
		# Boss / miniboss resistance: per-cast damage cap, same as BONK Rain / HOLY LIGHT.
		var cast_dmg: Dictionary = ctrl.get_meta("cast_damage", {})
		var max_hp := float(e.get_meta("max_hp", e.get_meta("max_life", e.get_meta("life", 1))))
		var cap := maxi(1, floori(max_hp * float(BOSS_BONK_CAPS[rank])))
		var used := int(cast_dmg.get(e.get_instance_id(), 0))
		dmg = mini(dmg, maxi(0, cap - used))
		if dmg <= 0:
			return false
		cast_dmg[e.get_instance_id()] = used + dmg
		ctrl.set_meta("cast_damage", cast_dmg)
	var aid := next_attack_id("%s_%d_tick_%d" % [key, int(ctrl.get_meta("cast_no", 0)), tick_index])
	var lean_lvl := (tick_index - 1) % 2
	# EnemyReaction template: lean + hit flash while held (KO hands off to the sink).
	var applied := apply_reaction_strike(e, "lean", facing, dmg, {
		"attack_id": aid,
		"duration": 0.24,
		"lean_level": lean_lvl,
		"allow_grounded": true,
	})
	# Hit flash on every rift damage tick while the enemy is still held (a KO
	# hands off to the portal sink instead).
	if enemies.has(e) and is_instance_valid(e) and e.reaction != null:
		e.reaction.flash_timer = maxf(e.reaction.flash_timer, 0.16)
	return applied

func _resolve_null_rift_freed(target: Node, ctrl) -> void:
	if not is_instance_valid(target):
		return
	if target.has_method("release_rift_hold"):
		target.release_rift_hold(_null_rift_source(ctrl))

# hit_enemy hook: a held enemy that reaches 0 HP falls into its portal instead of
# playing the standard death. Returns true when the enemy was consumed.
func null_rift_try_swallow(e: Sprite2D) -> bool:
	var eid := e.get_instance_id()
	if _rift_sinking.has(eid):
		return true
	if not _rift_is_held_by_any(e):
		return false
	var owner_ctrl = null
	for ctrl in _all_null_rifts():
		if ctrl.is_active() and not ctrl.skill.slot_for(e).is_empty() and ctrl.skill.slot_for(e).held:
			owner_ctrl = ctrl
			break
	if owner_ctrl == null:
		return false
	if e.has_method("clear_all_rift_holds"):
		e.clear_all_rift_holds()
	if e.has_method("clear_all_freezes"):
		e.clear_all_freezes()
	if e.has_method("clear_all_legion_grabs"):
		e.clear_all_legion_grabs()
	if "down" in e:
		e.down = true
	if "punch_time" in e:
		e.punch_time = -1.0
	if "reaction" in e and e.reaction != null:
		e.reaction.reset(false)
	e.set_meta("rift_consumed", true)
	owner_ctrl.begin_fall(e)
	_rift_sinking[eid] = {"enemy": e, "ctrl": owner_ctrl}
	return true

func _all_null_rifts() -> Array:
	var out: Array = [eva_null_rift]
	for slot in coop_null_rifts:
		out.append(coop_null_rifts[slot])
	return out

# Sink finished: remove the consumed enemy once (kill credit was given at swallow).
func _finish_null_rift_sink(target: Node) -> void:
	if not is_instance_valid(target):
		return
	var eid := target.get_instance_id()
	if not _rift_sinking.has(eid):
		return
	_rift_sinking.erase(eid)
	corpses.erase(target)
	enemies.erase(target)
	target.queue_free()

# Cast ended or was cancelled: release holds from this cast and clean up any
# sinking enemies whose sink did not finish (never leave a consumed enemy behind).
func _finish_null_rift_cast(ctrl) -> void:
	for s in ctrl.skill.slots:
		pass
	for eid in _rift_sinking.keys():
		var rec: Dictionary = _rift_sinking[eid]
		if rec.ctrl == ctrl:
			_finish_null_rift_sink(rec.enemy)
	ctrl.set_meta("cast_damage", {})

func pin_null_rift_holds() -> void:
	for ctrl in _all_null_rifts():
		if is_instance_valid(ctrl) and ctrl.is_active():
			ctrl.pin_held()


# ---------------------------------------------------------------- Dark Kyubi LISANDRO LEGION V2
func is_kyubi_legion_active() -> bool:
	return kyubi_legion != null and kyubi_legion.is_active()

# Same visible-on-screen targeting as BONK Rain / HOLY LIGHT / NULL RIFT.
func get_kyubi_legion_target_enemies(origin: Vector2 = feet) -> Array[Sprite2D]:
	return get_bonk_rain_target_enemies(origin)

func _connect_kyubi_legion(ctrl, cast_key: Callable) -> void:
	ctrl.target_latched.connect(func(target: Node) -> void:
		_resolve_legion_latched(target, ctrl)
	)
	ctrl.target_unlatched.connect(func(target: Node) -> void:
		_resolve_legion_unlatched(target, ctrl)
	)
	ctrl.blast_triggered.connect(func(center: Vector2, radius: float, dmg: int, facing: int, mascot: Dictionary) -> void:
		_resolve_legion_blast(center, radius, dmg, facing, mascot, ctrl, cast_key.call())
	)
	ctrl.cast_finished.connect(func() -> void:
		_finish_legion_cast(ctrl)
	)

func cast_kyubi_legion(facing_override: int = 0) -> bool:
	if not is_kyubi() or bonk_charges <= 0 or is_kyubi_legion_active() or is_support_tossing():
		return false
	var targets: Array = get_kyubi_legion_target_enemies(feet)
	if targets.is_empty():
		return false
	kyubi_sprite.cancel_combo()
	kyubi_legion.set_charges(bonk_charges)
	var facing := facing_override if facing_override != 0 else player_facing()
	if not kyubi_legion.cast(targets, facing):
		return false
	bonk_charges = kyubi_legion.get_charges()
	_kyubi_legion_cast_counter += 1
	kyubi_legion.set_meta("cast_no", _kyubi_legion_cast_counter)
	kyubi_legion.set_meta("cast_damage", {})
	return true

func create_coop_kyubi_legion(slot: int, anchor: Node2D, sprite: Node = null) -> Node:
	if coop_kyubi_legions.has(slot) and is_instance_valid(coop_kyubi_legions[slot]):
		coop_kyubi_legions[slot].cleanup()
		coop_kyubi_legions[slot].queue_free()
	var ctrl = KyubiLegionFx.new()
	add_child(ctrl)
	ctrl.setup(anchor, sprite, self, depth_scale)
	ctrl.set_charges(MAX_BONKS)
	ctrl.set_meta("cast_no", 0)
	ctrl.set_meta("cast_damage", {})
	_connect_kyubi_legion(ctrl, func() -> String: return "coop_%d_legion" % slot)
	coop_kyubi_legions[slot] = ctrl
	return ctrl

func cast_coop_kyubi_legion(slot: int, origin: Vector2, facing: int) -> bool:
	if not coop_kyubi_legions.has(slot) or not is_instance_valid(coop_kyubi_legions[slot]):
		return false
	var ctrl = coop_kyubi_legions[slot]
	if ctrl.is_active() or ctrl.get_charges() <= 0:
		return false
	var targets: Array = get_kyubi_legion_target_enemies(origin)
	if targets.is_empty():
		return false
	if not ctrl.cast(targets, facing):
		return false
	_kyubi_legion_cast_counter += 1
	ctrl.set_meta("cast_no", _kyubi_legion_cast_counter)
	ctrl.set_meta("cast_damage", {})
	return true

func _legion_source(ctrl) -> String:
	return "legion_%d" % int(ctrl.get_meta("cast_no", 0))

func _resolve_legion_latched(target: Node, ctrl) -> void:
	if not is_instance_valid(target) or not enemies.has(target):
		return
	if target.has_method("apply_legion_grab"):
		target.apply_legion_grab(_legion_source(ctrl))

func _resolve_legion_unlatched(target: Node, ctrl) -> void:
	if not is_instance_valid(target):
		return
	if target.has_method("release_legion_grab"):
		target.release_legion_grab(_legion_source(ctrl))

func _resolve_legion_blast(center: Vector2, radius: float, amount: int, facing: int, mascot: Dictionary, ctrl, key: String) -> Array[Sprite2D]:
	var struck: Array[Sprite2D] = []
	var cast_no := int(ctrl.get_meta("cast_no", 0))
	var cast_origin: Vector2 = ctrl.skill.cast_origin if ctrl != null and ctrl.skill != null else feet
	for e in enemies.duplicate():
		if not is_instance_valid(e) or not enemies.has(e):
			continue
		if "down" in e and bool(e.down):
			continue
		if e.position.distance_to(center) > radius:
			continue
		var rank: String = str(e.get_meta("rank", "normal"))
		var dmg := maxi(1, amount)
		if BOSS_BONK_CAPS.has(rank):
			var cast_dmg: Dictionary = ctrl.get_meta("cast_damage", {})
			var max_hp := float(e.get_meta("max_hp", e.get_meta("max_life", e.get_meta("life", 1))))
			var cap := maxi(1, floori(max_hp * float(BOSS_BONK_CAPS[rank])))
			var used := int(cast_dmg.get(e.get_instance_id(), 0))
			dmg = mini(dmg, maxi(0, cap - used))
			if dmg <= 0:
				continue
			cast_dmg[e.get_instance_id()] = used + dmg
			ctrl.set_meta("cast_damage", cast_dmg)
		var push_dir := (1 if e.position.x >= cast_origin.x else -1) if absf(e.position.x - cast_origin.x) >= 1.0 else facing
		var aid := next_attack_id("%s_%d_g%d_j%d" % [key, cast_no, int(mascot.get("group", 0)), int(mascot.get("j", 0))])
		var rx: EnemyReaction = e.get("reaction") if "reaction" in e else null
		var can_launch := (rank != "boss") and (rx == null or rx.profile == null or rx.profile.launchable)
		var is_frozen_now: bool = e.has_method("is_frozen") and e.is_frozen()
		var is_rift_now: bool = e.has_method("is_rift_held") and e.is_rift_held()
		if is_frozen_now or is_rift_now or not can_launch:
			if apply_reaction_strike(e, "lean", push_dir, dmg, {
				"attack_id": aid,
				"duration": 0.24,
				"lean_level": 1,
				"allow_grounded": true,
			}):
				if enemies.has(e) and is_instance_valid(e) and rx != null:
					rx.flash_timer = maxf(rx.flash_timer, 0.16)
				struck.append(e)
		elif rx != null and (rx.is_airborne() or rx.is_grounded()):
			# Already launched/grounded by an earlier simultaneous or staggered blast:
			# still apply overlapping splash damage & flash without restarting the arc.
			var ko := hit_enemy(e, dmg, false)
			rx.flash_timer = maxf(rx.flash_timer, 0.16)
			if ko:
				e.down = true
				if rx.is_airborne():
					rx.defeated = true
				else:
					rx.start_defeated(true, push_dir)
			struck.append(e)
		else:
			if e.has_method("release_legion_grab"):
				e.release_legion_grab(_legion_source(ctrl))
			if apply_reaction_strike(e, "launch", push_dir, dmg, {
				"attack_id": aid,
				"allow_grounded": true,
			}):
				if is_instance_valid(e) and rx != null:
					rx.flash_timer = maxf(rx.flash_timer, 0.16)
				struck.append(e)
	return struck

func _finish_legion_cast(ctrl) -> void:
	var src := _legion_source(ctrl)
	for e in enemies:
		if is_instance_valid(e) and e.has_method("release_legion_grab"):
			e.release_legion_grab(src)
	ctrl.set_meta("cast_damage", {})

func is_bowman_holy_light_active() -> bool:
	return bowman_holy_light != null and bowman_holy_light.is_active()

func get_holy_light_target_enemies(origin: Vector2 = feet) -> Array[Sprite2D]:
	return get_bonk_rain_target_enemies(origin)

func cast_bowman_holy_light(targets_override: Array = [], facing_override: int = 0) -> bool:
	if not is_bowman() or bonk_charges <= 0 or is_bowman_holy_light_active() or is_support_tossing():
		return false
	var targets: Array = targets_override if not targets_override.is_empty() else get_holy_light_target_enemies(feet)
	if targets.is_empty():
		return false
	bowman_sprite.cancel_combo()
	bowman_holy_light.set_charges(bonk_charges)
	var facing := facing_override if facing_override != 0 else player_facing()
	if not bowman_holy_light.cast(targets, facing):
		return false
	bonk_charges = bowman_holy_light.get_charges()
	_holy_light_cast_counter += 1
	_holy_light_cast_id = "p1_holy_light_%d" % _holy_light_cast_counter
	_holy_light_cast_damage[_holy_light_cast_id] = {}
	return true

func create_coop_holy_light(slot: int, anchor: Node2D, sprite: Node = null) -> Node:
	if coop_holy_lights.has(slot) and is_instance_valid(coop_holy_lights[slot]):
		coop_holy_lights[slot].cleanup()
		coop_holy_lights[slot].queue_free()
	var ctrl = HolyLightFx.new()
	add_child(ctrl)
	ctrl.setup(anchor, sprite, self, depth_scale)
	ctrl.set_charges(MAX_BONKS)
	ctrl.set_meta("cast_id", "")
	ctrl.target_frozen.connect(func(target: Node, _facing: int) -> void:
		_resolve_holy_light_frozen(target, str(ctrl.get_meta("cast_id", "coop_hl_%d" % slot)))
	)
	ctrl.target_burn.connect(func(target: Node, dmg: int, tick_index: int, facing: int) -> void:
		_resolve_holy_light_burn(target, dmg, tick_index, facing, str(ctrl.get_meta("cast_id", "coop_hl_%d" % slot)))
	)
	ctrl.target_released.connect(func(target: Node) -> void:
		_resolve_holy_light_released(target, str(ctrl.get_meta("cast_id", "coop_hl_%d" % slot)))
	)
	coop_holy_lights[slot] = ctrl
	return ctrl

func cast_coop_holy_light(slot: int, origin: Vector2, facing: int, targets_override: Array = []) -> bool:
	if not coop_holy_lights.has(slot) or not is_instance_valid(coop_holy_lights[slot]):
		return false
	var ctrl = coop_holy_lights[slot]
	if ctrl.is_active() or ctrl.get_charges() <= 0:
		return false
	var targets: Array = targets_override if not targets_override.is_empty() else get_holy_light_target_enemies(origin)
	if targets.is_empty():
		return false
	if not ctrl.cast(targets, facing):
		return false
	_holy_light_cast_counter += 1
	var cid := "coop_%d_holy_light_%d" % [slot, _holy_light_cast_counter]
	ctrl.set_meta("cast_id", cid)
	_holy_light_cast_damage[cid] = {}
	return true

func _on_bowman_holy_light_frozen(target: Node, _facing: int) -> void:
	_resolve_holy_light_frozen(target, _holy_light_cast_id)

func _on_bowman_holy_light_burn(target: Node, dmg: int, tick_index: int, facing: int) -> void:
	_resolve_holy_light_burn(target, dmg, tick_index, facing, _holy_light_cast_id)

func _on_bowman_holy_light_released(target: Node) -> void:
	_resolve_holy_light_released(target, _holy_light_cast_id)

func _resolve_holy_light_frozen(target: Node, cast_id: String) -> void:
	if not is_instance_valid(target) or not enemies.has(target):
		return
	if not target.has_method("apply_freeze"):
		return
	var rank: String = str(target.get_meta("rank", "normal"))
	var dur := HOLY_LIGHT_FREEZE_DURATION
	if rank == "boss":
		dur = HOLY_LIGHT_BOSS_FREEZE
	elif rank == "miniboss":
		dur = HOLY_LIGHT_MINIBOSS_FREEZE
	target.apply_freeze(cast_id, dur)

func _resolve_holy_light_burn(target: Node, amount: int, tick_index: int, facing: int, cast_id: String) -> bool:
	if not is_instance_valid(target) or not enemies.has(target):
		return false
	var e := target as Sprite2D
	if e == null:
		return false
	if not _holy_light_cast_damage.has(cast_id):
		_holy_light_cast_damage[cast_id] = {}
	var cast_dmg: Dictionary = _holy_light_cast_damage[cast_id]
	var rank: String = str(e.get_meta("rank", "normal"))
	var dmg := maxi(1, amount)
	if BOSS_BONK_CAPS.has(rank):
		var max_hp := float(e.get_meta("max_hp", e.get_meta("max_life", e.get_meta("life", 1))))
		var cap := maxi(1, floori(max_hp * float(BOSS_BONK_CAPS[rank])))
		var used := int(cast_dmg.get(e.get_instance_id(), 0))
		dmg = mini(dmg, maxi(0, cap - used))
		if dmg <= 0:
			return false
		cast_dmg[e.get_instance_id()] = used + dmg
	var aid := next_attack_id("%s_burn_%d" % [cast_id, tick_index])
	var lean_lvl := (tick_index - 1) % 2
	var rx: EnemyReaction = e.get("reaction") if "reaction" in e else null
	if rx != null and rx.can_accept_standing_hit():
		return apply_reaction_strike(e, "lean", facing, dmg, {
			"attack_id": aid,
			"duration": 0.24,
			"lean_level": lean_lvl,
			"allow_grounded": true,
		})
	var ko := hit_enemy(e, dmg, false)
	if ko:
		if rx != null:
			rx.mark_attack_applied(aid)
			if rx.is_airborne():
				rx.defeated = true
			else:
				rx.start_defeated(rx.is_grounded(), facing)
		elif e.has_method("begin_knockdown"):
			e.begin_knockdown(false)
	elif e.has_method("apply_frozen_damage_reaction"):
		e.apply_frozen_damage_reaction(facing, lean_lvl, 0.24, aid)
	return true

func _resolve_holy_light_released(target: Node, cast_id: String) -> void:
	if not is_instance_valid(target):
		return
	if target.has_method("release_freeze"):
		target.release_freeze(cast_id)

func bonk_burst(push_min: float, push_max: float) -> void:
	for e in enemies.duplicate():
		var gap: Vector2 = e.position - feet
		if absf(gap.x) > 150.0 or absf(gap.y) > 88.0:
			continue
		var side := 1 if gap.x >= 0.0 else -1
		if hit_enemy(e, damage.bonk):
			continue
		e.position.x = clampf(e.position.x + side * 48.0, push_min, push_max)
		e.stagger(0.34)


# Mid range: two character spaces. Enter2Credits' guard pose is 75 px wide
# in the source art, so each contact reaches 2 x 75 = 150 px from the feet
# pivot, scaled with depth like the sprites. The Silver art is shortened to
# the same 150 px, so the disc, slash trail and slam burst end at the hit range.
const CHARACTER_WIDTH := 75.0
const YOYO_SPACES := 2.0
const YOYO_REACH := CHARACTER_WIDTH * YOYO_SPACES
const REACH := [YOYO_REACH, YOYO_REACH, YOYO_REACH]
# The sweep covers a broader strip than the straight shot.
const DEPTH := [30.0, 46.0, 34.0]
const PUSH := [14.0, 18.0, 52.0]
const STAGGER := [0.23, 0.27, 0.38]

func silver_hit(stage: int) -> void:
	var facing := -1 if hero.flip_h else 1
	var reach: float = REACH[stage] * depth_scale(feet.y)
	var wall: float = 54.0 if facing < 0 else 2186.0
	if wave_active:
		wall = waves[wave_index].min_x if facing < 0 else waves[wave_index].max_x
	for e in enemies.duplicate():
		if "reaction" in e and e.reaction != null and not e.reaction.can_accept_standing_hit():
			continue
		var gap: Vector2 = e.position - feet
		var ahead := gap.x * facing
		if ahead < 0.0 or ahead > reach or absf(gap.y) >= DEPTH[stage]:
			continue
		if hit_enemy(e, damage.yoyo):
			continue
		# A still-entering thug outside the wall must not teleport inward.
		var space := maxf(0.0, (wall - e.position.x) * facing)
		e.position.x += facing * minf(PUSH[stage], space)
		e.stagger(STAGGER[stage])

func mags_hit(strike_number: int, attack_id: Variant = null) -> void:
	actor.position = feet.round()
	apply_depth_scale(actor, feet.y)
	mags_sprite.flip_h = hero.flip_h
	var facing := -1 if mags_sprite.flip_h else 1
	var wall: float = STREET_MIN_X if facing < 0 else STREET_MAX_X
	if wave_active:
		wall = waves[wave_index].min_x if facing < 0 else waves[wave_index].max_x
	var strike_dmg: int = mags_sprite.get_strike_damage(strike_number, damage.yoyo)
	var knockback: float = mags_sprite.get_strike_knockback(strike_number)
	var stagger_time: float = maxf(mags_sprite.get_strike_stagger(strike_number), 0.34)
	var aid: Variant = attack_id if attack_id != null else next_attack_id("mags_%d" % strike_number)
	var targets := mags_sprite.targets_in_reach(enemies)
	var mode := "launch" if strike_number == 3 else "lean"
	for e in targets:
		apply_reaction_strike(e, mode, facing, strike_dmg, {
			"attack_id": aid,
			"wall": wall,
			"knockback": knockback if strike_number < 3 else 0.0,
			"lean_level": clampi(strike_number - 1, 0, 1),
			"duration": stagger_time,
		})

func comet_hit(strike_number: int, attack_id: Variant = null) -> void:
	actor.position = feet.round()
	apply_depth_scale(actor, feet.y)
	comet_sprite.flip_h = hero.flip_h
	var facing := -1 if comet_sprite.flip_h else 1
	var wall: float = STREET_MIN_X if facing < 0 else STREET_MAX_X
	if wave_active:
		wall = waves[wave_index].min_x if facing < 0 else waves[wave_index].max_x
	var strike_dmg: int = comet_sprite.get_strike_damage(strike_number, damage.yoyo)
	var knockback: float = comet_sprite.get_strike_knockback(strike_number)
	var aid: Variant = attack_id if attack_id != null else next_attack_id("comet_%d" % strike_number)
	var targets := comet_sprite.targets_in_reach(enemies)
	var mode := "stomp" if strike_number == 3 else ("knockdown" if strike_number == 2 else "lean")
	for e in targets:
		apply_reaction_strike(e, mode, facing, strike_dmg, {
			"attack_id": aid,
			"wall": wall,
			"knockback": knockback if strike_number == 1 else 0.0,
			"lean_level": 0,
			"duration": 0.78 if strike_number == 2 else 0.34,
			"fall_duration": 0.16,
		})

func eva_hit(strike_number: int) -> void:
	actor.position = feet.round()
	apply_depth_scale(actor, feet.y)
	eva_sprite.flip_h = hero.flip_h
	var facing := -1 if eva_sprite.flip_h else 1
	var wall: float = STREET_MIN_X if facing < 0 else STREET_MAX_X
	if wave_active:
		wall = waves[wave_index].min_x if facing < 0 else waves[wave_index].max_x
	var strike_dmg: int = eva_sprite.get_strike_damage(strike_number, damage.yoyo)
	var knockback: float = eva_sprite.get_strike_knockback(strike_number)
	var stagger_time: float = eva_sprite.get_strike_stagger(strike_number)
	var targets := eva_sprite.targets_in_reach(enemies)
	var hit_this_strike: Array = []
	for e in targets:
		if hit_this_strike.has(e) or not is_instance_valid(e):
			continue
		hit_this_strike.append(e)
		if hit_enemy(e, strike_dmg):
			continue
		var space := maxf(0.0, (wall - e.position.x) * facing)
		e.position.x += facing * minf(knockback, space)
		e.stagger(stagger_time)

func kyubi_strike(stage_number: int, reach: float) -> void:
	actor.position = feet.round()
	apply_depth_scale(actor, feet.y)
	kyubi_sprite.flip_h = hero.flip_h
	var strike_dmg: int = kyubi_sprite.get_strike_damage(stage_number, damage.yoyo)
	var knockback: float = kyubi_sprite.get_strike_knockback(stage_number)
	var stagger_time: float = kyubi_sprite.get_strike_stagger(stage_number)
	var reach_sq := reach * reach
	for e in enemies.duplicate():
		if not is_instance_valid(e) or kyubi_struck.has(e.get_instance_id()):
			continue
		var diff: Vector2 = e.position - feet
		if diff.length_squared() > reach_sq:
			continue
		kyubi_struck[e.get_instance_id()] = true
		if hit_enemy(e, strike_dmg):
			continue
		var push_dir := diff.normalized() if diff.length_squared() > 0.0001 else Vector2(-1.0 if kyubi_sprite.flip_h else 1.0, 0.0)
		var pushed: Vector2 = e.position + push_dir * knockback
		if e.get_meta("entered"):
			var bounds := wave_bounds()
			pushed.x = clampf(pushed.x, bounds.x, bounds.y)
			pushed.y = clampf(pushed.y, STREET_TOP_Y, STREET_BOTTOM_Y)
		else:
			pushed.y = clampf(pushed.y, STREET_TOP_Y, STREET_BOTTOM_Y)
		e.position = pushed
		e.stagger(stagger_time)

func clear_daggers() -> void:
	for d in daggers:
		var node: Node = d.get("node")
		if is_instance_valid(node):
			node.queue_free()
	daggers.clear()

func bowman_fire(strike_number: int) -> void:
	actor.position = feet.round()
	apply_depth_scale(actor, feet.y)
	bowman_sprite.flip_h = hero.flip_h
	var facing := -1 if bowman_sprite.flip_h else 1
	var depth_s := depth_scale(feet.y)
	var volley := bowman_sprite.build_volley(strike_number, feet, facing, depth_s)
	for spec in volley:
		var spr := Sprite2D.new()
		spr.texture = bowman_sprite.DAGGER_TEXTURE
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.flip_h = facing < 0
		spr.offset = Vector2(0.0, float(spec["visual_y"]))
		var vel: Vector2 = spec["vel"]
		spr.rotation = atan2(vel.y * 0.45, absf(vel.x)) * facing
		var pos: Vector2 = spec["pos"]
		spr.position = pos.round()
		apply_depth_scale(spr, pos.y)
		$Actors.add_child(spr)
		daggers.append({
			"node": spr,
			"pos": pos,
			"vel": vel,
			"facing": facing,
			"traveled": 0.0,
			"max_range": float(spec["max_range"]),
			"damage": int(spec["damage"]),
			"knockback": float(spec["knockback"]),
			"stagger": float(spec["stagger"]),
			"hit_radius": float(spec["hit_radius"]),
			"lane_tolerance": float(spec["lane_tolerance"]),
			"wing": String(spec["wing"]),
		})

func step_daggers(dt: float) -> void:
	if daggers.is_empty():
		return
	var bounds := wave_bounds()
	var min_x := bounds.x - 48.0
	var max_x := bounds.y + 48.0
	var wall_left: float = waves[wave_index].min_x if wave_active else STREET_MIN_X
	var wall_right: float = waves[wave_index].max_x if wave_active else STREET_MAX_X
	var remaining: Array[Dictionary] = []
	for d in daggers:
		var node: Sprite2D = d["node"]
		var prev_pos: Vector2 = d["pos"]
		var vel: Vector2 = d["vel"]
		var facing: int = d["facing"]
		var next_pos := prev_pos + vel * dt
		var traveled: float = float(d["traveled"]) + absf(vel.x) * dt
		var hit_radius: float = float(d["hit_radius"])
		var lane_tol: float = float(d["lane_tolerance"])
		var seg_min_x := minf(prev_pos.x, next_pos.x) - hit_radius
		var seg_max_x := maxf(prev_pos.x, next_pos.x) + hit_radius
		var dx := next_pos.x - prev_pos.x

		# Non-piercing: find the closest enemy along this dagger's forward segment and stop on impact.
		var hit_target: Node2D = null
		var best_dist := INF
		for e in enemies:
			if not is_instance_valid(e):
				continue
			if e.position.x < seg_min_x or e.position.x > seg_max_x:
				continue
			var forward_from_prev := (e.position.x - prev_pos.x) * facing
			if forward_from_prev < -hit_radius:
				continue
			var t := clampf((e.position.x - prev_pos.x) / dx, 0.0, 1.0) if absf(dx) > 0.0001 else 0.0
			var sample_y := lerpf(prev_pos.y, next_pos.y, t)
			if absf(e.position.y - sample_y) > lane_tol:
				continue
			var dist := forward_from_prev
			if dist < best_dist:
				best_dist = dist
				hit_target = e

		if hit_target != null:
			var dmg: int = int(d["damage"])
			var kb: float = float(d["knockback"])
			var stag: float = float(d["stagger"])
			var wall := wall_left if facing < 0 else wall_right
			if not hit_enemy(hit_target, dmg):
				var space := maxf(0.0, (wall - hit_target.position.x) * facing)
				hit_target.position.x += facing * minf(kb, space)
				hit_target.stagger(stag)
			if is_instance_valid(node):
				node.queue_free()
			continue

		if traveled >= float(d["max_range"]) or next_pos.x < min_x or next_pos.x > max_x or next_pos.y < STREET_TOP_Y - 24.0 or next_pos.y > STREET_BOTTOM_Y + 24.0:
			if is_instance_valid(node):
				node.queue_free()
			continue

		d["pos"] = next_pos
		d["traveled"] = traveled
		if is_instance_valid(node):
			node.position = next_pos.round()
			apply_depth_scale(node, next_pos.y)
		remaining.append(d)
	daggers = remaining

func fight(dt: float, attack: bool, special_press: bool = false) -> void:
	hurt -= dt
	if not is_mags_bonk_rain_active():
		mags_sprite.flip_h = hero.flip_h
	comet_sprite.flip_h = hero.flip_h
	bowman_sprite.flip_h = hero.flip_h
	if not is_eva_null_rift_active():
		eva_sprite.flip_h = hero.flip_h
	if not is_kyubi_legion_active():
		kyubi_sprite.flip_h = hero.flip_h
	if is_support_tossing():
		attack = false
		special_press = false
		yo_taps = 0
		bonk_tapped = false
	if is_mags():
		var pressed := bonk_tapped or (special_press and not bonk_held)
		bonk_held = special_press
		bonk_tapped = false
		if not special_press:
			bonk_rain_pending = false
		if pressed and bonk_charges > 0 and not is_mags_bonk_rain_active() and not is_support_tossing() and not enemies.is_empty() and wave_index < waves.size():
			if not cast_mags_bonk_rain() and special_press and get_bonk_rain_targets(feet).is_empty():
				# Pressed while every enemy was still off screen: remember it while held.
				bonk_rain_pending = true
		elif bonk_rain_pending and special_press and bonk_ready:
			if cast_mags_bonk_rain():
				bonk_rain_pending = false
		mags_bonk_rain.step(dt)
		if not is_mags_bonk_rain_active():
			mags_sprite.step_combo(dt, attack, yo_taps)
			mags_sprite.step_walk(dt, step.length() > 0.001, step.length())
		yo_taps = 0
		mags_sprite.modulate = Color.SALMON if hurt > 0.64 and not is_mags_bonk_rain_active() else Color.WHITE
	elif is_comet():
		bonk_held = special_press
		bonk_tapped = false
		comet_sprite.step_combo(dt, attack, yo_taps)
		yo_taps = 0
		comet_sprite.step_walk(dt, step.length() > 0.001, step.length())
		comet_sprite.modulate = Color.SALMON if hurt > 0.64 else Color.WHITE
	elif is_bowman():
		var pressed := bonk_tapped or (special_press and not bonk_held)
		bonk_held = special_press
		bonk_tapped = false
		if not special_press:
			holy_light_pending = false
		if pressed and bonk_charges > 0 and not is_bowman_holy_light_active() and not is_support_tossing() and not enemies.is_empty() and wave_index < waves.size():
			if not cast_bowman_holy_light() and special_press and get_holy_light_target_enemies(feet).is_empty():
				holy_light_pending = true
		elif holy_light_pending and special_press and bonk_ready:
			if cast_bowman_holy_light():
				holy_light_pending = false
		bowman_holy_light.step(dt)
		if not is_bowman_holy_light_active():
			bowman_sprite.step_combo(dt, attack, yo_taps)
			bowman_sprite.step_walk(dt, step.length() > 0.001, step.length())
		yo_taps = 0
		bowman_sprite.modulate = Color.SALMON if hurt > 0.64 and not is_bowman_holy_light_active() else Color.WHITE
	elif is_eva():
		var pressed := bonk_tapped or (special_press and not bonk_held)
		bonk_held = special_press
		bonk_tapped = false
		if not special_press:
			null_rift_pending = false
		if pressed and bonk_charges > 0 and not is_eva_null_rift_active() and not is_support_tossing() and not enemies.is_empty() and wave_index < waves.size():
			if not cast_eva_null_rift() and special_press and get_null_rift_target_enemies(feet).is_empty():
				null_rift_pending = true
		elif null_rift_pending and special_press and bonk_ready:
			if cast_eva_null_rift():
				null_rift_pending = false
		eva_null_rift.step(dt)
		if not is_eva_null_rift_active():
			eva_sprite.step_combo(dt, attack, yo_taps)
			eva_sprite.step_walk(dt, step.length() > 0.001)
		yo_taps = 0
		eva_sprite.modulate = Color.SALMON if hurt > 0.64 and not is_eva_null_rift_active() else Color.WHITE
	elif is_kyubi():
		var pressed := bonk_tapped or (special_press and not bonk_held)
		bonk_held = special_press
		bonk_tapped = false
		if not special_press:
			kyubi_legion_pending = false
		if pressed and bonk_charges > 0 and not is_kyubi_legion_active() and not is_support_tossing() and not enemies.is_empty() and wave_index < waves.size():
			if not cast_kyubi_legion() and special_press and get_kyubi_legion_target_enemies(feet).is_empty():
				kyubi_legion_pending = true
		elif kyubi_legion_pending and special_press and bonk_ready:
			if cast_kyubi_legion():
				kyubi_legion_pending = false
		kyubi_legion.step(dt)
		if not is_kyubi_legion_active():
			kyubi_sprite.step_combo(dt, attack, yo_taps)
			kyubi_sprite.step_walk(dt, step.length() > 0.001)
		yo_taps = 0
		kyubi_sprite.step_beasts(dt)
		kyubi_sprite.modulate = Color.SALMON if hurt > 0.64 and not is_kyubi_legion_active() else Color.WHITE
	else:
		var pressed := bonk_tapped or (special_press and not bonk_held)
		bonk_held = special_press
		bonk_tapped = false
		if special_wind > 0.0:
			special_wind -= dt
		if pressed and bonk_ready:
			silver.cancel()
			bonk_charges -= 1
			special_wind = SPECIAL_WIND
			special_hit_done = false
		if special_wind <= 0.0:
			silver.advance(dt, attack, yo_taps)
		yo_taps = 0
		update_pose()
		hero.modulate = Color.SALMON if hurt > 0.64 and special_wind <= 0.0 else Color.WHITE
	var push_min := 54.0
	var push_max := 2186.0
	if wave_active:
		push_min = waves[wave_index].min_x
		push_max = waves[wave_index].max_x
	var bonk_t := 1.0 - special_wind / SPECIAL_WIND
	if special_wind > 0.0 and not special_hit_done and bonk_t >= SPECIAL_HIT_T:
		special_hit_done = true
		bonk_burst(push_min, push_max)
	for slot in coop_bonk_rains:
		var ctrl = coop_bonk_rains[slot]
		if is_instance_valid(ctrl):
			ctrl.step(dt)
	for slot in coop_holy_lights:
		var ctrl = coop_holy_lights[slot]
		if is_instance_valid(ctrl):
			ctrl.step(dt)
	for slot in coop_null_rifts:
		var ctrl = coop_null_rifts[slot]
		if is_instance_valid(ctrl):
			ctrl.step(dt)
	for slot in coop_kyubi_legions:
		var ctrl = coop_kyubi_legions[slot]
		if is_instance_valid(ctrl):
			ctrl.step(dt)
	step_daggers(dt)
	var active_bounds := wave_bounds()
	for e in corpses.duplicate():
		if not is_instance_valid(e):
			corpses.erase(e)
			continue
		var clamp_corpse: bool = e.get_meta("entered", false)
		if e.advance_knockdown(dt, active_bounds, clamp_corpse):
			corpses.erase(e)
			e.queue_free()
			continue
		apply_depth_scale(e, e.position.y)
	for e in enemies.duplicate():
		var gap: Vector2 = e.position-feet
		var side := 1 if gap.x >= 0 else -1
		var goal := flank_spot(e) if player_attacking() and e.get_meta("entered") else approach_spot(e, side)
		var contact: bool = e.advance(dt, feet, goal, active_bounds, e.get_meta("entered", false))
		contain_thug(e)
		apply_depth_scale(e, e.position.y)
		if (e.has_method("is_rift_held") and e.is_rift_held()) or (e.has_method("is_legion_grabbed") and e.is_legion_grabbed()):
			contact = false
		if contact and hurt <= 0.0:
			if is_mags() and is_mags_bonk_rain_active() and mags_bonk_rain.rain.lift() > 8.0:
				continue
			if is_kyubi() and kyubi_sprite.guard_rear(side):
				var bounds := wave_bounds()
				var pushed_x: float = e.position.x + side * 22.0
				if e.get_meta("entered"):
					pushed_x = clampf(pushed_x, bounds.x, bounds.y)
				e.position.x = pushed_x
				e.stagger(0.38)
				kyubi_sprite.sync_beasts()
				continue
			hp -= damage.enemy
			hurt = 0.88
			if hp <= 0:
				defeat()
				refresh()
				refresh_bonk_rain_homing()
				return
	refresh_bonk_rain_homing()
	pin_null_rift_holds()

# After enemies have moved this frame, refresh un-landed BONK Rain marks so the
# ground rings and falling asteroids drawn this frame sit on their targets.
func refresh_bonk_rain_homing() -> void:
	if mags_bonk_rain != null and mags_bonk_rain.is_active():
		mags_bonk_rain.update_homing(enemies)
		mags_bonk_rain._queue_redraw_all()
	for slot in coop_bonk_rains:
		var ctrl = coop_bonk_rains[slot]
		if is_instance_valid(ctrl) and ctrl.is_active():
			ctrl.update_homing(enemies)
			ctrl._queue_redraw_all()

func player_facing() -> int:
	return -1 if hero.flip_h else 1

# Enter2Credits is mid yo-yo swing or mid BONK.
func player_attacking() -> bool:
	if is_mags():
		return mags_sprite.is_attacking() or is_mags_bonk_rain_active()
	if is_comet():
		return comet_sprite.is_attacking()
	if is_bowman():
		return bowman_sprite.is_attacking() or is_bowman_holy_light_active()
	if is_eva():
		return eva_sprite.is_attacking() or is_eva_null_rift_active()
	if is_kyubi():
		return kyubi_sprite.is_attacking() or is_kyubi_legion_active()
	return silver.frame >= 0 or special_wind > 0.0

# While the player attacks, thugs circle to the side behind Enter2Credits.
# A thug still in front first steps out of the yo-yo's lane (above or below
# the player), walks past the player along that line, then closes in behind.
const FLANK_BACK := 56.0
const FLANK_SPREAD := 44.0
const FLANK_LANE := 62.0

func flank_spot(e: Thug) -> Vector2:
	var facing := player_facing()
	var bounds := wave_bounds()
	# Space the thugs behind the player by their order along the street.
	var mates: Array = []
	for other in enemies:
		if other.get_meta("entered"):
			mates.append(other)
	mates.sort_custom(func(a, b): return a.position.x < b.position.x if a.position.x != b.position.x else a.get_index() < b.get_index())
	var rank := maxi(0, mates.find(e))
	var back_x := feet.x - facing * (FLANK_BACK + FLANK_SPREAD * rank)
	# Keep the spot inside the wave when the player hugs a wall.
	if back_x < bounds.x + 8.0 or back_x > bounds.y - 8.0:
		back_x = feet.x + facing * (FLANK_BACK + FLANK_SPREAD * rank)
	back_x = clampf(back_x, bounds.x, bounds.y)
	var rel := (e.position.x - feet.x) * facing
	var lane_gap := e.position.y - feet.y
	if rel < -12.0:
		# Behind: line up on the player's lane and punch.
		e.set_meta("flank_side", 0)
		return Vector2(back_x, feet.y)
	var side: int = e.get_meta("flank_side")
	if side == 0:
		side = 1 if lane_gap >= 0.0 else -1
	# Pick the other way around if this side runs off the street edge.
	if feet.y + side * FLANK_LANE > STREET_BOTTOM_Y or feet.y + side * FLANK_LANE < STREET_TOP_Y:
		side = -side
	e.set_meta("flank_side", side)
	var pass_y := clampf(feet.y + side * FLANK_LANE, STREET_TOP_Y, STREET_BOTTOM_Y)
	# Arc diagonally toward the passing line behind the player instead of
	# stepping straight out, so the thug keeps moving around while in front.
	return Vector2(back_x, pass_y)

# Spawn lanes are entry points, not rails. The front thug on each side
# closes to punching distance; the others follow in staggered positions.
func approach_spot(e: Thug, side: int) -> Vector2:
	var rank := 0
	for other in enemies:
		if other == e or (other.position.x < feet.x) != (side < 0):
			continue
		var ahead := (e.position.x - other.position.x) * side
		if ahead > 0.0 or (ahead == 0.0 and other.get_index() < e.get_index()):
			rank += 1
	var y := feet.y
	if rank > 0:
		y += 36.0 if rank % 2 == 1 else -36.0
	return Vector2(feet.x + side * (54 + 54 * rank), clampf(y, 373, 520))
