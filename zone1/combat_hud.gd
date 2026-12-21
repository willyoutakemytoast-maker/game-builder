extends Control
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
	_draw_stage()
	_draw_keys()
	if not (game.has_method("is_reaper_blackout_active") and game.is_reaper_blackout_active()):
		for enemy in game.enemies:
			_draw_enemy(enemy)
		_draw_miniboss_bar()
		_draw_go_prompt()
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
	draw_texture_rect_region(info["portrait_texture"], Rect2(3, 2, 40, 40), info["portrait_region"])
	heading(64, info["hud_name"], GOLD)
	var color := CORAL if health <= 2 else MINT
	label(239, 18, "HP  %d/%d" % [health, game.MAX_HP], color)
	for i in game.MAX_HP:
		cell(61 + 38 * i, 35, color if i < health else EMPTY)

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

func _draw_stage() -> void:
	var znum: int = int(game.current_zone) if "current_zone" in game else 1
	heading(552, "ZONE %02d" % znum, GOLD if znum == 2 else PAPER)
	if game.wave_active:
		if znum == 2 and game.wave_index == game.waves.size() - 1:
			label(644, 18, "MINI-BOSS", CORAL)
		else:
			label(644, 18, "WAVE %d/%d" % [game.wave_index + 1, game.waves.size()], GOLD)
		label(550, 36, "%02d THUGS LEFT" % game.enemies.size(), DIM)
	elif game.wave_index >= game.waves.size():
		var next_lbl := "CLEAR   /   GATE OF TARTARUS  >>" if znum == 2 else "CLEAR   /   ZONE 02  >>"
		label(550, 36, next_lbl, MINT)
	else:
		label(550, 36, "GO  >>   (F12: ZONE %02d)" % (1 if znum == 2 else 2), GOLD)

func _draw_go_prompt() -> void:
	if game.wave_active or game.wave_index <= 0 or game.wave_index >= game.waves.size():
		return
	var pulse := sin(Time.get_ticks_msec() * 0.008)
	if pulse < -0.15:
		return
	var x := 856.0 + roundf(pulse * 5.0)
	var y := 102.0
	draw_rect(Rect2(x - 10, y - 24, 92, 34), Color(0.06, 0.04, 0.12, 0.78))
	draw_rect(Rect2(x - 10, y - 24, 92, 34), GOLD, false, 2.0)
	draw_string(title, Vector2(x + 2, y + 1), "GO  >>", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.BLACK)
	draw_string(title, Vector2(x, y - 1), "GO  >>", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, GOLD)

func _draw_miniboss_bar() -> void:
	for e in game.enemies:
		if not is_instance_valid(e) or str(e.get_meta("rank", "normal")) != "miniboss":
			continue
		var life: int = maxi(0, int(e.get_meta("life", 0)))
		var max_l: int = maxi(1, int(e.get_meta("max_life", 1)))
		var bname: String = str(e.get_meta("boss_name", "MINI-BOSS"))
		var bar_w := 320.0
		var bx := 480.0 - bar_w * 0.5
		var by := 502.0
		draw_rect(Rect2(bx - 6, by - 20, bar_w + 12, 34), Color(0.06, 0.04, 0.12, 0.86))
		draw_rect(Rect2(bx - 6, by - 20, bar_w + 12, 34), CORAL, false, 2.0)
		draw_string(title, Vector2(bx, by - 4), "MINI-BOSS  •  %s" % bname, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, GOLD)
		label(bx + bar_w - 52, by - 4, "%d/%d" % [life, max_l], PAPER, 12)
		draw_rect(Rect2(bx, by + 2, bar_w, 8), EMPTY)
		var fill_w := bar_w * (float(life) / float(max_l))
		draw_rect(Rect2(bx, by + 2, fill_w, 8), CORAL)
		draw_rect(Rect2(bx, by + 2, fill_w, 2), Color(1.0, 0.78, 0.72))
		break

func _draw_keys() -> void:
	var attack_label := "SLASH" if game.is_mags() else ("BRAWL" if game.is_comet() else ("DAGGER" if game.is_bowman() else ("WHIP" if game.is_eva() else ("ORBIT" if game.is_kyubi() else "YO-YO"))))
	var keys := [[732, "J", attack_label], [799, "F1", "HERO"], [868, "F2", "TUNE"]]
	for key in keys:
		var x: int = key[0]
		var width := 25 if key[1].length() > 1 else 18
		draw_rect(Rect2(x, 12, width, 19), EDGE)
		draw_string(body_font, Vector2(x, 26), key[1], HORIZONTAL_ALIGNMENT_CENTER, width, 13, PAPER)
		label(x + width + 5, 26, key[2], DIM, 12)

const ROWS := ["yoyo", "bonk", "enemy", "toughness", "support"]
var tuning := false
var selecting_character := false
var row := 0
var char_cursor := 0

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_F1:
		selecting_character = not selecting_character
		if selecting_character:
			tuning = false
			char_cursor = game.Characters.index_of(game.character_id)
		get_viewport().set_input_as_handled()
		return
	if event.keycode == KEY_F2:
		tuning = not tuning
		if tuning:
			selecting_character = false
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
	match event.keycode:
		KEY_ESCAPE, KEY_ENTER:
			tuning = false
		KEY_BACKSPACE:
			game.damage = game.DEFAULT_DAMAGE.duplicate()
			game.set_enemy_hp_bonus(0)
		KEY_UP, KEY_DOWN:
			row = wrapi(row + (1 if event.keycode == KEY_DOWN else -1), 0, ROWS.size())
		KEY_LEFT, KEY_RIGHT:
			var delta_hp := 1 if event.keycode == KEY_RIGHT else -1
			var key: String = ROWS[row]
			if key == "toughness":
				game.set_enemy_hp_bonus(game.enemy_hp_bonus + delta_hp)
			elif key == "support":
				game.set_tuner_support(game.get_tuner_support_index() + delta_hp)
			else:
				game.damage[key] = clampi(game.damage[key] + delta_hp, 1, game.MAX_HP)
	get_viewport().set_input_as_handled()

func _draw_tuner() -> void:
	draw_rect(Rect2(0, 44, 960, 496), Color("0c071955"))
	draw_rect(Rect2(296, 80, 376, 322), Color("0a0618aa"))
	draw_rect(Rect2(292, 75, 376, 322), INK)
	draw_rect(Rect2(292, 75, 376, 3), GOLD)
	draw_string(title, Vector2(314, 105), "BALANCE", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, GOLD)
	label(595, 104, "PAUSED", DIM)
	var names := ["YO-YO", "BONK", "THUG HIT", "ENEMY HP", "SUPPORT"]
	var colors := [MINT, VIOLET, CORAL, GOLD, Color("9ec5ff")]
	for i in ROWS.size():
		var y := 120 + i * 39
		var key: String = ROWS[i]
		var toughness: bool = key == "toughness"
		var is_sup: bool = key == "support"
		var color: Color = colors[i]
		var value: int = 0
		var can_down := true
		var can_up := true
		if toughness:
			value = game.enemy_hp_bonus
			can_down = value > 0
			can_up = value < game.MAX_ENEMY_BONUS
		elif is_sup:
			value = game.get_tuner_support_index()
			can_down = true
			can_up = true
		else:
			value = game.damage[key]
			can_down = value > 1
			can_up = value < game.MAX_HP
		if i == row:
			draw_rect(Rect2(305, y, 350, 35), EMPTY)
			draw_rect(Rect2(305, y, 4, 35), color)
			label(536 if is_sup else 558, y + 23, "<", GOLD if can_down else EDGE, 16)
			label(638 if is_sup else 628, y + 23, ">", GOLD if can_up else EDGE, 16)
		label(318, y + 23, names[i], PAPER if i == row else DIM, 15)
		if toughness:
			# Show the bonus over each thug's authored HP, e.g. "+2".
			label(426, y + 23, "%d / %d HP" % [3 + value, 6 + value], DIM, 12)
			label(586, y + 23, "+%d HP" % value, color, 14)
		elif is_sup:
			var sup_text := "NONE"
			var sup_col := DIM
			if value == 1:
				sup_text = "ROSA x%d" % int(game.support.charges)
				sup_col = MINT
			elif value == 2:
				sup_text = "REAPER x%d" % int(game.lilreaper.charges)
				sup_col = Color("c4d8ff")
			elif value == 3:
				sup_text = "RAELIN x%d" % int(game.raelin.charges)
				sup_col = Color("ff8a7a")
			elif value == 4:
				sup_text = "RAYN x%d" % int(game.rayn.charges)
				sup_col = Color("8fd8ff")
			elif value == 5:
				sup_text = "EXA x%d" % int(game.exa.charges)
				sup_col = Color("ff9ac2")
			elif value == 6:
				sup_text = "SHYVER x%d" % int(game.shyver.charges)
				sup_col = Color("8ce8ff")
			elif value == 7:
				sup_text = "CORA x%d" % int(game.cora.charges)
				sup_col = Color("e476ff")
			elif value == 8:
				sup_text = "SABER x%d" % int(game.saber.charges)
				sup_col = Color("ffa84e")
			elif value == 9:
				sup_text = "J.C. x%d" % int(game.jc.charges)
				sup_col = Color("ff665e")
			elif value == 10:
				sup_text = "JES x%d" % int(game.jes.charges)
				sup_col = Color("66f0e0")
			elif value == 11:
				sup_text = "NOVA x%d" % int(game.nachtnova.charges)
				sup_col = Color("c284ff")
			elif value == 12:
				sup_text = "MANGO x%d" % int(game.mango.charges)
				sup_col = Color("f4c45c")
			elif value == 13:
				sup_text = "BONES x%d" % int(game.bones.charges)
				sup_col = Color("7eff8e")
			elif value == 14:
				sup_text = "TULCA x%d" % int(game.tulcavaryar.charges)
				sup_col = Color("b0e46e")
			elif value == 15:
				sup_text = "SYLAS x%d" % int(game.sylas.charges)
				sup_col = Color("88ffcf")
			elif value == 16:
				sup_text = "EMBER x%d" % int(game.ember_shade.charges)
				sup_col = Color("ff9a4a")
			label(552, y + 23, sup_text, sup_col, 13)
		else:
			for j in game.MAX_HP:
				slash(426 + j * 18, y + 12, 15, 11, color if j < value else EDGE)
			label(586, y + 23, "%d HP" % value, color, 14)
	label(317, 339, "Up / Down   Select        Left / Right   Adjust", PAPER, 14)
	label(317, 361, "Backspace   Defaults       F2   Resume", DIM)
	label(317, 381, "Changes last until you close the game.", DIM, 12)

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
	label(254, panel_y + panel_h - 22, "Tab   Quick-Switch in Gameplay        F1 / Esc   Close", DIM, 12)
