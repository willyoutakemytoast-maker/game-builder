extends Node2D
# BONUS ROUND: balloon pump race at the club doors, after each level's boss
# falls and before the hero goes in. Art and layout: the Club-Tartarus-Bonus
# kit (bonus/README in the kit; numbers in bonus/roster.json).
#
# The hero races that level's mini-boss and boss. Every press of Attack or
# Special pumps one stroke into the hero's balloon (holding does nothing).
# First balloon to pop wins; the others pop a moment later. If the hero's
# went first, the reward is one extra life.
#
# The game owns the input: it calls step(dt, presses) every frame with the
# number of new presses, then reads finished() and player_won().

const Characters := preload("res://characters.gd")

const W := 960.0
const PODIUMS := [218.0, 480.0, 742.0]   # podium centres (kit)
const FOOT_Y := 415.0
const FOOT_LEFT := 39.0                  # feet stand this far left of centre
const MIN_SIZE := 40.0                   # balloon size on screen, empty...
const MAX_SIZE := 151.0                  # ...and ready to pop
const POP_SIZE := 192.0
const POP_FPS := 16.0
const STROKE_TIME := 0.16                # one pump stroke: down, bottom, up, top
const END_FPS := 6.0                     # cheer and lose strips
const LOSER_POPS := [0.19, 0.31]         # seconds after the winner's balloon

const PRESSES_TO_POP := 34       # about 5 s of steady mashing
const LEAK_AFTER := 0.45         # stop pumping this long and air leaks out...
const LEAK_RATE := 0.06          # ...this much of a full balloon per second
const INTRO_TIME := 1.3
const COUNT_TIME := 2.4          # "3", "2", "1", "PUMP!"
const RESULT_TIME := 2.8
const TIME_LIMIT := 14.0         # a rival always pops before this

# Kit names for the heroes (file names under bonus/pump, cheer, lose, balloons).
const HERO_KEYS := {
	Characters.ENTER2CREDITS_ID: "Enter2Credits",
	Characters.MAGS_NOCTIS_ID: "Mags",
	Characters.COMET_ECLIPSE_ID: "Comet-Eclipse",
	Characters.BOWMAN_ID: "Bowman",
	Characters.EVA_ID: "E-Va",
	Characters.DARK_KYUBI_ID: "Kyubi",
}
# Rivals: kit key, name on screen, pumping pace (presses per second).
const AXEL := {"key": "Axel", "name": "AXEL GRAVES", "pace": 4.6}
const MENOGA := {"key": "Menoga", "name": "MENOGA", "pace": 5.2}    # about 6.5 s to pop

const GOLD := Color("ffcb78")
const MINT := Color("48efb8")
const CORD_DARK := Color("321421")
const CORD_GOLD := Color("ffd77c")

static var _roster: Dictionary = {}


# The lineup for each level, left to right; "hero" is the player's slot.
static func level_lineup(level: int) -> Array:
	match level:
		_:
			return [AXEL, MENOGA, "hero"]


static func roster() -> Dictionary:
	if _roster.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://bonus/roster.json"))
		if parsed is Dictionary:
			_roster = parsed
	return _roster


class Racer:
	var key := ""
	var name := ""
	var is_hero := false
	var air := 0.0            # 0..1, pops at 1
	var popped := false
	var pop_at := -1.0        # result clock when this balloon goes
	var pop_t := -1.0         # seconds since it went (-1 = not yet)
	var pace := 5.0
	var next_press := 0.0
	var since_press := 99.0
	var stroke := 1.0         # 0..1 through the current stroke; 1 = resting at the top
	var kick := 0.0           # balloon stretch right after a stroke
	var slot := 0
	var foot := Vector2.ZERO
	var cell := Vector2(192, 160)
	var pivot := Vector2(96, 144)
	var pump_base := Vector2(28, 0)
	var nozzle := Vector2(58, -71)
	var knot := Vector2(58, -143)
	var pump_tex: Texture2D
	var cheer_tex: Texture2D
	var lose_tex: Texture2D
	var balloon_tex: Texture2D


var racers: Array = []
var hero_racer: Racer
var state := "intro"
var t := 0.0
var pump_t := 0.0
var winner: Racer = null
var rng := RandomNumberGenerator.new()
var title := FontVariation.new()
var body := ThemeDB.fallback_font
var backdrop: Texture2D = preload("res://bonus/backdrop.png")
var pump_sync: Texture2D = preload("res://bonus/pump_sync.png")
var pop_tex: Texture2D = preload("res://bonus/pop.png")
var life_tex: Texture2D = preload("res://bonus/life.png")


func setup(hero_id: String, lineup: Array, seed_value: int = -1) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	title.base_font = body
	title.variation_embolden = 1.0
	title.variation_transform = Transform2D(Vector2.RIGHT, Vector2(-0.18, 1), Vector2.ZERO)
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	racers.clear()
	for i in mini(lineup.size(), 3):
		var r := Racer.new()
		r.slot = i
		r.foot = Vector2(PODIUMS[i] - FOOT_LEFT, FOOT_Y)
		var who = lineup[i]
		if who is Dictionary:
			r.key = str(who["key"])
			r.name = str(who["name"])
			r.pace = float(who["pace"])
			r.next_press = rng.randf_range(0.0, 1.0 / r.pace)
		else:
			r.is_hero = true
			r.key = str(HERO_KEYS.get(hero_id, "Enter2Credits"))
			r.name = str(Characters.get_by_id(hero_id).get("hud_name", "YOU"))
			hero_racer = r
		_load_art(r)
		racers.append(r)
	state = "intro"
	t = 0.0


func _load_art(r: Racer) -> void:
	var e: Dictionary = roster().get(r.key, {})
	if e.has("cell"):
		r.cell = Vector2(e["cell"][0], e["cell"][1])
		r.pivot = Vector2(e["pivot"][0], e["pivot"][1])
		r.pump_base = Vector2(e["pump_base"][0], e["pump_base"][1])
		r.nozzle = Vector2(e["nozzle"][0], e["nozzle"][1])
		r.knot = Vector2(e["balloon_knot"][0], e["balloon_knot"][1])
	r.pump_tex = load("res://bonus/pump/%s.png" % r.key)
	r.cheer_tex = load("res://bonus/cheer/%s.png" % r.key)
	r.lose_tex = load("res://bonus/lose/%s.png" % r.key)
	r.balloon_tex = load("res://bonus/balloons/%s.png" % r.key)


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
				if not r.is_hero:
					_step_rival(r, dt)
				r.since_press += dt
				if r.since_press > LEAK_AFTER:
					r.air = maxf(0.0, r.air - LEAK_RATE * dt)
			for r in racers:
				if r.air >= 1.0 and winner == null:
					_win(r)
			if winner == null and pump_t >= TIME_LIMIT:
				# Safety net: the fullest rival's balloon goes.
				var best: Racer = null
				for r in racers:
					if not r.is_hero and (best == null or r.air > best.air):
						best = r
				_win(best)
		"result":
			for r in racers:
				if not r.popped and t >= r.pop_at:
					r.popped = true
					r.pop_t = 0.0
			if t >= RESULT_TIME:
				state = "done"
	for r in racers:
		r.stroke = minf(1.0, r.stroke + dt / STROKE_TIME)
		r.kick = maxf(0.0, r.kick - dt * 6.0)
		if r.pop_t >= 0.0:
			r.pop_t += dt
	queue_redraw()


func _press(r: Racer) -> void:
	if r.popped or winner != null:
		return
	r.air = minf(1.0, r.air + 1.0 / float(PRESSES_TO_POP))
	r.since_press = 0.0
	r.kick = 1.0
	# A new stroke starts from the top; a press during the down half keeps going.
	if r.stroke >= 0.5:
		r.stroke = 0.0


func _step_rival(r: Racer, dt: float) -> void:
	r.next_press -= dt
	while r.next_press <= 0.0:
		_press(r)
		# Steady pace with a little human wobble.
		r.next_press += rng.randf_range(0.75, 1.25) / r.pace


func _win(r: Racer) -> void:
	winner = r
	state = "result"
	t = 0.0
	r.air = 1.0
	r.popped = true
	r.pop_t = 0.0
	r.pop_at = 0.0
	var k := 0
	for o in racers:
		if o != r:
			o.pop_at = LOSER_POPS[mini(k, LOSER_POPS.size() - 1)]
			k += 1


func finished() -> bool:
	return state == "done"


func player_won() -> bool:
	return winner != null and winner == hero_racer


func racing() -> bool:
	return state == "pump"


# Test helper: end the round now with the given result.
func force_result(hero_wins: bool) -> void:
	if winner == null:
		var r: Racer = hero_racer
		if not hero_wins:
			for o in racers:
				if not o.is_hero:
					r = o
					break
		_win(r)
	state = "done"


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	draw_texture(backdrop, Vector2.ZERO)
	for r in racers:
		_draw_racer(r)
	for r in racers:
		draw_string(title, Vector2(r.foot.x + FOOT_LEFT - 110, 482), r.name, HORIZONTAL_ALIGNMENT_CENTER, 220, 15,
			GOLD if r.is_hero else Color(0.88, 0.84, 0.92))
	_draw_banner()


# Pump frame: 0 push down, 1 bottom, 2 pull up, 3 top.
func _pump_frame(r: Racer) -> int:
	if winner != null:
		return 1 if r == winner else 3
	if r.stroke >= 1.0:
		return 3
	return clampi(int(r.stroke * 4.0), 0, 3)


func _actor_strip(r: Racer) -> Array:
	# [texture, frame]
	if winner == null or r.pop_t < 0.0:
		return [r.pump_tex, _pump_frame(r)]
	var age := r.pop_t
	if r == winner:
		return [r.cheer_tex, mini(int(age * END_FPS), 3)]
	if r.key == "Menoga":
		return [r.lose_tex, int(age * 16.0 / 3.0) % 2]     # dizzy loop
	return [r.lose_tex, mini(int(age * END_FPS), 3)]


func _draw_racer(r: Racer) -> void:
	var pf := _pump_frame(r)
	var pump_at := r.foot + Vector2(r.pump_base.x - 28.0, -94.0)
	# pump behind the hands
	draw_texture_rect_region(pump_sync, Rect2(pump_at, Vector2(64, 96)), Rect2(pf * 64, 0, 64, 96))
	var strip: Array = _actor_strip(r)
	var tex: Texture2D = strip[0]
	var fr: int = strip[1]
	draw_texture_rect_region(tex, Rect2(r.foot - r.pivot, r.cell), Rect2(fr * r.cell.x, 0, r.cell.x, r.cell.y))
	# barrel and footplate in front of the shoes
	draw_texture_rect_region(pump_sync, Rect2(pump_at + Vector2(0, 75), Vector2(64, 21)), Rect2(pf * 64, 75, 64, 21))
	var knot := r.foot + r.knot
	if not r.popped:
		var nozzle := r.foot + r.nozzle
		draw_rect(Rect2(knot.x - 1, knot.y, 3, nozzle.y - knot.y), CORD_DARK)
		draw_rect(Rect2(knot.x, knot.y, 1, nozzle.y - knot.y), CORD_GOLD)
		var size := lerpf(MIN_SIZE, MAX_SIZE, r.air)
		var sway := sin(t * 13.0 + r.slot) * 0.034
		var strain := clampf((r.air - 0.8) / 0.2, 0.0, 1.0)
		var shake := Vector2(sin(t * 61.0), cos(t * 53.0)) * 2.0 * strain if state == "pump" else Vector2.ZERO
		var w := size * (1.0 + sway + r.kick * 0.05)
		var h := size * (1.0 - sway - r.kick * 0.03)
		draw_texture_rect(r.balloon_tex, Rect2(knot + shake - Vector2(w * 0.5, h * 244.0 / 256.0), Vector2(w, h)), false)
	elif r.pop_t >= 0.0:
		var pf2 := int(r.pop_t * POP_FPS)
		if pf2 < 8:
			draw_texture_rect_region(pop_tex, Rect2(knot - Vector2(96, 154), Vector2(POP_SIZE, POP_SIZE)), Rect2(pf2 * 256, 0, 256, 256))
		elif r == winner and r.is_hero:
			var age := (r.pop_t * POP_FPS) - 8.0
			var y := 199.0 + 22.0 * exp(-0.3 * age) + 3.0 * sin(age * 0.49)
			draw_texture(life_tex, Vector2(r.foot.x + 15.0, y))


func _draw_banner() -> void:
	match state:
		"intro":
			var k := clampf(t / 0.3, 0.0, 1.0)
			_strip(150, 64, k)
			_shadow_text(Vector2(0, 178), "POP YOUR BALLOON FIRST", 24, Color(1, 1, 1, k))
			_shadow_text(Vector2(0, 202), "Win an extra life", 15, Color(MINT, k), body)
		"count":
			var n := int(t / (COUNT_TIME / 4.0))
			var label: String = ["3", "2", "1", "PUMP!"][clampi(n, 0, 3)]
			var f := fmod(t, COUNT_TIME / 4.0) / (COUNT_TIME / 4.0)
			_shadow_text(Vector2(0, 200), label, int(lerpf(64.0, 44.0, f)), Color(GOLD, 1.0 - f * 0.4))
			_shadow_text(Vector2(0, 228), "Mash ATTACK to pump", 14, Color(1, 1, 1, 0.85), body)
		"pump":
			if pump_t < 0.6:
				_shadow_text(Vector2(0, 200), "PUMP!", 44, Color(GOLD, 1.0 - pump_t / 0.6))
		"result", "done":
			var k := clampf(t / 0.25, 0.0, 1.0)
			_strip(130, 62, k)
			if winner == hero_racer:
				_shadow_text(Vector2(0, 166), "YOU WIN!  +1 LIFE", 32, Color(GOLD, k))
			elif winner != null:
				_shadow_text(Vector2(0, 160), winner.name + " WINS", 30, Color(Color("ff5d8f"), k))
				_shadow_text(Vector2(0, 182), "No bonus this time", 14, Color(1, 1, 1, 0.8 * k), body)


func _strip(y: float, h: float, k: float) -> void:
	draw_rect(Rect2(0, y, W, h), Color(0.03, 0.0, 0.05, 0.6 * k))


func _shadow_text(pos: Vector2, s: String, size: int, col: Color, font: Font = null) -> void:
	var f: Font = font if font != null else title
	draw_string(f, pos + Vector2(0, 3), s, HORIZONTAL_ALIGNMENT_CENTER, W, size, Color(0, 0, 0, col.a * 0.8))
	draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_CENTER, W, size, col)
