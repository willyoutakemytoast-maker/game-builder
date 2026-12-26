import sys
p = sys.argv[1]
s = open(p).read()


def rep(old, new):
    global s
    assert old in s, old[:80]
    s = s.replace(old, new, 1)


rep('''# Attacks are rationed by the host (attack turns): demo.rival_can_start.''', '''# Level 4 citrus (Lemon kit; numbers from its lemon.gd preview). "Sour" hits
# (acid) cost 1 and slow the hero to 55% for 2 s (host: start_sour):
#   lemon_head  lunges forehead first
#   punk        lobs a lemon at your spot (Sour)
#   zester      slams a box grater for 2, knocks down
#   pucker      spits a stream of juice down the lane (Sour)
#   rolling     rolls down the lane, knocks you back
#   squeeze     grabs, squeezes, throws for 2
#   drop        hovers, marks a landing spot, dives (Sour)
# Attacks are rationed by the host (attack turns): demo.rival_can_start.''')

rep('''	"ghost":        {"standoff": 190.0, "range": 210.0, "warn": 0.38},
}''', '''	"ghost":        {"standoff": 190.0, "range": 210.0, "warn": 0.38},
	"lemon_head":   {"standoff": 100.0, "range": 110.0, "warn": 0.34},
	"punk":         {"standoff": 300.0, "range": 316.0, "warn": 0.40},
	"zester":       {"standoff": 84.0,  "range": 92.0,  "warn": 0.52},
	"pucker":       {"standoff": 250.0, "range": 260.0, "warn": 0.40},
	"rolling":      {"standoff": 240.0, "range": 248.0, "warn": 0.33},
	"squeeze":      {"standoff": 80.0,  "range": 89.0,  "warn": 0.38},
	"drop":         {"standoff": 95.0,  "range": 102.0, "warn": 0.53},
}
const CITRUS_IDS_LOCAL := ["lemon_head", "punk", "zester", "pucker", "rolling", "squeeze", "drop"]
const CITRUS_ART := {
	"fruit": preload("res://Level4/fx/fruit.png"),     # 4 x 40x40, pivot (20,20)
	"spit": preload("res://Level4/fx/spit.png"),       # 4 x 72x32, pivot (36,16)
	"splash": preload("res://Level4/fx/splash.png"),   # 4 x 160x126, pivot (80,118)
}
const HEADBUTT_SPEED := 286.0
const ROLL_SPEED := 589.0
const ROLL_TIME := 0.55
const SPIT_SPEED := 411.0
const SPIT_TIME := 0.76
const FRUIT_TIME := 0.76
const DROP_SPEED := 235.0
const DROP_HOVER := 65.0
const SQUEEZE_HOLD := 0.47
var fruit_on := false
var fruit_t := 0.0
var fruit_from := Vector2.ZERO
var fruit_at := Vector2.ZERO
var spit_on := false
var spit_t := 0.0
var spit_pos := Vector2.ZERO
var spit_dir := 1
var splash_t := -1.0
var splash_at := Vector2.ZERO''')

rep('''	crab = CRAB_IDS_LOCAL.has(id)''', '''	# Kit enemies (Level 3 crabs, Level 4 citrus) carry their own status strips.
	crab = CRAB_IDS_LOCAL.has(id) or CITRUS_IDS_LOCAL.has(id)''')
rep('''	return 1 if last_contact == "fiddler" or last_contact == "slam" else 0''',
    '''	return 1 if last_contact in ["fiddler", "slam", "grate", "squeeze"] else 0''')
rep('''or knife_on or bottle_on or fire_on or nut_on''', '''or knife_on or bottle_on or fire_on or nut_on or fruit_on or spit_on''')
rep('''	fire_on = false
	nut_on = false''', '''	fire_on = false
	nut_on = false
	fruit_on = false
	spit_on = false''')

# drop hovers while it walks
rep('''	if key == "" or not crab_sheets.has(key):
		return''', '''	if key == "" or not crab_sheets.has(key):
		if rival == "drop" and r_mode != "attack" and not _status_busy():
			offset.y = lay_walk[2].y - (DROP_HOVER + sin(r_clock * 5.0) * 6.0) / maxf(0.1, absf(scale.y))
		return''')

# warn
rep('''		"ghost":
			self_modulate.a = 0.38
	r_time -= dt''', '''		"ghost":
			self_modulate.a = 0.38
		"drop":
			# Flies over the marked spot, still up high.
			position = position.move_toward(r_target, DROP_SPEED * dt)
			r_lift = DROP_HOVER
	r_time -= dt''')
rep('''			"sand_creeper", "ghost":
				self_modulate.a = 1.0''', '''			"sand_creeper", "ghost":
				self_modulate.a = 1.0
			"punk":
				fruit_on = true
				fruit_t = 0.0
				fruit_from = position + Vector2(41.0 * r_dir, 0.0)
				fruit_at = r_target
			"pucker":
				spit_on = true
				spit_t = 0.0
				spit_dir = r_dir
				spit_pos = position + Vector2(41.0 * r_dir, 0.0)''')

# attacks
rep('''		"charger":
			_set_pose(2)
			position.x += r_dir * RUSH_SPEED * dt''', '''		"lemon_head":
			_set_pose(2)
			if r_time < 0.24:
				position.x = clampf(position.x + r_dir * HEADBUTT_SPEED * dt, bounds.x, bounds.y)
			gap = player - position
			if not r_hit and absf(gap.y) < 26.0 and absf(gap.x) < 58.0 and gap.x * r_dir > -36.0:
				r_hit = true
				hit = true
				last_contact = "headbutt"
			if r_time > 0.48:
				_recover()
		"punk", "pucker":
			_set_pose(2 if r_time < 0.2 else 3)
			if r_time >= 0.42:
				_recover()
		"zester":
			_set_pose(2 if r_time < 0.16 else 3)
			if not r_hit and absf(gap.y) < 26.0 and absf(gap.x) < 105.0 and gap.x * r_dir > -36.0:
				r_hit = true
				hit = true
				last_contact = "grate"
			if r_time > 0.3:
				_recover()
		"rolling":
			_set_pose(1 + int(r_time * 17.0) % 2 if r_time < ROLL_TIME else 3)
			if r_time < ROLL_TIME:
				position.x = clampf(position.x + r_dir * ROLL_SPEED * dt, bounds.x, bounds.y)
			gap = player - position
			if not r_hit and absf(gap.y) < 26.0 and absf(gap.x) < 59.0:
				r_hit = true
				hit = true
				last_contact = "roll"
			if r_time > ROLL_TIME + 0.16:
				_recover()
		"squeeze":
			if r_hit and r_time < SQUEEZE_HOLD and crab_sheets.has("extra"):
				texture = crab_sheets["extra"]
				hframes = 4
				vframes = 1
				frame = 0 if r_time < 0.34 else 1
			else:
				_set_pose(2)
			var fwd4 := gap.x * r_dir
			if not r_hit and r_time < 0.2 and absf(gap.y) < 26.0 and fwd4 > -36.0 and fwd4 < 90.0:
				r_hit = true
				hit = true
				last_contact = "squeeze"
			if r_time > SQUEEZE_HOLD + 0.1:
				_recover()
		"drop":
			_set_pose(2 if r_time < 0.14 else 3)
			r_lift = DROP_HOVER * maxf(0.0, 1.0 - r_time / 0.14)
			if not r_hit and r_time >= 0.1 and absf(gap.y) < 26.0 and absf(gap.x) < 60.0:
				r_hit = true
				hit = true
				last_contact = "acid"
			if r_time > 0.3:
				r_lift = 0.0
				_recover()
		"charger":
			_set_pose(2)
			position.x += r_dir * RUSH_SPEED * dt''')

# hazards (projectiles)
rep('''	if nut_on:
		nut_t += dt''', '''	if fruit_on:
		fruit_t += dt
		var fp := fruit_from.lerp(fruit_at, minf(1.0, fruit_t / FRUIT_TIME))
		if fruit_t > 0.51 and absf(fp.x - player.x) < 31.0 and absf(fp.y - player.y) < 26.0:
			hit = true
			last_contact = "acid"
			fruit_on = false
			_splash(fp)
		elif fruit_t >= FRUIT_TIME:
			fruit_on = false
			_splash(fp)
	if spit_on:
		spit_t += dt
		spit_pos.x += spit_dir * SPIT_SPEED * dt
		if absf(spit_pos.x - player.x) < 31.0 and absf(spit_pos.y - player.y) < 26.0:
			hit = true
			last_contact = "acid"
			spit_on = false
			_splash(spit_pos)
		elif spit_t >= SPIT_TIME:
			spit_on = false
			_splash(spit_pos)
	if splash_t >= 0.0:
		splash_t += dt
		if splash_t > 0.42:
			splash_t = -1.0
	if nut_on:
		nut_t += dt''')

rep('''func _draw_crab_fx(sc: float) -> void:''', '''func _splash(at: Vector2) -> void:
	splash_t = 0.0
	splash_at = at


func _draw_citrus_fx(sc: float) -> void:
	if rival == "drop" and r_mode == "warn":
		for i in 42:
			var a := float(i) * TAU / 42.0
			var col := Color("ffef4a") if int(r_clock * 8.0) % 2 else Color("f15a11")
			_fx.draw_rect(Rect2(r_target + Vector2(cos(a) * 36.0, 13.0 * sin(a)) * sc, Vector2(5, 3) * sc), col)
	if fruit_on:
		var u := minf(1.0, fruit_t / FRUIT_TIME)
		var p := fruit_from.lerp(fruit_at, u)
		var y := p.y - (84.0 + 89.0 * sin(u * PI) - fruit_t * 85.0) * sc
		var f := int(fruit_t * 10.0) % 4
		_fx.draw_texture_rect_region(CITRUS_ART["fruit"], Rect2(Vector2(p.x, y) - Vector2(20, 20) * sc, Vector2(40, 40) * sc), Rect2(f * 40, 0, 40, 40))
	if spit_on:
		var f2 := int(spit_t * 14.0) % 4
		_fx.draw_set_transform(spit_pos - Vector2(0.0, 43.0 * sc), 0.0, Vector2(-1.0 if spit_dir < 0 else 1.0, 1.0) * sc)
		_fx.draw_texture_rect_region(CITRUS_ART["spit"], Rect2(Vector2(-36, -16), Vector2(72, 32)), Rect2(f2 * 72, 0, 72, 32))
		_fx.draw_set_transform(Vector2.ZERO)
	if splash_t >= 0.0:
		var f3 := mini(3, int(splash_t * 10.0))
		_fx.draw_texture_rect_region(CITRUS_ART["splash"], Rect2(splash_at - Vector2(80, 118) * sc, Vector2(160, 126) * sc), Rect2(f3 * 160, 0, 160, 126))


func _draw_crab_fx(sc: float) -> void:
	if CITRUS_IDS_LOCAL.has(rival):
		_draw_citrus_fx(sc)
		return''')
open(p, 'w').write(s)
print("patched citrus")
