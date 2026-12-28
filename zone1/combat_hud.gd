extends Control

const Controls := preload("res://controls.gd")
const Characters := preload("res://characters.gd")
# Fixed 960 x 44 arcade strip. Read live combat values, never a second HP pool.
const INK := Color("100d20")
const EDGE := Color("4a3960")
const PAPER := Color("fff3dd")
const GOLD := Color("ffcb78")
const MINT := Color("48efb8")
const CORAL := Color("ff5368")
const VIOLET := Color("c277ff")
const DIM := Color("b8afcd")
const EMPTY := Color("312944")
const MAX_BAR_WIDTH := 80
const LAST_CALL_SIGN := preload("res://hud/last_call/last_call_sign.png")   # 5 x 64x16
var body_font := ThemeDB.fallback_font
@onready var game = owner
var title := FontVariation.new()
var health: int:
	get: return clampi(game.hp, 0, game.MAX_HP)

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	title.base_font = body_font
	title.variation_embolden = 1.0
	title.variation_transform = Transform2D(Vector2.RIGHT, Vector2(-0.18, 1), Vector2.ZERO)

func _process(_dt: float) -> void:
	queue_redraw()

func heading(x: float, text: String, color: Color) -> void:
	draw_string(title, Vector2(x, 20), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.BLACK)
	draw_string(title, Vector2(x, 18), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, color)

func label(x: float, y: float, text: String, color: Color, size := 13) -> void:
	draw_string(body_font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

# Sloped ends, a lit top edge and a dark lower lip keep each unit distinct.
func slash(x: float, y: float, w: float, h: float, color: Color) -> void:
	var slant := roundf(h * 0.4)
	draw_colored_polygon(PackedVector2Array([Vector2(x + slant, y), Vector2(x + w + slant, y),
		Vector2(x + w, y + h), Vector2(x, y + h)]), color)

func cell(x: float, width: float, color: Color) -> void:
	slash(x, 24, width, 12, color.darkened(0.42))
	slash(x + 1, 24, width, 9, color)
	slash(x + 4, 24, width, 2, color.lightened(0.43 if color != EMPTY else 0.09))

func _draw() -> void:
	draw_rect(Rect2(0, 0, 960, 44), INK)
	draw_rect(Rect2(0, 42, 960, 2), EDGE)
	for x in [303, 522, 721]:
		slash(x, 5, 2, 32, EDGE)
	_draw_health()
	_draw_bonk()
	_draw_support_slot()
	_draw_keys()
	if not (game.has_method("is_reaper_blackout_active") and game.is_reaper_blackout_active()):
		for enemy in game.enemies:
			_draw_enemy(enemy)
		_draw_miniboss_bar()
		_draw_go_prompt()
		_draw_zone3_story()
	_draw_latch_hint()
	_draw_game_over()
	if tuning:
		_draw_tuner()
	elif selecting_character:
		_draw_character_select()

# Project the top of each sprite into HUD pixels. The bar follows depth,
# camera and attack lean without inheriting the sprite's flip or hit tint.
func enemy_bar(enemy: Sprite2D) -> Rect2:
	var head := enemy.offset - Vector2(0, enemy.texture.get_height() * 0.5 / enemy.vframes)
	var top := enemy.get_global_transform_with_canvas() * head
	var capacity: int = enemy.get_meta("max_life")
	var width := capacity * (9 if capacity > 3 else 13) - 1
	# Toughness tuning can raise capacity; keep the bar from growing too wide.
	width = mini(width, MAX_BAR_WIDTH)
	return Rect2(roundf(top.x - width * 0.5), roundf(top.y) - 11, width, 5)

func _draw_enemy(enemy: Sprite2D) -> void:
	if str(enemy.get_meta("rank", "")) == "boss":
		return   # the big bar at the bottom covers her
	if not enemy.visible:
		return   # still behind a door (fx/stage_dressing.gd)
	var bar := enemy_bar(enemy)
	if not bar.grow(2).intersects(Rect2(Vector2.ZERO, size)):
		return
	var life: int = enemy.get_meta("life")
	var capacity: int = enemy.get_meta("max_life")
	var pitch := (bar.size.x + 1) / capacity
	var fill := GOLD if enemy.get_meta("tough") else CORAL
	draw_rect(bar.grow(2), Color("090714"))
	for i in capacity:
		var unit := Rect2(bar.position + Vector2(i * pitch, 0), Vector2(pitch - 1, bar.size.y))
		var color := fill if i < life else EMPTY
		draw_rect(unit, color)
		unit.size.y = 1
		draw_rect(unit, color.lightened(0.55 if i < life else 0.13))
		unit.position.y += 4
		draw_rect(unit, color.darkened(0.43))

func _draw_health() -> void:
	slash(-20, 0, 60, 42, GOLD)
	slash(-24, 0, 60, 42, Color("573282"))
	slash(-37, 0, 60, 42, Color("392254"))
	var info: Dictionary = game.get_character_info()
	var low_path: String = str(info.get("portrait_low", ""))
	if game.has_method("is_last_call") and game.is_last_call() and low_path != "" and ResourceLoader.exists(low_path):
		# LAST CALL: Kane's worn-out portrait, cut to the same square as the normal one.
		var low: Texture2D = load(low_path)
		draw_texture_rect(low, Rect2(3, 2, 40, 40), false)
	else:
		draw_texture_rect_region(info["portrait_texture"], Rect2(3, 2, 40, 40), info["portrait_region"])
	# Spare lives on the corner of the portrait: x0 means this is your last life.
	var spare := maxi(0, int(game.lives) - 1)
	var lives_text := "x%d" % spare
	draw_string_outline(title, Vector2(26, 42), lives_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, INK)
	draw_string(title, Vector2(26, 42), lives_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, CORAL if spare == 0 else GOLD)
	heading(64, info["hud_name"], GOLD)
	var color := CORAL if health <= 2 else MINT
	var lc: int = game.last_call_frame() if game.has_method("last_call_frame") else 0
	if lc > 0:
		# LAST CALL: Kane's neon sign takes the HP label's place.
		draw_texture_rect_region(LAST_CALL_SIGN, Rect2(236, 4, 64, 16), Rect2(lc * 64, 0, 64, 16))
	else:
		label(239, 18, "HP  %d/%d" % [health, game.MAX_HP], color)
	var shake: float = game.last_call_shake() if game.has_method("last_call_shake") else 0.0
	for i in game.MAX_HP:
		cell(61 + 38 * i + shake, 35, color if i < health else EMPTY)

# Native HUD size preserves the thin gold strokes with nearest filtering.
const BONK_EMBLEM := preload("res://hud/bonk_charge.png")
const SPENT_TINT := Color(0.34, 0.39, 0.88, 0.94)
var slot_text: String:
	get: return "%d/%d" % [game.bonk_charges, game.MAX_BONKS]

func _draw_bonk() -> void:
	var rift: bool = game.is_eva()
	var legion: bool = game.is_kyubi()
	var beast: bool = game.is_comet()
	var special_title := "BEAST" if beast else ("LEGION" if legion else ("RIFT" if rift else ("HOLY" if game.is_bowman() else "BONK")))
	var special_color := CORAL if beast else (VIOLET if legion else (MINT if rift else (GOLD if game.is_bowman() else VIOLET)))
	heading(327, special_title, special_color)
	var active_beast: bool = beast and game.has_method("is_comet_beast_active") and game.is_comet_beast_active()
	var color := CORAL if active_beast else (GOLD if game.bonk_ready else DIM)
	var text_val := "%.1fS" % game.comet_beast.remaining_time() if active_beast else slot_text
	draw_string(body_font, Vector2(327, 36), text_val, HORIZONTAL_ALIGNMENT_CENTER, 48, 14, color)
	for i in game.MAX_BONKS:
		var tint := Color.WHITE if i < game.bonk_charges else SPENT_TINT
		draw_texture(BONK_EMBLEM, Vector2(390 + 43 * i, 2), tint)

# Support slot: replaces the old zone / wave readout. Icon (the support's own
# portrait node, moved here), name in the support's colour, charges and the key.
func _draw_support_slot() -> void:
	if game.has_method("refresh_support_hud"):
		game.refresh_support_hud()
	var who = game.hud_support() if game.has_method("hud_support") else null
	if who == null:
		heading(534, "SUPPORT", Color(DIM, 0.55))
		label(534, 36, "NONE", Color(DIM, 0.45))
		return
	var name_txt: String = game.support_name(who)
	var col: Color = game.support_color(who)
	var size := 16
	while size > 11 and title.get_string_size(name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > 146.0:
		size -= 1
	draw_string(title, Vector2(570, 20), name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color.BLACK)
	draw_string(title, Vector2(570, 18), name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	var n: int = game.support_charge_count(who)
	var ready: bool = who.has_method("can_activate") and who.can_activate() and not game.is_support_tossing()
	label(570, 36, "x%d" % n, PAPER)
	label(600, 36, Controls.hint("support", true), GOLD if ready else DIM)   # lit when it can be used now

const GO_SIGN := preload("res://hud/go_sign.png")   # 8x6 sheet, 160x64 frames
const GO_FRAME := Vector2(160, 64)
const GO_FRAMES := 48
const GO_FRAME_MS := 60

func _draw_go_prompt() -> void:
	if game.wave_active or game.wave_index <= 0 or game.wave_index >= game.waves.size():
		return
	var f := int(Time.get_ticks_msec() / GO_FRAME_MS) % GO_FRAMES
	var src := Rect2(Vector2(f % 8, f / 8) * GO_FRAME, GO_FRAME)
	draw_texture_rect_region(GO_SIGN, Rect2(Vector2(786, 66), GO_FRAME), src)

func _draw_miniboss_bar() -> void:
	for e in game.enemies:
		var e_rank := str(e.get_meta("rank", "normal")) if is_instance_valid(e) else ""
		if e_rank != "miniboss" and e_rank != "boss":
			continue
		var life: int = maxi(0, int(e.get_meta("life", 0)))
		var max_l: int = maxi(1, int(e.get_meta("max_life", 1)))
		var bname: String = str(e.get_meta("boss_name", "MINI-BOSS"))
		var bar_w := 320.0
		var bx := 480.0 - bar_w * 0.5
		var by := 502.0
		draw_rect(Rect2(bx - 6, by - 20, bar_w + 12, 34), Color(0.06, 0.04, 0.12, 0.86))
		draw_rect(Rect2(bx - 6, by - 20, bar_w + 12, 34), CORAL, false, 2.0)
		if e_rank == "boss":
			bar_w = 420.0
			bx = 480.0 - bar_w * 0.5
			draw_rect(Rect2(bx - 6, by - 20, bar_w + 12, 34), Color(0.06, 0.04, 0.12, 0.86))
			draw_rect(Rect2(bx - 6, by - 20, bar_w + 12, 34), Color(1.0, 0.25, 0.2), false, 2.0)
			var ph: int = int(e.phase) if "phase" in e else 1
			draw_string(title, Vector2(bx, by - 4), "BOSS  •  %s%s" % [bname, "   BERSERK" if ph >= 3 else ""], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, CORAL if ph >= 3 else GOLD)
		else:
			draw_string(title, Vector2(bx, by - 4), "MINI-BOSS  •  %s" % bname, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, GOLD)
		label(bx + bar_w - 52, by - 4, "%d/%d" % [life, max_l], PAPER, 12)
		draw_rect(Rect2(bx, by + 2, bar_w, 8), EMPTY)
		var fill_w := bar_w * (float(life) / float(max_l))
		draw_rect(Rect2(bx, by + 2, fill_w, 8), CORAL)
		draw_rect(Rect2(bx, by + 2, fill_w, 2), Color(1.0, 0.78, 0.72))
		if e_rank == "boss":
			# phase marks at 70% and 35%
			for mark in [0.70, 0.35]:
				draw_rect(Rect2(bx + bar_w * mark - 1, by, 2, 12), PAPER)
		break

func _draw_keys() -> void:
	# Phones show the touch buttons instead of keyboard hints.
	var tc := get_node_or_null("/root/TouchControls")
	if tc != null and bool(tc.get("enabled")):
		return
	var attack_label := "SLASH" if game.is_mags() else ("BRAWL" if game.is_comet() else ("DAGGER" if game.is_bowman() else ("WHIP" if game.is_eva() else ("ORBIT" if game.is_kyubi() else "YO-YO"))))
	var attack_key := Controls.hint("attack")
	var attack_w := 18 if attack_key.length() <= 1 else 7 + attack_key.length() * 8
	var keys := [[808 - attack_w, attack_key, attack_label], [868, "F2", "DEBUG"]]
	for key in keys:
		var x: int = key[0]
		var width: int = 18 if str(key[1]).length() <= 1 else 7 + str(key[1]).length() * 8
		draw_rect(Rect2(x, 12, width, 19), EDGE)
		draw_string(body_font, Vector2(x, 26), key[1], HORIZONTAL_ALIGNMENT_CENTER, width, 13, PAPER)
		label(x + width + 5, 26, key[2], DIM, 12)

# F2 debug panel. Balance rows work for every hero (labels follow the current
# hero's weapon and special); tool rows switch hero / zone, give supports,
# clear the wave, refill, god mode. Enter on HERO opens the full hero picker.
const ROWS := ["attack", "special", "enemy", "toughness", "support", "hero", "zone", "give", "clear", "refill", "god"]
const TOOL_START := 5
var tuning := false
var selecting_character := false
var row := 0
var char_cursor := 0
var zone_pick := 1
var give_pick := 0


func open_hero_select() -> void:
	selecting_character = true
	tuning = false
	char_cursor = game.Characters.index_of(game.character_id)


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_F2:
		tuning = not (tuning or selecting_character)
		selecting_character = false
		if tuning:
			zone_pick = (int(game.current_level) - 1) * 3 + int(game.current_zone)
		get_viewport().set_input_as_handled()
		return
	if selecting_character:
		var roster: Array = game.get_registered_characters()
		match event.keycode:
			KEY_ESCAPE:
				selecting_character = false
			KEY_LEFT, KEY_UP:
				char_cursor = wrapi(char_cursor - 1, 0, roster.size())
			KEY_RIGHT, KEY_DOWN:
				char_cursor = wrapi(char_cursor + 1, 0, roster.size())
			KEY_1:
				game.select_character(roster[0]["id"])
				selecting_character = false
			KEY_2:
				if roster.size() > 1:
					game.select_character(roster[1]["id"])
				selecting_character = false
			KEY_3:
				if roster.size() > 2:
					game.select_character(roster[2]["id"])
				selecting_character = false
			KEY_4:
				if roster.size() > 3:
					game.select_character(roster[3]["id"])
				selecting_character = false
			KEY_5:
				if roster.size() > 4:
					game.select_character(roster[4]["id"])
				selecting_character = false
			KEY_6:
				if roster.size() > 5:
					game.select_character(roster[5]["id"])
				selecting_character = false
			KEY_ENTER, KEY_SPACE, KEY_J:
				game.select_character(roster[char_cursor]["id"])
				selecting_character = false
		get_viewport().set_input_as_handled()
		return
	if not tuning:
		return
	var key: String = ROWS[row]
	match event.keycode:
		KEY_ESCAPE:
			tuning = false
		KEY_BACKSPACE:
			game.debug_reset_balance()
		KEY_UP, KEY_DOWN:
			row = wrapi(row + (1 if event.keycode == KEY_DOWN else -1), 0, ROWS.size())
		KEY_LEFT, KEY_RIGHT:
			var d := 1 if event.keycode == KEY_RIGHT else -1
			match key:
				"attack": game.attack_bonus = clampi(game.attack_bonus + d, 0, game.MAX_DEBUG_BONUS)
				"special": game.special_bonus = clampi(game.special_bonus + d, 0, game.MAX_DEBUG_BONUS)
				"enemy": game.damage["enemy"] = clampi(game.damage["enemy"] + d, 1, game.MAX_HP)
				"toughness": game.set_enemy_hp_bonus(game.enemy_hp_bonus + d)
				"support": game.set_tuner_support(game.get_tuner_support_index() + d)
				"hero":
					var roster: Array = game.get_registered_characters()
					var idx: int = wrapi(game.Characters.index_of(game.character_id) + d, 0, roster.size())
					game.select_character(roster[idx]["id"])
				"zone": zone_pick = wrapi(zone_pick - 1 + d, 0, 3 * int(game.LAST_LEVEL)) + 1
				"give": give_pick = wrapi(give_pick + d, 0, game.support_roster().size())
				"god": game.god_mode = not game.god_mode
		KEY_ENTER, KEY_SPACE, KEY_J:
			match key:
				"hero": open_hero_select()
				"zone":
					game.debug_goto((zone_pick - 1) / 3 + 1, (zone_pick - 1) % 3 + 1)
					tuning = false
				"give": game.debug_give_support(give_pick)
				"clear": game.debug_clear_wave()
				"refill": game.debug_refill()
				"god": game.god_mode = not game.god_mode
				_: tuning = false
	get_viewport().set_input_as_handled()

func _draw_tuner() -> void:
	var px := 266.0
	var pw := 428.0
	var top := 50.0
	var pitch := 30.0
	var first := 60.0
	var ph := first + ROWS.size() * pitch + 20.0 + 44.0
	draw_rect(Rect2(0, 44, 960, 496), Color("0c071966"))
	draw_rect(Rect2(px + 4, top + 4, pw, ph), Color("0a0618aa"))
	draw_rect(Rect2(px, top, pw, ph), INK)
	draw_rect(Rect2(px, top, pw, 3), GOLD)
	draw_string(title, Vector2(px + 20, top + 30), "DEBUG", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, GOLD)
	label(px + pw - 70, top + 29, "PAUSED", DIM)
	var info: Dictionary = game.Characters.get_by_id(game.character_id)
	var supports: Array = game.support_roster()
	for i in ROWS.size():
		var key: String = ROWS[i]
		var y := top + first + i * pitch + (20.0 if i >= TOOL_START else 0.0)
		if i == TOOL_START:
			label(px + 20, y - 5, "TOOLS", Color(GOLD, 0.8), 12)
		elif i == 0:
			label(px + 20, y - 5, "BALANCE  (every hero)", Color(GOLD, 0.8), 12)
		var name := ""
		var value := ""
		var col := DIM
		var arrows := true
		match key:
			"attack":
				name = "%s HIT" % str(info["weapon"])
				value = "+%d dmg" % game.attack_bonus
				col = MINT
			"special":
				name = game.hero_special_name()
				value = "+%d dmg" % game.special_bonus
				col = VIOLET
			"enemy":
				name = "THUG HIT"
				value = "%d dmg" % game.damage["enemy"]
				col = CORAL
			"toughness":
				name = "ENEMY HP"
				value = "+%d HP" % game.enemy_hp_bonus
				col = GOLD
			"support":
				name = "SUPPORT SLOT"
				var sv: int = game.get_tuner_support_index()
				value = "NONE" if sv == 0 else game.support_name(supports[sv - 1])
				col = Color("9ec5ff")
			"hero":
				name = "HERO"
				value = str(info["hud_name"])
				col = PAPER
			"zone":
				name = "GO TO ZONE"
				value = "LEVEL %d  ZONE %d" % [(zone_pick - 1) / 3 + 1, (zone_pick - 1) % 3 + 1]
				col = PAPER
			"give":
				name = "GIVE SUPPORT"
				value = game.support_name(supports[give_pick])
				col = game.support_color(supports[give_pick])
			"clear":
				name = "CLEAR WAVE"
				value = "Enter"
				arrows = false
			"refill":
				name = "REFILL HP + SPECIAL"
				value = "Enter"
				arrows = false
			"god":
				name = "GOD MODE"
				value = "ON" if game.god_mode else "OFF"
				col = MINT if game.god_mode else DIM
		var sel := i == row
		if sel:
			draw_rect(Rect2(px + 12, y, pw - 24, pitch - 4), EMPTY)
			draw_rect(Rect2(px + 12, y, 4, pitch - 4), col if col != DIM else GOLD)
			if arrows:
				label(px + 226, y + 19, "<", GOLD, 15)
				label(px + pw - 30, y + 19, ">", GOLD, 15)
		label(px + 26, y + 19, name, PAPER if sel else DIM, 14)
		label(px + 244, y + 19, value, col if sel else Color(col, 0.75), 14)
	label(px + 20, top + ph - 30, "Up/Down  Row    Left/Right  Change    Enter  Do", PAPER, 12)
	label(px + 20, top + ph - 12, "Backspace  Reset balance    F2 / Esc  Close    Enter on HERO: picker", DIM, 11)


func _draw_character_select() -> void:
	var roster: Array = game.get_registered_characters()
	var row_pitch := 58
	var row_h := 52
	var panel_h := 106 + roster.size() * row_pitch
	var panel_y := 48
	draw_rect(Rect2(0, 44, 960, 496), Color("0c071966"))
	draw_rect(Rect2(236, panel_y + 4, 496, panel_h), Color("0a0618aa"))
	draw_rect(Rect2(232, panel_y, 496, panel_h), INK)
	draw_rect(Rect2(232, panel_y, 496, 3), GOLD)
	draw_string(title, Vector2(254, panel_y + 30), "SELECT FIGHTER", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, GOLD)
	label(650, panel_y + 29, "PAUSED", DIM)
	for i in roster.size():
		var info: Dictionary = roster[i]
		var y := panel_y + 46 + i * row_pitch
		var selected := i == char_cursor
		var active: bool = info["id"] == game.character_id
		draw_rect(Rect2(248, y, 464, row_h), EMPTY if selected else Color("1c162d"))
		if selected:
			draw_rect(Rect2(248, y, 4, row_h), MINT)
		draw_texture_rect_region(info["portrait_texture"], Rect2(262, y + 8, 40, 40), info["portrait_region"])
		draw_string(title, Vector2(314, y + 25), "%d. %s" % [i + 1, info["hud_name"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GOLD if selected else PAPER)
		label(314, y + 44, "%s  •  %s" % [info["weapon"], info["style"]], PAPER if selected else DIM, 13)
		if active:
			label(644, y + 25, "ACTIVE", MINT, 13)
	label(254, panel_y + panel_h - 44, "Up / Down / 1-%d   Choose        Enter / Space   Confirm" % roster.size(), PAPER, 13)
	label(254, panel_y + panel_h - 22, "F2 / Esc   Close", DIM, 12)


# Zone 3: boss name card during her intro, gate prompt, Level 1 results.
# Sour (Level 4): three stars circle the hero's head while slowed.
func _draw_sour_stars() -> void:
	if not game.has_method("sour_active") or not game.sour_active():
		return
	var cam_l: float = game.get_node("Camera").position.x - 480.0
	var sc: float = float(game.actor.scale.y) if "actor" in game and game.actor != null else 1.0
	var clock := Time.get_ticks_msec() / 1000.0
	for j in 3:
		var a := clock * 6.0 + float(j) * TAU / 3.0
		var x := float(game.feet.x) - cam_l + 26.0 * cos(a)
		var y := float(game.feet.y) - 112.0 * sc + sin(a) * 7.0
		draw_rect(Rect2(x - 4, y, 9, 2), Color("ffdf20"))
		draw_rect(Rect2(x, y - 4, 2, 9), Color("ffffaf"))


# Snapper latch (Level 3): the shake-off prompt over the hero.
func _draw_latch_hint() -> void:
	_draw_sour_stars()
	if not game.has_method("latch_active") or not game.latch_active():
		return
	var cam_l: float = game.get_node("Camera").position.x - 480.0
	var hx: float = float(game.feet.x) - cam_l
	var hy: float = float(game.feet.y) - 150.0
	var left: int = maxi(0, int(game.LATCH_SHAKES) - int(game.latch_shakes))
	var msg := "TAP %s TO SHAKE  (%d)" % [Controls.hint("attack"), left]
	draw_rect(Rect2(hx - 90, hy - 18, 180, 24), Color(0.06, 0.04, 0.12, 0.85))
	draw_string(title, Vector2(hx - 90, hy), msg, HORIZONTAL_ALIGNMENT_CENTER, 180, 13, Color("ffcb78"))


func _draw_zone3_story() -> void:
	if not ("current_zone" in game) or int(game.current_zone) != 3:
		return
	var a: float = game.boss_intro_card_alpha()
	if a > 0.0:
		var y := 120.0
		draw_rect(Rect2(0, y, 960, 74), Color(0.04, 0.02, 0.06, 0.78 * a))
		draw_rect(Rect2(0, y, 960, 2), Color(1.0, 0.25, 0.2, a))
		draw_rect(Rect2(0, y + 72, 960, 2), Color(1.0, 0.25, 0.2, a))
		draw_string(title, Vector2(0, y + 40), "MENOGA", HORIZONTAL_ALIGNMENT_CENTER, 960, 34, Color(1.0, 0.86, 0.5, a))
		draw_string(title, Vector2(0, y + 62), "GATE GUARDIAN OF TARTARUS", HORIZONTAL_ALIGNMENT_CENTER, 960, 14, Color(1.0, 0.45, 0.35, a))
		if game.menoga_intro_seen:
			draw_string(body_font, Vector2(0, 520), Controls.hint("attack") + "  skip", HORIZONTAL_ALIGNMENT_CENTER, 960, 12, Color(1, 1, 1, 0.7 * a))
	if game.gate_prompt_visible() and sin(Time.get_ticks_msec() * 0.008) > -0.2:
		var cam_left: float = game.get_node("Camera").position.x - 480.0
		var gx: float = float(game.exit_x()) - cam_left
		draw_rect(Rect2(gx - 92, 70, 184, 30), Color(0.06, 0.04, 0.12, 0.8))
		draw_rect(Rect2(gx - 92, 70, 184, 30), MINT, false, 2.0)
		draw_string(title, Vector2(gx - 92, 92), game.exit_prompt_text(), HORIZONTAL_ALIGNMENT_CENTER, 184, 16, MINT)
	if str(game.gate_state) == "complete":
		_draw_house_tab()


# --- Close the House Tab (Kane's idea 003, Mark approved 2026-12-28) -------
# The level-clear screen is a nightclub receipt: Kane's panel with the hero's
# portrait and the numbers the game already keeps, and his PAID IN BONKS stamp
# slamming into the footer. Same timing and the same press to go on as before.
const RECEIPT := preload("res://hud/receipt.png")          # 360x420, rows at y 68/132/196/260
const PAID_STAMP := preload("res://hud/paid_stamp.png")    # 5 x 200x90, footer slot (80,326)
const RECEIPT_AT := Vector2(300, 52)
const RECEIPT_INK := Color("2a1726")
const STAMP_FROM := 0.55
const STAMP_MS := [120, 90, 70, 100]
const ROW_ICONS := ["res://hud/tab_icon_time.png", "res://hud/tab_icon_falls.png", "res://hud/tab_icon_props.png"]


var _row_icons: Array = []


func _row_icon(i: int) -> Texture2D:
	if _row_icons.is_empty():
		for path in ROW_ICONS:
			_row_icons.append(load(path) if ResourceLoader.exists(path) else null)
	return _row_icons[i]


func house_tab_rows() -> Array:
	var secs := int(game.level_time)
	var rows := [["TIME", "%d:%02d" % [secs / 60, secs % 60]], ["FALLS", str(game.level_falls)], ["PROPS BROKEN", str(game.level_props if "level_props" in game else 0)]]
	match str(game.bonus_result):
		"won":
			rows[2] = ["PROPS / BONUS", "%s  /  WON +1 LIFE" % rows[2][1]]
		"lost":
			rows[2] = ["PROPS / BONUS", "%s  /  LOST" % rows[2][1]]
	return rows


func house_tab_stamp_frame(gate_time: float) -> int:
	if gate_time < STAMP_FROM:
		return -1
	var ms := (gate_time - STAMP_FROM) * 1000.0
	var acc := 0.0
	for i in STAMP_MS.size():
		acc += float(STAMP_MS[i])
		if ms < acc:
			return i
	return 4


func _draw_house_tab() -> void:
	var k: float = clampf(float(game.gate_t) / 0.8, 0.0, 1.0)
	draw_rect(Rect2(0, 0, 960, 540), Color(0.02, 0.01, 0.03, 0.92 * k))
	var drop := (1.0 - k) * -40.0
	var at := RECEIPT_AT + Vector2(0, drop)
	draw_texture(RECEIPT, at, Color(1, 1, 1, k))
	draw_string(title, Vector2(0, 40 + drop), "LEVEL %d COMPLETE" % int(game.current_level), HORIZONTAL_ALIGNMENT_CENTER, 960, 26, Color(1.0, 0.86, 0.5, k))
	var ink := Color(RECEIPT_INK, k)
	# Row 1: the hero who ran up the tab.
	var info: Dictionary = game.get_character_info()
	draw_texture_rect_region(info["portrait_texture"], Rect2(at + Vector2(21, 75), Vector2(42, 42)), info["portrait_region"], Color(1, 1, 1, k))
	draw_string(title, at + Vector2(77, 90), str(info["hud_name"]), HORIZONTAL_ALIGNMENT_LEFT, 260, 16, ink)
	draw_string(body_font, at + Vector2(77, 113), "ENEMIES DEFEATED   %d" % int(game.level_kos), HORIZONTAL_ALIGNMENT_LEFT, 260, 13, ink)
	# Rows 2-4: the rest of the tab.
	var rows := house_tab_rows()
	for i in rows.size():
		var ry := 132.0 + 64.0 * i
		var icon: Texture2D = _row_icon(i)
		if icon != null:
			draw_texture_rect_region(icon, Rect2(at + Vector2(21, ry + 7), Vector2(42, 42)), Rect2(0, 0, 42, 42), Color(1, 1, 1, k))
		draw_string(body_font, at + Vector2(77, ry + 22), rows[i][0], HORIZONTAL_ALIGNMENT_LEFT, 260, 13, Color(RECEIPT_INK, 0.75 * k))
		draw_string(title, at + Vector2(77, ry + 44), rows[i][1], HORIZONTAL_ALIGNMENT_LEFT, 260, 18, ink)
	var sf := house_tab_stamp_frame(float(game.gate_t))
	if sf >= 0:
		draw_texture_rect_region(PAID_STAMP, Rect2(at + Vector2(80, 326), Vector2(200, 90)), Rect2(sf * 200, 0, 200, 90), Color(1, 1, 1, k))
	draw_string(title, Vector2(0, 500), game.level_tagline(), HORIZONTAL_ALIGNMENT_CENTER, 960, 14, Color(1.0, 0.5, 0.4, k))
	if float(game.gate_t) > 1.0 and sin(Time.get_ticks_msec() * 0.006) > -0.3:
		var next := ("Press %s for Level %d" % [Controls.hint("attack"), int(game.current_level) + 1]) if game.has_next_level() else ("Press %s to play again" % Controls.hint("attack"))
		draw_string(body_font, Vector2(0, 524), next, HORIZONTAL_ALIGNMENT_CENTER, 960, 14, Color(1, 1, 1, k))


# Fail screen: all lives gone. CONTINUE follows demo.continue_from (spot / zone / level).
func _draw_game_over() -> void:
	if not game.game_over:
		return
	var k: float = clampf(float(game.game_over_t) / 0.6, 0.0, 1.0)
	draw_rect(Rect2(0, 0, 960, 540), Color(0.03, 0.0, 0.02, 0.88 * k))
	draw_rect(Rect2(0, 168, 960, 2), Color(1.0, 0.25, 0.3, k))
	draw_rect(Rect2(0, 250, 960, 2), Color(1.0, 0.25, 0.3, k))
	draw_string(title, Vector2(0, 222), "GAME OVER", HORIZONTAL_ALIGNMENT_CENTER, 960, 48, Color(1.0, 0.33, 0.4, k))
	if str(game.game_over_stage) == "pick":
		_draw_continue_pick(k)
		return
	var unlimited: bool = int(game.START_CONTINUES) < 0
	var left: int = 99 if unlimited else int(game.continues_left)
	var line: String = game.continue_rule_text()
	if not unlimited:
		line += "   Continues left: %d" % left
	if left <= 0:
		line = "No continues left. The run is over."
	draw_string(body_font, Vector2(0, 290), line, HORIZONTAL_ALIGNMENT_CENTER, 960, 15, Color(0.85, 0.82, 0.92, k))
	var opts := ["CONTINUE", "QUIT TO TITLE"] if left > 0 else ["", "QUIT TO TITLE"]
	for i in opts.size():
		if opts[i] == "":
			continue
		var y := 340.0 + i * 40.0
		if left <= 0:
			y = 360.0
		var on: bool = int(game.game_over_choice) == i
		if on:
			draw_rect(Rect2(370, y - 24, 220, 32), Color(1.0, 0.8, 0.45, 0.16 * k))
			draw_rect(Rect2(370, y - 24, 220, 32), Color(1.0, 0.8, 0.45, k), false, 2.0)
		draw_string(title, Vector2(370, y), opts[i], HORIZONTAL_ALIGNMENT_CENTER, 220, 20, (GOLD if on else Color(0.6, 0.58, 0.7)) * Color(1, 1, 1, k))
	if float(game.game_over_t) > 0.8:
		draw_string(body_font, Vector2(0, 470), ("W/S choose     " if left > 0 else "") + Controls.hint("attack") + " confirm", HORIZONTAL_ALIGNMENT_CENTER, 960, 12, Color(1, 1, 1, 0.7 * k))


# CONTINUE: a small fighter picker. The highlighted hero starts the next run.
func _draw_continue_pick(k: float) -> void:
	var roster: Array = Characters.all()
	draw_string(body_font, Vector2(0, 286), "CHOOSE YOUR FIGHTER" + ("" if int(game.START_CONTINUES) < 0 else "   (continues left after this: %d)" % (int(game.continues_left) - 1)), HORIZONTAL_ALIGNMENT_CENTER, 960, 15, Color(0.85, 0.82, 0.92, k))
	var cell := 92.0
	var x0 := 480.0 - cell * roster.size() * 0.5
	for i in roster.size():
		var info: Dictionary = roster[i]
		var x := x0 + i * cell
		var on: bool = int(game.continue_pick) == i
		var box := Rect2(x + 8, 306, cell - 16, cell - 16)
		draw_rect(box, Color(0.1, 0.06, 0.18, 0.92 * k))
		draw_texture_rect_region(info["portrait_texture"], box.grow(-6), info["portrait_region"], Color(1, 1, 1, (1.0 if on else 0.55) * k))
		draw_rect(box, (GOLD if on else Color(0.45, 0.4, 0.55)) * Color(1, 1, 1, k), false, 3.0 if on else 1.0)
		if on:
			draw_string(title, Vector2(0, 412), str(info["hud_name"]), HORIZONTAL_ALIGNMENT_CENTER, 960, 20, GOLD * Color(1, 1, 1, k))
	draw_string(body_font, Vector2(0, 470), "%s / %s choose     %s confirm" % [Controls.hint("left"), Controls.hint("right"), Controls.hint("attack")], HORIZONTAL_ALIGNMENT_CENTER, 960, 12, Color(1, 1, 1, 0.7 * k))
