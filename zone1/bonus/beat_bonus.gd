extends Node2D
# BONUS ROUND, Level 2: "Drop the Beat" (Mark, 2026-12-28). A rhythm round on
# the club stage after the boss, before the hero goes in. Same three podiums
# and lineup as the balloon race.
#
# Mark's rule: simple enough to work on a phone. So there are two buttons and
# nothing else: gold notes are ATK, blue notes are SP, the same colours as the
# phone's buttons. Notes slide along one light bar to a target ring; tap the
# matching button as a note reaches it. Notes come slowly and wide apart and
# the timing is generous. A tap with no note near the ring breaks the streak,
# so mashing doesn't work. Best streak wins (hits break ties); the reward is
# one extra life, as in the balloon race.
#
# The game owns the input: it calls step(dt, atk_taps, sp_tapped) every frame,
# then reads finished() and player_won(), the same as BalloonBonus.

const BalloonBonus := preload("res://bonus/balloon_bonus.gd")
const Characters := preload("res://characters.gd")

const W := 960.0
const PODIUMS := BalloonBonus.PODIUMS
const FOOT_Y := BalloonBonus.FOOT_Y
const FOOT_LEFT := BalloonBonus.FOOT_LEFT

const BPM := 100.0
const BEAT := 60.0 / BPM
const LEAD_BEATS := 4                # one bar of music before the first note
const NOTE_COUNT := 30               # about 32 s of notes
const TRAVEL := 2.2                  # seconds a note takes from the bar's right end to the ring
const PERFECT := 0.10                # +- seconds
const GOOD := 0.20
const STRAY := 0.30                  # a tap further than this from any note is a stray
const TOUCH_LATENCY := 0.06          # phone taps land a little late; allowed for on touch
const INTRO_TIME := 1.3
const COUNT_TIME := 2.4
const RESULT_TIME := 2.8
const HIT_FPS := 10.0
const MISS_FPS := 6.0

const BAR_Y := 132.0                 # the light bar the notes ride on
const RING_X := 120.0
const BAR_END_X := 900.0

const GOLD := Color("ffcf6a")        # ATK button colour on the phone
const BLUE := Color("7fe7ff")        # SP button colour on the phone
const MINT := Color("48efb8")
const PINK := Color("ff5d8f")

# Rivals: kit key, name on screen, chance to hit each note.
const AXEL := {"key": "Axel", "name": "AXEL GRAVES", "skill": 0.80}
const MENOGA := {"key": "Menoga", "name": "MENOGA", "skill": 0.86}

const ART_DIR := "res://bonus/beat/"
const DANCE_DIR := "res://bonus/beat/dance/"

static var force_on := false          # tests: run even before Kane's art is in
static var touch_input := false       # phones: taps land a little late (set in setup)


class Dancer:
	var key := ""
	var name := ""
	var is_hero := false
	var skill := 0.8
	var slot := 0
	var foot := Vector2.ZERO
	var cell := Vector2(192, 160)
	var pivot := Vector2(96, 144)
	var streak := 0
	var best := 0
	var hits := 0
	var plan: Array = []          # rivals: true/false per note, decided up front
	var react := ""               # "", "hit", "miss"
	var react_t := 0.0
	var hit_tex: Texture2D
	var miss_tex: Texture2D
	var idle_tex: Texture2D
	var hit_frames := 4
	var miss_frames := 2


var dancers: Array = []
var hero: Dancer
var notes: Array = []             # {"at": seconds on the song clock, "lane": 0 gold / 1 blue, "done": false, "result": ""}
var state := "intro"
var t := 0.0
var song_t := -1.0                # song clock; notes are timed on it
var winner: Dancer = null
var rng := RandomNumberGenerator.new()
var title := FontVariation.new()
var body := ThemeDB.fallback_font
var backdrop: Texture2D = preload("res://bonus/backdrop.png")
var music: AudioStreamPlayer = null
var flashes: Array = []           # {"pos", "t", "lane", "perfect"}
var last_judgement := ""
var last_judgement_t := 9.0
var art := {}


static func art_ready() -> bool:
	return ResourceLoader.exists(ART_DIR + "note_gold.png") and ResourceLoader.exists(ART_DIR + "hit_line.png") \
		and ResourceLoader.exists(DANCE_DIR + "Axel_hit.png")


static func ready_for_level(level: int) -> bool:
	return level == 2 and (force_on or art_ready())


static func level_lineup(_level: int) -> Array:
	return [AXEL, MENOGA, "hero"]


# Note chart: every other beat at first, then every beat for the last third.
# Lanes alternate in short runs so both buttons get used, never more than
# three of one colour in a row.
static func make_chart(seed_value: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	var out: Array = []
	var beat := LEAD_BEATS
	var run_lane := 0
	var run_left := 0
	for i in NOTE_COUNT:
		if run_left <= 0:
			run_lane = 1 - run_lane if i > 0 else r.randi_range(0, 1)
			run_left = r.randi_range(1, 3)
		out.append({"at": beat * BEAT, "lane": run_lane, "done": false, "result": ""})
		run_left -= 1
		beat += 2 if i < NOTE_COUNT * 2 / 3 else 1
	return out


func setup(hero_id: String, lineup: Array, seed_value: int = -1) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	title.base_font = body
	title.variation_embolden = 1.0
	title.variation_transform = Transform2D(Vector2.RIGHT, Vector2(-0.18, 1), Vector2.ZERO)
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	notes = make_chart(rng.randi())
	touch_input = OS.has_feature("mobile")
	for k in ["note_gold", "note_blue", "note_hit", "hit_line", "beat_ring"]:
		var p: String = ART_DIR + k + ".png"
		art[k] = load(p) if ResourceLoader.exists(p) else null
	if ResourceLoader.exists(ART_DIR + "backdrop.png"):
		backdrop = load(ART_DIR + "backdrop.png")
	dancers.clear()
	for i in mini(lineup.size(), 3):
		var d := Dancer.new()
		d.slot = i
		d.foot = Vector2(PODIUMS[i] - FOOT_LEFT, FOOT_Y)
		var who = lineup[i]
		if who is Dictionary:
			d.key = str(who["key"])
			d.name = str(who["name"])
			d.skill = float(who["skill"])
			for n in notes.size():
				d.plan.append(rng.randf() < d.skill)
		else:
			d.is_hero = true
			d.key = str(BalloonBonus.HERO_KEYS.get(hero_id, "Enter2Credits"))
			d.name = str(Characters.get_by_id(hero_id).get("hud_name", "YOU"))
			hero = d
		_load_art(d)
		dancers.append(d)
	music = AudioStreamPlayer.new()
	music.stream = load("res://bonus/beat_loop.wav")
	music.volume_db = -4.0
	preload("res://game_state.gd").ensure_settings()
	music.bus = "Music"
	add_child(music)
	state = "intro"
	t = 0.0


func _load_art(d: Dancer) -> void:
	var e: Dictionary = BalloonBonus.roster().get(d.key, {})
	if e.has("cell"):
		d.cell = Vector2(e["cell"][0], e["cell"][1])
		d.pivot = Vector2(e["pivot"][0], e["pivot"][1])
	d.idle_tex = load("res://bonus/cheer/%s.png" % d.key)
	var hit_p := DANCE_DIR + d.key + "_hit.png"
	var miss_p := DANCE_DIR + d.key + "_miss.png"
	d.hit_tex = load(hit_p) if ResourceLoader.exists(hit_p) else d.idle_tex
	d.miss_tex = load(miss_p) if ResourceLoader.exists(miss_p) else load("res://bonus/lose/%s.png" % d.key)
	d.hit_frames = maxi(1, int(d.hit_tex.get_width() / d.cell.x))
	d.miss_frames = maxi(1, int(d.miss_tex.get_width() / d.cell.x))


# ------------------------------------------------------------------ the round

func step(dt: float, atk_taps: int, sp_tapped: bool) -> void:
	t += dt
	last_judgement_t += dt
	for d in dancers:
		d.react_t += dt
	for f in flashes.duplicate():
		f["t"] = float(f["t"]) + dt
		if float(f["t"]) > 0.4:
			flashes.erase(f)
	match state:
		"intro":
			if t >= INTRO_TIME:
				state = "count"
				t = 0.0
		"count":
			if t >= COUNT_TIME:
				state = "play"
				t = 0.0
				song_t = 0.0
				if is_instance_valid(music) and music.stream != null and is_inside_tree():
					music.play()
		"play":
			song_t += dt
			var lag := TOUCH_LATENCY if touch_input else 0.0
			if atk_taps > 0:
				_tap(0, song_t - lag)
			if sp_tapped:
				_tap(1, song_t - lag)
			_step_rivals()
			_expire_notes(song_t - lag)
			if _all_done():
				_finish()
		"result":
			if t >= RESULT_TIME:
				state = "done"
	queue_redraw()


func _tap(lane: int, at: float) -> void:
	var best_i := -1
	var best_d := 99.0
	for i in notes.size():
		var n: Dictionary = notes[i]
		if n["done"]:
			continue
		var d := absf(float(n["at"]) - at)
		if d < best_d:
			best_d = d
			best_i = i
	if best_i < 0 or best_d > STRAY:
		_judge(hero, false, "stray")      # nothing near the ring: breaks the streak
		return
	var n: Dictionary = notes[best_i]
	if best_d <= GOOD and int(n["lane"]) == lane:
		n["done"] = true
		n["result"] = "perfect" if best_d <= PERFECT else "good"
		_judge(hero, true, n["result"])
		flashes.append({"t": 0.0, "lane": lane, "perfect": n["result"] == "perfect"})
	elif best_d <= GOOD:
		n["done"] = true
		n["result"] = "wrong"                # right time, wrong button
		_judge(hero, false, "wrong")
	else:
		_judge(hero, false, "early" if at < float(n["at"]) else "late")


func _expire_notes(at: float) -> void:
	for n in notes:
		if not n["done"] and at > float(n["at"]) + GOOD:
			n["done"] = true
			n["result"] = "miss"
			_judge(hero, false, "miss")


# Rivals dance to the same notes, hitting or missing as planned.
func _step_rivals() -> void:
	for d in dancers:
		if d.is_hero:
			continue
		# Judge each note once, on the frame the song clock passes it.
		var idx := _note_index_at(song_t)
		if idx >= 0 and d.get_meta("last_note", -1) != idx:
			d.set_meta("last_note", idx)
			_judge(d, bool(d.plan[idx]), "")


func _note_index_at(at: float) -> int:
	var found := -1
	for i in notes.size():
		if at >= float(notes[i]["at"]):
			found = i
	return found


func _judge(d: Dancer, ok: bool, label: String) -> void:
	if ok:
		d.streak += 1
		d.hits += 1
		d.best = maxi(d.best, d.streak)
		d.react = "hit"
	else:
		d.streak = 0
		d.react = "miss"
	d.react_t = 0.0
	if d.is_hero and label != "":
		last_judgement = label
		last_judgement_t = 0.0


func _all_done() -> bool:
	for n in notes:
		if not n["done"]:
			return false
	return song_t > float(notes[-1]["at"]) + GOOD


func _finish() -> void:
	# Best streak wins; hits break a tie; a tie on both goes to the hero.
	var top: Dancer = hero
	for d in dancers:
		if d == hero:
			continue
		if d.best > top.best or (d.best == top.best and d.hits > top.hits):
			top = d
	winner = top
	state = "result"
	t = 0.0
	if is_instance_valid(music):
		music.stop()


func finished() -> bool:
	return state == "done"


func player_won() -> bool:
	return winner != null and winner == hero


func racing() -> bool:
	return state == "play"


func force_result(hero_wins: bool) -> void:
	if winner == null:
		var d: Dancer = hero
		if not hero_wins:
			for o in dancers:
				if not o.is_hero:
					d = o
					break
		winner = d
	state = "done"
	if is_instance_valid(music):
		music.stop()


# Where a note sits on the bar right now (x), or -1 when off the bar.
func note_x(n: Dictionary) -> float:
	var ahead := float(n["at"]) - song_t
	if ahead > TRAVEL or ahead < -0.25:
		return -1.0
	return RING_X + (BAR_END_X - RING_X) * (ahead / TRAVEL)


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	draw_texture(backdrop, Vector2.ZERO)
	_draw_bar()
	for d in dancers:
		_draw_dancer(d)
	for d in dancers:
		var x: float = d.foot.x + FOOT_LEFT - 110
		draw_string(title, Vector2(x, 482), d.name, HORIZONTAL_ALIGNMENT_CENTER, 220, 15, GOLD if d.is_hero else Color(0.88, 0.84, 0.92))
		if state == "play" or state == "result" or state == "done":
			draw_string(body, Vector2(x, 502), "STREAK %d   BEST %d" % [d.streak, d.best], HORIZONTAL_ALIGNMENT_CENTER, 220, 13, Color(1, 1, 1, 0.85))
	_draw_banner()


func _draw_bar() -> void:
	var line: Texture2D = art.get("hit_line")
	if line != null:
		draw_texture(line, Vector2(W * 0.5 - line.get_width() * 0.5, BAR_Y - line.get_height() * 0.5))
	else:
		draw_rect(Rect2(60, BAR_Y - 12, 840, 24), Color(0.05, 0.0, 0.08, 0.75))
		draw_rect(Rect2(60, BAR_Y - 1, 840, 2), Color(1, 0.8, 0.5, 0.5))
	# target ring: Kane's beat_ring, frame 1 on each beat (6 frames per beat)
	var ring: Texture2D = art.get("beat_ring")
	if ring != null:
		var phase := fposmod(song_t, BEAT) / BEAT if state == "play" else 0.0
		var rf := clampi(int(phase * 6.0), 0, 5)
		draw_texture_rect_region(ring, Rect2(Vector2(RING_X - 32, BAR_Y - 32), Vector2(64, 64)), Rect2(rf * 64, 0, 64, 64))
	else:
		draw_arc(Vector2(RING_X, BAR_Y), 26.0, 0, TAU, 32, Color(1, 1, 1, 0.9), 3.0)
	if state != "play":
		return
	for n in notes:
		if n["done"] and n["result"] != "miss":
			continue
		var x := note_x(n)
		if x < 0.0:
			continue
		var lane := int(n["lane"])
		var tex: Texture2D = art.get("note_gold" if lane == 0 else "note_blue")
		var a := 0.45 if n["done"] else 1.0
		if tex != null:
			var f := int(song_t * 8.0) % maxi(1, int(tex.get_width() / 48))
			draw_texture_rect_region(tex, Rect2(Vector2(x, BAR_Y) - Vector2(24, 24), Vector2(48, 48)), Rect2(f * 48, 0, 48, 48), Color(1, 1, 1, a))
		else:
			var c: Color = GOLD if lane == 0 else BLUE
			draw_circle(Vector2(x, BAR_Y), 18.0, Color(0.08, 0.02, 0.1, a))
			draw_circle(Vector2(x, BAR_Y), 15.0, Color(c, a))
			draw_string(title, Vector2(x - 30, BAR_Y + 5), "ATK" if lane == 0 else "SP", HORIZONTAL_ALIGNMENT_CENTER, 60, 12, Color(0.1, 0.03, 0.12, a))
	var burst: Texture2D = art.get("note_hit")
	for f in flashes:
		var k := float(f["t"]) / 0.4
		if burst != null:
			var fr := mini(5, int(float(f["t"]) * 15.0))
			draw_texture_rect_region(burst, Rect2(Vector2(RING_X, BAR_Y) - Vector2(32, 32), Vector2(64, 64)), Rect2(fr * 64, 0, 64, 64))
		else:
			var c: Color = GOLD if int(f["lane"]) == 0 else BLUE
			draw_arc(Vector2(RING_X, BAR_Y), 26.0 + 30.0 * k, 0, TAU, 32, Color(c, 1.0 - k), 4.0)


func _draw_dancer(d: Dancer) -> void:
	var tex: Texture2D = d.idle_tex
	var fr := 0
	if winner != null:
		if d == winner:
			tex = d.idle_tex
			fr = mini(int(t * 6.0), maxi(0, int(d.idle_tex.get_width() / d.cell.x) - 1))
		else:
			tex = d.miss_tex
			fr = mini(int(t * MISS_FPS), d.miss_frames - 1)
	elif d.react == "hit" and d.react_t < float(d.hit_frames) / HIT_FPS:
		tex = d.hit_tex
		fr = mini(int(d.react_t * HIT_FPS), d.hit_frames - 1)
	elif d.react == "miss" and d.react_t < float(d.miss_frames) / MISS_FPS:
		tex = d.miss_tex
		fr = mini(int(d.react_t * MISS_FPS), d.miss_frames - 1)
	var bob := Vector2(0, -3.0 * maxf(0.0, cos(TAU * song_t / BEAT))) if state == "play" else Vector2.ZERO
	draw_texture_rect_region(tex, Rect2(d.foot - d.pivot + bob, d.cell), Rect2(fr * d.cell.x, 0, d.cell.x, d.cell.y))


func _draw_banner() -> void:
	match state:
		"intro":
			var k := clampf(t / 0.3, 0.0, 1.0)
			_strip(180, 64, k)
			_shadow_text(Vector2(0, 208), "DROP THE BEAT", 26, Color(1, 1, 1, k))
			_shadow_text(Vector2(0, 232), "Best streak wins an extra life", 15, Color(MINT, k), body)
		"count":
			var n := int(t / (COUNT_TIME / 4.0))
			var label: String = ["3", "2", "1", "DANCE!"][clampi(n, 0, 3)]
			var f := fmod(t, COUNT_TIME / 4.0) / (COUNT_TIME / 4.0)
			_shadow_text(Vector2(0, 226), label, int(lerpf(64.0, 44.0, f)), Color(GOLD, 1.0 - f * 0.4))
			_shadow_text(Vector2(0, 256), "GOLD = ATTACK      BLUE = SPECIAL", 15, Color(1, 1, 1, 0.9), body)
		"play":
			if last_judgement_t < 0.45:
				var txt: String = {"perfect": "PERFECT!", "good": "GOOD", "miss": "MISS", "wrong": "WRONG BUTTON", "stray": "OFF BEAT", "early": "EARLY", "late": "LATE"}.get(last_judgement, "")
				var col: Color = GOLD if last_judgement == "perfect" else (MINT if last_judgement == "good" else PINK)
				_shadow_text(Vector2(-W * 0.5 + RING_X, 180), txt, 20, Color(col, 1.0 - last_judgement_t / 0.45))
		"result", "done":
			var k := clampf(t / 0.25, 0.0, 1.0)
			_strip(180, 62, k)
			if winner == hero:
				_shadow_text(Vector2(0, 216), "YOU WIN!  +1 LIFE", 32, Color(GOLD, k))
			elif winner != null:
				_shadow_text(Vector2(0, 210), winner.name + " WINS", 30, Color(PINK, k))
				_shadow_text(Vector2(0, 232), "No bonus this time", 14, Color(1, 1, 1, 0.8 * k), body)


func _strip(y: float, h: float, k: float) -> void:
	draw_rect(Rect2(0, y, W, h), Color(0.03, 0.0, 0.05, 0.6 * k))


func _shadow_text(pos: Vector2, s: String, size: int, col: Color, font: Font = null) -> void:
	var f: Font = font if font != null else title
	draw_string(f, pos + Vector2(0, 3), s, HORIZONTAL_ALIGNMENT_CENTER, W, size, Color(0, 0, 0, col.a * 0.8))
	draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_CENTER, W, size, col)
