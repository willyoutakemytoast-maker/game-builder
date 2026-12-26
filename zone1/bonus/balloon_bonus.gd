extends Node2D
# BONUS ROUND: balloon pump race, played after each level's boss.
#
# The hero races that level's mini-boss and boss: every press of Attack or
# Special pumps air into the hero's balloon (holding does nothing). First
# balloon to pop wins. If it's the hero's, the reward is one extra life.
#
# The game owns the input: it calls step(dt, presses) every frame with the
# number of new presses, then reads finished() and player_won().
#
# Stand-in art: the club backdrop, the heroes' idle sheets, the bosses' own
# SpriteFrames, balloons drawn here with each face cropped from existing art.
# The owner's kit (backdrop, pump, balloon heads, pop sheet, pump cycles) can
# replace each piece on its own; see BONUS_ART below.

const Characters := preload("res://characters.gd")
const IdleFx := preload("res://idle_anim_fx.gd")

const W := 960.0
const H := 540.0
const FEET_Y := 452.0
const LANES := [250.0, 480.0, 710.0]   # rival, hero, rival
const BALLOON_Y := 226.0
const MIN_R := 14.0
const MAX_R := 92.0

const PRESSES_TO_POP := 34       # about 5 s of steady mashing
const LEAK_AFTER := 0.45         # stop pumping this long and air leaks out...
const LEAK_RATE := 0.06          # ...this much of a full balloon per second
const INTRO_TIME := 1.3
const COUNT_TIME := 2.4          # "3", "2", "1", "PUMP!"
const RESULT_TIME := 2.6
const TIME_LIMIT := 14.0         # a rival always pops before this

# Level 1's rivals. Later levels add their own entry (see level_rivals()).
const AXEL := {
	"name": "AXEL GRAVES",
	"frames": "res://Breaker/Breaker.tres",
	"idle": "vest_guard", "win": "rage_guard", "lose": "vest_stagger",
	"offset": Vector2(0, -82), "scale": 0.92, "face_left": true,
	"face_tex": "res://Breaker/art/vest_guard.png", "face_region": Rect2(84, 48, 36, 36),
	"color": Color("e0b03c"),
	"pace": 4.6,     # presses per second (Menoga 5.2: about 6.5 s to pop)
}
const MENOGA := {
	"name": "MENOGA",
	"frames": "res://Menoga/Menoga.tres",
	"idle": "guard", "win": "war_cry", "lose": "dizzy",
	"offset": Vector2(0, -84), "scale": 0.92, "face_left": true,
	"face_tex": "res://Menoga/art/Movement.png", "face_region": Rect2(80, 414, 38, 38),
	"color": Color("7fc03a"),
	"pace": 5.2,
}
const HERO_COLORS := {
	Characters.ENTER2CREDITS_ID: Color("e8e4f0"),
	Characters.MAGS_NOCTIS_ID: Color("d0384a"),
	Characters.COMET_ECLIPSE_ID: Color("5b6cff"),
	Characters.BOWMAN_ID: Color("f2d36b"),
	Characters.EVA_ID: Color("39e07a"),
	Characters.DARK_KYUBI_ID: Color("8e4fd8"),
}
const CLUB := preload("res://zone3/backdrop.png")
const GOLD := Color("ffcb78")
const MINT := Color("48efb8")


static func level_rivals(level: int) -> Array:
	match level:
		_:
			return [AXEL, MENOGA]


class Racer:
	var name := ""
	var is_hero := false
	var air := 0.0            # 0..1, pops at 1
	var popped := false
	var x := 0.0
	var color := Color.WHITE
	var face_tex: Texture2D
	var face_region := Rect2()
	var face_flip := false
	var pace := 5.0
	var next_press := 0.0
	var since_press := 99.0
	var pump := 0.0           # 1 right after a press, eases back to 0
	var sprite: Node2D
	var base_scale := 1.0
	var anims := {}
	# hero idle animation
	var idle_spec := {}


var racers: Array = []
var hero_racer: Racer
var state := "intro"
var t := 0.0
var pump_t := 0.0
var winner: Racer = null
var shreds: Array = []
var rng := RandomNumberGenerator.new()
var title := FontVariation.new()
var body := ThemeDB.fallback_font


func setup(hero_id: String, rivals: Array, seed_value: int = -1) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	title.base_font = body
	title.variation_embolden = 1.0
	title.variation_transform = Transform2D(Vector2.RIGHT, Vector2(-0.18, 1), Vector2.ZERO)
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	var order := [rivals[0], {"hero": hero_id}, rivals[1]]
	for i in 3:
		var r := Racer.new()
		r.x = LANES[i]
		var d: Dictionary = order[i]
		if d.has("hero"):
			_setup_hero(r, hero_id)
			hero_racer = r
		else:
			_setup_rival(r, d)
			r.face_flip = i == 0    # the left rival looks toward the middle
		racers.append(r)
	state = "intro"
	t = 0.0


func _setup_hero(r: Racer, hero_id: String) -> void:
	var info: Dictionary = Characters.get_by_id(hero_id)
	r.is_hero = true
	r.name = str(info.get("hud_name", "YOU"))
	r.color = HERO_COLORS.get(hero_id, Color.WHITE)
	_set_face(r, info["portrait_texture"], info["portrait_region"])
	var s := Sprite2D.new()
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if IdleFx.IDLE_SPECS.has(hero_id):
		r.idle_spec = IdleFx.IDLE_SPECS[hero_id]
		s.texture = r.idle_spec["tex"]
		s.hframes = 3
		s.vframes = 2
		s.offset = r.idle_spec["offset"]
	r.base_scale = float(IdleFx.CHARACTER_VISUAL_SCALES.get(hero_id, 1.0)) * 1.25
	s.position = Vector2(r.x, FEET_Y)
	add_child(s)
	r.sprite = s


func _setup_rival(r: Racer, d: Dictionary) -> void:
	r.name = str(d["name"])
	r.color = d["color"]
	r.pace = float(d["pace"])
	_set_face(r, load(str(d["face_tex"])), d["face_region"])
	r.anims = {"idle": d["idle"], "win": d["win"], "lose": d["lose"]}
	var s := AnimatedSprite2D.new()
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.sprite_frames = load(str(d["frames"]))
	s.offset = d["offset"]
	s.flip_h = r.x < 480.0      # sheets face left; the left rival faces right
	s.position = Vector2(r.x, FEET_Y)
	s.play(StringName(str(d["idle"])))
	add_child(s)
	r.sprite = s
	r.base_scale = float(d["scale"])
	r.next_press = rng.randf_range(0.0, 1.0 / r.pace)


func _set_face(r: Racer, tex: Texture2D, region: Rect2) -> void:
	var m := _masked_face(tex, region)
	if m != null:
		r.face_tex = m
		r.face_region = Rect2(Vector2.ZERO, m.get_size())
	else:
		r.face_tex = tex            # no pixel access (headless): plain crop
		r.face_region = region


# The face crop, faded to a soft circle so it prints onto the balloon.
static func _masked_face(tex: Texture2D, region: Rect2) -> Texture2D:
	var src: Image = tex.get_image() if tex != null else null
	if src == null or src.is_empty():
		return null
	if src.is_compressed():
		src.decompress()
	var img := src.get_region(Rect2i(region))
	img.convert(Image.FORMAT_RGBA8)
	var c := Vector2(img.get_width(), img.get_height()) * 0.5
	var rad := minf(c.x, c.y)
	for y in img.get_height():
		for x in img.get_width():
			var d := (Vector2(x + 0.5, y + 0.5) - c).length() / rad
			var a := clampf((1.0 - d) / 0.22, 0.0, 1.0)
			var px := img.get_pixel(x, y)
			px.a *= a
			img.set_pixel(x, y, px)
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- the race

func step(dt: float, presses: int) -> void:
	t += dt
	match state:
		"intro":
			if t >= INTRO_TIME:
				state = "count"
				t = 0.0
		"count":
			if t >= COUNT_TIME:
				state = "pump"
				t = 0.0
				pump_t = 0.0
		"pump":
			pump_t += dt
			for i in presses:
				_press(hero_racer)
			for r in racers:
				if r != hero_racer:
					_step_rival(r, dt)
				r.since_press += dt
				if r.since_press > LEAK_AFTER and not r.popped:
					r.air = maxf(0.0, r.air - LEAK_RATE * dt)
			for r in racers:
				if r.air >= 1.0 and winner == null:
					_pop(r)
			if winner == null and pump_t >= TIME_LIMIT:
				# Safety net: the strongest rival's balloon goes.
				var best: Racer = null
				for r in racers:
					if r != hero_racer and (best == null or r.air > best.air):
						best = r
				_pop(best)
		"result":
			for r in racers:
				if r != winner:
					r.air = maxf(0.25, r.air - 0.45 * dt)
			if t >= RESULT_TIME:
				state = "done"
	for r in racers:
		r.pump = maxf(0.0, r.pump - dt * 6.0)
		_animate(r, dt)
	for s in shreds:
		s["v"] = s["v"] + Vector2(0, 520.0) * dt
		s["p"] = s["p"] + s["v"] * dt
		s["a"] = s["a"] + s["w"] * dt
		s["life"] = s["life"] - dt
	shreds = shreds.filter(func(s): return s["life"] > 0.0)
	queue_redraw()


func _press(r: Racer) -> void:
	if r.popped:
		return
	r.air = minf(1.0, r.air + 1.0 / float(PRESSES_TO_POP))
	r.since_press = 0.0
	r.pump = 1.0


func _step_rival(r: Racer, dt: float) -> void:
	r.next_press -= dt
	while r.next_press <= 0.0:
		_press(r)
		# Steady pace with a little human wobble.
		r.next_press += rng.randf_range(0.75, 1.25) / r.pace


func _pop(r: Racer) -> void:
	r.popped = true
	winner = r
	state = "result"
	t = 0.0
	var c := Vector2(r.x, BALLOON_Y)
	for i in 26:
		var a := rng.randf() * TAU
		var sp := rng.randf_range(160.0, 420.0)
		shreds.append({
			"p": c + Vector2.from_angle(a) * MAX_R * 0.5,
			"v": Vector2.from_angle(a) * sp + Vector2(0, -120),
			"a": rng.randf() * TAU, "w": rng.randf_range(-12.0, 12.0),
			"life": rng.randf_range(0.6, 1.1),
			"col": r.color if i % 3 != 0 else [GOLD, MINT, Color("ff5d8f")][i % 9 / 3],
			"size": rng.randf_range(4.0, 9.0),
		})
	for o in racers:
		if o.sprite is AnimatedSprite2D:
			var key := "win" if o == winner else "lose"
			var anim := StringName(str(o.anims[key]))
			if o.sprite.sprite_frames.has_animation(anim):
				o.sprite.play(anim)


func _animate(r: Racer, _dt: float) -> void:
	if not is_instance_valid(r.sprite):
		return
	# Stand-in pumping: squash down on each press.
	var sq := r.pump * 0.12
	var hop := 0.0
	if state == "result" and r == winner and r.is_hero:
		hop = absf(sin(t * 9.0)) * 18.0 * maxf(0.0, 1.0 - t / 1.6)
	r.sprite.scale = Vector2(r.base_scale * (1.0 + sq * 0.5), r.base_scale * (1.0 - sq))
	r.sprite.position = Vector2(r.x, FEET_Y - hop)
	if r.is_hero and not r.idle_spec.is_empty():
		(r.sprite as Sprite2D).frame = _idle_frame(r.idle_spec, t + pump_t)


func _idle_frame(spec: Dictionary, at: float) -> int:
	var loop: Array = spec["loop"]
	var total := 0.0
	for s in loop:
		total += float(s[1])
	var tt := fmod(at, maxf(total, 0.01))
	for s in loop:
		if tt < float(s[1]):
			return int(s[0])
		tt -= float(s[1])
	return int(loop[0][0])


func finished() -> bool:
	return state == "done"


func player_won() -> bool:
	return winner != null and winner == hero_racer


func racing() -> bool:
	return state == "pump"


# Test helper: end the round now with the given result.
func force_result(hero_wins: bool) -> void:
	if winner != null:
		state = "done"
		return
	var r: Racer = hero_racer if hero_wins else racers[2]
	r.air = 1.0
	_pop(r)
	state = "done"


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	# Stand-in backdrop: the club, dark, three spotlights on three podiums.
	draw_texture_rect_region(CLUB, Rect2(0, 0, W, H), Rect2(1600, 0, W, 496))
	draw_rect(Rect2(0, 0, W, H), Color(0.03, 0.0, 0.06, 0.72))
	for x in LANES:
		var cone := PackedVector2Array([Vector2(x - 26, 0), Vector2(x + 26, 0), Vector2(x + 120, FEET_Y + 6), Vector2(x - 120, FEET_Y + 6)])
		draw_colored_polygon(cone, Color(1.0, 0.92, 0.7, 0.07))
		draw_set_transform(Vector2(x, FEET_Y + 4), 0.0, Vector2(1.0, 0.22))
		draw_circle(Vector2.ZERO, 110.0, Color(1.0, 0.9, 0.6, 0.16))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_rect(Rect2(x - 92, FEET_Y + 4, 184, 14), Color("2a1836"))
		draw_rect(Rect2(x - 92, FEET_Y + 4, 184, 3), Color("6b3f7a"))
	_neon(Vector2(0, 58), "BONUS ROUND", 38, Color("ff5d8f"))
	for r in racers:
		_draw_pump(r)
		if not r.popped:
			_draw_balloon(r)
		var name_col: Color = GOLD if r.is_hero else Color(0.85, 0.82, 0.92)
		draw_string(title, Vector2(r.x - 100, FEET_Y + 44), r.name, HORIZONTAL_ALIGNMENT_CENTER, 200, 15, name_col)
		_draw_meter(r)
	for s in shreds:
		var k: float = clampf(float(s["life"]) / 0.4, 0.0, 1.0)
		draw_set_transform(s["p"], s["a"], Vector2.ONE)
		var z: float = s["size"]
		draw_rect(Rect2(-z, -z * 0.4, z * 2.0, z * 0.8), Color(s["col"], k))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_banner()


func _balloon_r(r: Racer) -> float:
	return lerpf(MIN_R, MAX_R, sqrt(r.air))


func _draw_balloon(r: Racer) -> void:
	var rad := _balloon_r(r)
	var strain := clampf((r.air - 0.78) / 0.22, 0.0, 1.0)
	var shake := Vector2(sin(t * 61.0), cos(t * 53.0)) * 3.0 * strain if state == "pump" else Vector2.ZERO
	var c := Vector2(r.x, BALLOON_Y + (MAX_R - rad) * 0.9) + shake
	var stretch := Vector2(1.0 + r.pump * 0.05 + strain * 0.05, 1.08 - r.pump * 0.04)
	# hose from the pump to the knot
	var nozzle := Vector2(r.x + 74, FEET_Y - 64)
	var knot := c + Vector2(0, rad * stretch.y + 6)
	var pts := PackedVector2Array()
	for i in 13:
		var u := i / 12.0
		var mid := Vector2((nozzle.x + knot.x) * 0.5 + 30, maxf(nozzle.y, knot.y) + 40)
		pts.append(nozzle.lerp(mid, u).lerp(mid.lerp(knot, u), u))
	draw_polyline(pts, Color("1a1020"), 5.0)
	draw_polyline(pts, Color("4a3550"), 3.0)
	# balloon body
	draw_set_transform(c, 0.0, stretch)
	draw_circle(Vector2.ZERO, rad + 3.0, Color(0.05, 0.02, 0.08))
	draw_circle(Vector2.ZERO, rad, r.color.darkened(0.25))
	draw_circle(Vector2(0, -rad * 0.06), rad * 0.9, r.color)
	# the face, printed on the balloon
	var fs := rad * 1.15
	var src := r.face_region
	var dst := Rect2(-fs * 0.5, -fs * 0.55, fs, fs)
	if r.face_flip:
		draw_set_transform(c, 0.0, Vector2(-stretch.x, stretch.y))
	draw_texture_rect_region(r.face_tex, dst, src, Color(1, 1, 1, 0.92))
	draw_set_transform(c, 0.0, stretch)
	draw_circle(Vector2(-rad * 0.42, -rad * 0.5), rad * 0.16, Color(1, 1, 1, 0.55))
	draw_circle(Vector2(-rad * 0.22, -rad * 0.66), rad * 0.07, Color(1, 1, 1, 0.45))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var kn := PackedVector2Array([knot + Vector2(-6, 4), knot + Vector2(6, 4), knot + Vector2(0, -6)])
	draw_colored_polygon(kn, r.color.darkened(0.3))


func _draw_pump(r: Racer) -> void:
	var base := Vector2(r.x + 74, FEET_Y)
	var push := r.pump * 18.0
	draw_rect(Rect2(base.x - 22, base.y - 6, 44, 8), Color("1a1020"))
	draw_rect(Rect2(base.x - 9, base.y - 70, 18, 66), Color("1a1020"))
	draw_rect(Rect2(base.x - 7, base.y - 68, 14, 62), Color("b23a48"))
	draw_rect(Rect2(base.x - 7, base.y - 68, 4, 62), Color("e0606e"))
	var top := base.y - 70 - 26 + push
	draw_rect(Rect2(base.x - 2, top, 4, base.y - 70 - top), Color("c9c3d6"))
	draw_rect(Rect2(base.x - 20, top - 6, 40, 8), Color("1a1020"))
	draw_rect(Rect2(base.x - 18, top - 5, 36, 5), GOLD)


func _draw_meter(r: Racer) -> void:
	var x := r.x - 60
	var y := FEET_Y + 54
	draw_rect(Rect2(x, y, 120, 8), Color(0.05, 0.02, 0.08, 0.9))
	draw_rect(Rect2(x + 1, y + 1, 118 * r.air, 6), r.color if not r.popped else GOLD)


func _draw_banner() -> void:
	var cx := 0.0
	if state != "pump" or pump_t < 0.6:
		draw_rect(Rect2(0, 82, W, 104), Color(0.02, 0.0, 0.04, 0.62))
	match state:
		"intro":
			var k := clampf(t / 0.3, 0.0, 1.0)
			_shadow_text(Vector2(cx, 118), "POP YOUR BALLOON FIRST", 24, Color(1, 1, 1, k))
			_shadow_text(Vector2(cx, 146), "Win an extra life", 16, Color(MINT, k), body)
		"count":
			var n := int(t / (COUNT_TIME / 4.0))
			var label: String = ["3", "2", "1", "PUMP!"][clampi(n, 0, 3)]
			var f := fmod(t, COUNT_TIME / 4.0) / (COUNT_TIME / 4.0)
			_shadow_text(Vector2(cx, 140), label, int(lerpf(64.0, 44.0, f)), Color(GOLD, 1.0 - f * 0.4))
			_shadow_text(Vector2(cx, 172), "Mash ATTACK", 14, Color(1, 1, 1, 0.8), body)
		"pump":
			if pump_t < 0.6:
				_shadow_text(Vector2(cx, 140), "PUMP!", 44, Color(GOLD, 1.0 - pump_t / 0.6))
		"result", "done":
			if winner == hero_racer:
				_shadow_text(Vector2(cx, 118), "YOU WIN!", 40, GOLD)
				_shadow_text(Vector2(cx, 150), "+1 LIFE", 22, MINT)
			elif winner != null:
				_shadow_text(Vector2(cx, 118), winner.name + " WINS", 34, Color("ff5d8f"))
				_shadow_text(Vector2(cx, 150), "No bonus this time", 16, Color(1, 1, 1, 0.8), body)


func _shadow_text(pos: Vector2, s: String, size: int, col: Color, font: Font = null) -> void:
	var f: Font = font if font != null else title
	draw_string(f, pos + Vector2(0, 3), s, HORIZONTAL_ALIGNMENT_CENTER, W, size, Color(0, 0, 0, col.a * 0.8))
	draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_CENTER, W, size, col)


func _neon(pos: Vector2, s: String, size: int, col: Color) -> void:
	var flick := 0.85 + 0.15 * sin(t * 13.0) * sin(t * 3.1)
	for g in [6, 3]:
		draw_string(title, pos, s, HORIZONTAL_ALIGNMENT_CENTER, W, size, Color(col, 0.12 * flick))
		draw_string(title, pos + Vector2(g * 0.3, 0), s, HORIZONTAL_ALIGNMENT_CENTER, W, size, Color(col, 0.10 * flick))
	draw_string(title, pos, s, HORIZONTAL_ALIGNMENT_CENTER, W, size, Color(col.lightened(0.35), flick))
