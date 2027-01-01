extends AnimatedSprite2D
# Plays the six heroes' reactions to Menoga's attacks (Menoga-Six kit).
#
# Lives under the player's foot root (the actor). While a reaction plays, the
# normal hero sprite, weapon and effects are hidden; they come back after
# get_up, cancel, death or a stage change. Frames are set by hand from the
# timelines below so the game's manual stepping stays deterministic.
#
# Knockdown reactions move the feet away from Menoga along the ground; the
# Orc Toss carries the hero at Reactions.carry() and throws along
# Reactions.fall(). This script never writes HP: the game applies damage.

const R := preload("res://hero_reactions/reaction.gd")
const HERO_KEYS := {
	"enter2credits": "Enter2Credits",
	"mags_noctis": "Mags",
	"comet_eclipse": "Comet-Eclipse",
	"bowman": "Bowman",
	"e_va": "E-Va",
	"dark_kyubi": "Kyubi",
}
# clip -> [[tile, seconds], ...] then the push away from Menoga (px) and arc height (px).
const TIMELINES := {
	"jab": {"tiles": [[0, 0.22]], "push": 10.0, "arc": 0.0, "down": false},
	"cross": {"tiles": [[1, 0.24]], "push": 14.0, "arc": 0.0, "down": false},
	"hammer": {"tiles": [[1, 0.10], [8, 0.14]], "push": 28.0, "arc": 0.0, "down": true},
	"backhand": {"tiles": [[2, 0.12], [3, 0.11], [8, 0.16]], "push": 98.0, "arc": 0.0, "down": true},
	"bull_rush": {"tiles": [[3, 0.08], [7, 0.19], [8, 0.21]], "push": 250.0, "arc": 60.0, "down": true},
	"earthbreaker": {"tiles": [[3, 0.10], [8, 0.19]], "push": 38.0, "arc": 0.0, "down": true},
	# Level 4 (Lemon kit): the Sour reaction, each hero's own 4-frame strip
	# (Level4/heroes/<Hero>.png) played once at 8.33 fps. Negative tiles = sour frames.
	"sour": {"tiles": [[-1, 0.12], [-2, 0.12], [-3, 0.12], [-4, 0.12]], "push": 0.0, "arc": 0.0, "down": false},
	# Level 5 (Butter kit): skid on a slick (0.64 s) and the slip (1 s), from each
	# hero's Level5/heroes/<Hero>.png (4 x 2). Tiles -11..-18 = butter frames 0..7.
	"skid": {"tiles": [[-11, 0.107], [-12, 0.107], [-11, 0.107], [-12, 0.107], [-11, 0.107], [-12, 0.107]], "push": 0.0, "arc": 0.0, "down": false, "free": true},
	# Level 8: every hero throws a perfect muffin (Level8/boss/<hero>_toss.png,
	# 4 x 1 at 8 fps; the hand opens on the third frame, at 0.25 s). Tiles -21..-24.
	"toss": {"tiles": [[-21, 0.125], [-22, 0.125], [-23, 0.125], [-24, 0.125]], "push": 0.0, "arc": 0.0, "down": false, "free": true},
	# Snap's camera flash (FLASH_STUN 0.57 s): the dazed loop twice. Feedback's
	# cable and the Collector's hook: the pulled stumble once. Kane's strips in
	# hero_reactions/moves/<hero>_dazed.png and _pulled.png (4 x 1). Tiles -31..-34, -41..-44.
	"dazed": {"tiles": [[-31, 0.071], [-32, 0.071], [-33, 0.071], [-34, 0.071], [-31, 0.071], [-32, 0.071], [-33, 0.071], [-34, 0.073]], "push": 0.0, "arc": 0.0, "down": false, "free": true},
	"pulled": {"tiles": [[-41, 0.09], [-42, 0.09], [-43, 0.1], [-44, 0.12]], "push": 0.0, "arc": 0.0, "down": false, "free": true},
	"slip": {"tiles": [[-11, 0.111], [-12, 0.111], [-13, 0.111], [-14, 0.111], [-15, 0.222], [-16, 0.111], [-17, 0.111], [-18, 0.111]], "push": 0.0, "arc": 0.0, "down": false, "free": true},
}
const SOUR_CELL := Vector2(192, 160)
const DOWN_HOLD := 0.45
const GET_UP := [[10, 0.17], [11, 0.18]]
# Kane's optional per-hero get-up (hero_reactions/moves/<hero>_getup.png, 4 cells):
# same 0.35 s total, ending on the hero's exact guard pose.
const GETUP_STRIP := [0.10, 0.10, 0.08, 0.07]
const FLIGHT := 0.62
const TOSS_TRAVEL := 275.0

var game: Node = null
var hero_key := ""
var _frames_cache := {}
var mode := ""            # "", "hit", "down", "get_up", "held", "flight"
var clip := ""
var t := 0.0
var dir := 1.0            # push direction along x
var _start_x := 0.0
var _hidden := {}         # actor child -> visible before the reaction
var _release_foot := Vector2.ZERO
var _mirror := false
var _prev_ground := Vector2.ZERO
var _boss: Sprite2D = null
var _held_frame := -1


func setup(host: Node) -> void:
	game = host
	visible = false
	centered = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func active() -> bool:
	return mode != ""


# True while the hero must not move or attack. "move" (dash / dash attack) is
# driven by the game's own dash code, which handles its input itself.
func locks_input() -> bool:
	return mode in ["hit", "down", "get_up", "held", "flight"]


# Dash and dash attack: Kane's hero_reactions/moves/<hero>_dash.png and
# _dash_attack.png (4 x 1, 192 x 160, feet 96,144, facing right). The game picks
# the frame; this only shows it in place of the hero sprite.
func show_move(c: StringName, f: int, face_left: bool) -> bool:
	if mode != "" and mode != "move":
		return false
	if not has_clip(c):
		return false
	mode = "move"
	clip = str(c)
	flip_h = face_left
	_hide_hero()
	visible = true
	position = Vector2(0, -64)
	rotation = 0.0
	animation = c
	frame = clampi(f, 0, 3)
	return true


func end_move() -> void:
	if mode == "move":
		_finish()


func carried_or_flying() -> bool:
	return mode == "held" or mode == "flight"


func _key() -> String:
	return str(HERO_KEYS.get(str(game.character_id), ""))


func _ensure_frames() -> bool:
	var k := _key()
	if k.is_empty():
		return false
	if not _frames_cache.has(k):
		_frames_cache[k] = R.build(k)
		_add_sour(_frames_cache[k], k)
		_add_butter(_frames_cache[k], k)
		_add_toss(_frames_cache[k], k)
		_add_move(_frames_cache[k], k, &"dazed")
		_add_move(_frames_cache[k], k, &"pulled")
		_add_move(_frames_cache[k], k, &"getup")
		_add_move(_frames_cache[k], k, &"dash")
		_add_move(_frames_cache[k], k, &"dash_attack")
	if hero_key != k:
		hero_key = k
		sprite_frames = _frames_cache[k]
	var vs: Dictionary = game.IdleAnimFx.CHARACTER_VISUAL_SCALES
	var sc := float(vs.get(str(game.character_id), 1.0))
	scale = Vector2(sc, sc)
	return true


func has_toss() -> bool:
	# Load the hero's frames first (like has_clip): the very first toss in a fresh
	# game used to find no frames yet and silently not play.
	return _ensure_frames() and sprite_frames.has_animation(&"toss")


# Each hero's muffin-throw sheet, and the hand at release (from the feet, facing
# right, in sheet pixels) where the muffin leaves it.
const TOSS := {
	"Enter2Credits": ["credits_toss", Vector2(50, -83)], "Mags": ["mags_toss", Vector2(42, -81)],
	"Kyubi": ["kyubi_toss", Vector2(51, -92)], "Comet-Eclipse": ["comet_toss", Vector2(52, -88)],
	"Bowman": ["bowman_toss", Vector2(56, -91)], "E-Va": ["eva_toss", Vector2(46, -85)],
}
const TOSS_RELEASE := 0.25


# Where the muffin leaves the hand, from the feet, in world pixels.
func toss_hand(face: float) -> Vector2:
	var k := _key()
	var off: Vector2 = TOSS[k][1] if TOSS.has(k) else Vector2(38, -76)
	var s := global_scale.y if is_inside_tree() else 1.0
	return Vector2(off.x * face, off.y) * s


func _add_toss(frames: SpriteFrames, k: String) -> void:
	if not TOSS.has(k):
		return
	var path := "res://Level8/boss/%s.png" % TOSS[k][0]
	if not ResourceLoader.exists(path) or frames.has_animation(&"toss"):
		return
	var sheet: Texture2D = load(path)
	frames.add_animation(&"toss")
	frames.set_animation_loop(&"toss", false)
	for i in 4:
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(i * 192, 0, 192, 160)
		at.filter_clip = true
		frames.add_frame(&"toss", at)


func has_clip(c: StringName) -> bool:
	return _ensure_frames() and sprite_frames.has_animation(c)


func _add_move(frames: SpriteFrames, k: String, c: StringName) -> void:
	if not TOSS.has(k) or frames.has_animation(c):
		return
	var prefix: String = str(TOSS[k][0]).trim_suffix("_toss")
	var path := "res://hero_reactions/moves/%s_%s.png" % [prefix, c]
	if not ResourceLoader.exists(path):
		return
	var sheet: Texture2D = load(path)
	frames.add_animation(c)
	frames.set_animation_loop(c, false)
	for i in 4:
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(i * 192, 0, 192, 160)
		at.filter_clip = true
		frames.add_frame(c, at)


func _add_butter(frames: SpriteFrames, k: String) -> void:
	var path := "res://Level5/heroes/%s.png" % k
	if not ResourceLoader.exists(path) or frames.has_animation(&"butter"):
		return
	var sheet: Texture2D = load(path)
	frames.add_animation(&"butter")
	frames.set_animation_loop(&"butter", false)
	for i in 8:
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(i % 4 * SOUR_CELL.x, floori(i / 4.0) * SOUR_CELL.y, SOUR_CELL.x, SOUR_CELL.y)
		at.filter_clip = true
		frames.add_frame(&"butter", at)


func _add_sour(frames: SpriteFrames, k: String) -> void:
	var path := "res://Level4/heroes/%s.png" % k
	if not ResourceLoader.exists(path) or frames.has_animation(&"sour"):
		return
	var sheet: Texture2D = load(path)
	frames.add_animation(&"sour")
	frames.set_animation_loop(&"sour", false)
	for i in 4:
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(i * SOUR_CELL.x, 0, SOUR_CELL.x, SOUR_CELL.y)
		at.filter_clip = true
		frames.add_frame(&"sour", at)


# Show one source tile (0..11) using whichever generated clip contains it;
# -1..-4 are the Sour strip's frames.
func _tile(tile: int) -> void:
	if tile <= -31:
		var mc := &"pulled" if tile <= -41 else &"dazed"
		if sprite_frames != null and sprite_frames.has_animation(mc):
			animation = mc
			frame = (-tile - 41) if tile <= -41 else (-tile - 31)
		return
	if tile <= -21:
		if sprite_frames != null and sprite_frames.has_animation(&"toss"):
			animation = &"toss"
			frame = -tile - 21
		return
	if tile <= -11:
		if sprite_frames != null and sprite_frames.has_animation(&"butter"):
			animation = &"butter"
			frame = -tile - 11
		return
	if tile < 0:
		if sprite_frames != null and sprite_frames.has_animation(&"sour"):
			animation = &"sour"
			frame = -tile - 1
		return
	for c in R.CLIPS:
		var cells: Array = R.CLIPS[c]
		var i := cells.find(tile)
		if i >= 0:
			animation = c
			frame = i
			return


func _hide_hero() -> void:
	if not _hidden.is_empty():
		return
	for c in game.actor.get_children():
		if c == self or c == game.player_shadow or not (c is CanvasItem):
			continue
		_hidden[c] = c.visible
		c.visible = false


func _show_hero() -> void:
	for c in _hidden:
		if is_instance_valid(c):
			c.visible = _hidden[c]
	_hidden.clear()


# Faces the hit source: the art faces right toward a left-facing Menoga.
func _face(from_x: float) -> void:
	flip_h = game.feet.x > from_x
	dir = 1.0 if game.feet.x >= from_x else -1.0


# --------------------------------------------------------- confirmed hits

func play_hit(c: String, from_x: float) -> bool:
	if not TIMELINES.has(c) or not _ensure_frames():
		return false
	if carried_or_flying():
		return false
	# A new contact may interrupt a preceding recoil.
	clip = c
	mode = "hit"
	t = 0.0
	_face(from_x)
	_start_x = game.feet.x
	_hide_hero()
	visible = true
	position = Vector2(0, -64)
	rotation = 0.0
	_tile(int(TIMELINES[c]["tiles"][0][0]))
	return true


# --------------------------------------------------------- Orc Toss

func begin_hold(boss: Sprite2D) -> bool:
	if not _ensure_frames():
		return false
	_boss = boss
	mode = "held"
	t = 0.0
	_mirror = boss.flip_h
	flip_h = boss.flip_h
	_hide_hero()
	visible = true
	return true


# playback_frame: Menoga's Orc Toss playback frame 1..7.
func hold_step(playback_frame: int) -> void:
	if mode != "held" or not is_instance_valid(_boss):
		return
	_held_frame = playback_frame
	var foot: Vector2 = _boss.position
	var sc: float = _boss.scale.y
	var off: Vector2 = R.carry(clampi(playback_frame, 0, 7), _mirror) * sc
	# Feet (shadow, lane) stay on the ground just behind her; drawn behind her hands.
	game.feet = Vector2(foot.x + off.x, foot.y - 1.0)
	game.refresh()
	global_position = foot + off
	_tile(R.grabbed_pose(playback_frame))


func begin_throw() -> void:
	if mode != "held" or not is_instance_valid(_boss):
		return
	mode = "flight"
	t = 0.0
	z_index = 2               # the flying hero draws in front
	_release_foot = _boss.position
	_prev_ground = game.feet
	_tile(7)


# Held up in front (Breaker's headbutt): grabbed pose, feet on the ground facing him.
func begin_front_hold(boss: Sprite2D) -> bool:
	if not _ensure_frames():
		return false
	_boss = boss
	mode = "held"
	t = 0.0
	flip_h = boss.flip_h
	_hide_hero()
	visible = true
	position = Vector2(0, -64)
	_tile(4)
	return true


func cancel_hold() -> void:
	if mode == "held":
		_finish()


# --------------------------------------------------------- stepping

func step(dt: float) -> void:
	if mode == "":
		return
	t += dt
	match mode:
		"hit":
			_step_hit()
		"down":
			_tile(9)
			position = Vector2(0, -64)
			if t >= DOWN_HOLD:
				mode = "get_up"
				t = 0.0
		"get_up":
			position = Vector2(0, -64)
			if sprite_frames != null and sprite_frames.has_animation(&"getup"):
				var acc := 0.0
				for i in GETUP_STRIP.size():
					acc += float(GETUP_STRIP[i])
					if t < acc:
						animation = &"getup"
						frame = i
						return
				_finish()
			elif t < GET_UP[0][1]:
				_tile(GET_UP[0][0])
			elif t < GET_UP[0][1] + GET_UP[1][1]:
				_tile(GET_UP[1][0])
			else:
				_finish()
		"flight":
			_step_flight()


func _step_hit() -> void:
	var tl: Dictionary = TIMELINES[clip]
	var tiles: Array = tl["tiles"]
	var total := 0.0
	for e in tiles:
		total += float(e[1])
	var acc := 0.0
	var shown := int(tiles[tiles.size() - 1][0])
	for e in tiles:
		acc += float(e[1])
		if t < acc:
			shown = int(e[0])
			break
	_tile(shown)
	var u := clampf(t / total, 0.0, 1.0)
	var bounds: Vector2 = game.wave_bounds()
	if not bool(tl.get("free", false)):      # skid/slip: the game moves the feet
		game.feet.x = clampf(_start_x + dir * float(tl["push"]) * u, bounds.x, bounds.y)
	var lift := 4.0 * float(tl["arc"]) * u * (1.0 - u)
	position = Vector2(0, -64 - lift / maxf(0.2, get_parent().scale.y if get_parent() else 1.0))
	if t >= total:
		if bool(tl["down"]):
			mode = "down"
			t = 0.0
		else:
			_finish()


func _step_flight() -> void:
	var u := clampf(t / FLIGHT, 0.0, 1.0)
	var sc: float = game.depth_scale(_release_foot.y)
	var off: Vector2 = R.fall(u, TOSS_TRAVEL)
	if _mirror:
		off.x = -off.x
	var bounds: Vector2 = game.wave_bounds()
	var ground_x := clampf(_release_foot.x + off.x * sc, bounds.x, bounds.y)
	game.feet = Vector2(ground_x, _release_foot.y)
	game.refresh()
	var center := Vector2(ground_x, _release_foot.y + off.y * sc)
	global_position = center
	_tile(7 if u < 0.56 else 8)
	game.boss_toss_swept(_prev_ground, game.feet)
	_prev_ground = game.feet
	if u >= 1.0:
		mode = "down"
		t = 0.0
		z_index = 0
		position = Vector2(0, -64)
		_tile(9)
		game.boss_toss_landed()     # may defeat the hero, which cancels this reaction


func _finish() -> void:
	mode = ""
	z_index = 0
	clip = ""
	t = 0.0
	visible = false
	position = Vector2(0, -64)
	_boss = null
	_show_hero()


# Death, restart, stage change or hero switch: drop everything at once.
func cancel() -> void:
	if mode != "" or not _hidden.is_empty():
		_finish()
