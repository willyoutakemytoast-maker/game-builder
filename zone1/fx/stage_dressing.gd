extends Node2D
# Stage dressing (arcade classics polish #5 and #6), data-driven per zone:
#   res://stage/level<L>/zone<N>.json   (art files next to it)
#   {"foreground": [{"file": "fg_1F1.png", "x": 470, "y": 476}, ...],
#    "doors": [{"id": "1A", "open": "z1_1A_open.png", "front": "z1_1A_front.png",
#               "rect": [x, y, w, h], "exit": [x, y], "face": "right"}, ...]}
# Coordinates are backdrop-local (the 2560 x 496 zone art, upper left at
# screen (0, 44)). Files sit next to the json. Missing data or art = nothing.
#
# Foreground: walk-behind cutouts drawn in front of the fighters (they sit at
# the front edge of the floor, below every lane). One that overlaps the hero
# dims to 40% so he never disappears behind it. No collision, no hits.
# Doors: an opening animation (6 frames at 12 fps: closed, opening x3, open,
# closing) under the fighters, and a front piece (near jamb, curtain edge)
# drawn over an enemy stepping out. The host asks for a free door on screen
# when a wave starts; at most one enemy per wave uses one.

static var foreground_on := false   # Mark, Dec 30: foreground props off
# Kane's living-background pilot (zone json "living"); off = the flat backdrop.
static var living_on := true   # Mark, Dec 30: L1Z1 living background on for playtest
static var ambient_on := true         # background life loops (#7)
static var doors_on := true
# Mark: mix doors with edge entrances so players can't camp a door. A wave
# uses a door only some of the time, with a random enemy and a random door.
static var door_chance := 0.5

const TOP := 44.0
const DIM := 0.4
const DIM_TIME := 0.12
const DOOR_FPS := 12.0
const DOOR_OPEN_HOLD := 0.9

# Where each level's data lives (tests point a level at user://).
static var level_dirs := {}

var pieces: Array[Sprite2D] = []
var ambient: Array = []          # [{sprite, fps, t}] looping background life
var doors: Array = []            # [{id, sprite, front, exit (world), face, t}]
var _actors: Node2D = null


static func data_path(level: int, zone: int) -> String:
	var dir: String = str(level_dirs.get(level, "res://stage/level%d" % level))
	return "%s/zone%d.json" % [dir, zone]


func clear() -> void:
	for p in pieces:
		if is_instance_valid(p):
			p.queue_free()
	pieces.clear()
	for d in doors:
		for k in ["sprite", "front"]:
			if is_instance_valid(d[k]):
				d[k].queue_free()
	doors.clear()
	for a in ambient:
		if is_instance_valid(a["sprite"]):
			a["sprite"].queue_free()
	ambient.clear()


func build(level: int, zone: int, actors: Node2D) -> void:
	clear()
	_actors = actors
	var path := data_path(level, zone)
	if path.is_empty() or not FileAccess.file_exists(path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		return
	var dir := path.get_base_dir()
	if foreground_on:
		for f in data.get("foreground", []):
			var tex := _tex(dir, str(f.get("file", "")))
			if tex == null:
				continue
			var s := Sprite2D.new()
			s.texture = tex
			s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			s.centered = false
			s.offset = Vector2(-tex.get_width() / 2.0, -tex.get_height())
			# Sorted with the fighters by its base; +1 keeps it in front of the
			# deepest lane it shares a y with.
			s.position = Vector2(float(f.get("x", 0)), float(f.get("y", 0)) + TOP + 1.0)
			s.set_meta("stage_fg", true)
			actors.add_child(s)
			pieces.append(s)
	# Background life: {"file", "x", "y" (top-left, backdrop-local), "frames",
	# "fps", optional "behind_gate"}; a strip of equal cells looping behind the fighters.
	if ambient_on:
		var amb: Array = data.get("ambient", []).duplicate(true)
		var lv: Dictionary = data.get("living", {})
		# Same condition as LivingBG.attach(), independent of call order.
		# Load at runtime: living_bg.gd already preloads this script.
		if living_on and not lv.is_empty() and not load("res://fx/living_bg.gd").zone_config(level, zone).is_empty():
			var rep: Dictionary = lv.get("ambient_replace", {})
			for a in amb:
				if rep.has(str(a.get("file", ""))):
					a["file"] = rep[str(a["file"])]
			# A replacement of "" retires that loop (its motion moved into a layer).
			amb = amb.filter(func(a): return not str(a.get("file", "")).is_empty())
			amb.append_array(lv.get("ambient_add", []))
		for a in amb:
			var at := _tex(dir, str(a.get("file", "")))
			if at == null:
				continue
			var sp := Sprite2D.new()
			sp.texture = at
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.centered = false
			sp.hframes = maxi(1, int(a.get("frames", 1)))
			sp.position = Vector2(float(a.get("x", 0)), float(a.get("y", 0)) + TOP)
			# "behind_gate": inside the L1Z3 hall. Drawn at the backdrop's layer
			# (dressing -5, -5 more = -10), so the closed gate doors (one layer
			# up, zone3/street.gd) cover it and it shows as they open.
			if bool(a.get("behind_gate", false)):
				sp.z_index = -5
			add_child(sp)
			ambient.append({"sprite": sp, "fps": maxf(0.5, float(a.get("fps", 8))), "t": randf() * 4.0})
	if doors_on:
		for d in data.get("doors", []):
			var open_tex := _tex(dir, str(d.get("open", "")))
			var rect: Array = d.get("rect", [])
			var exit: Array = d.get("exit", [])
			if open_tex == null or rect.size() != 4 or exit.size() != 2:
				continue
			var spr := Sprite2D.new()
			spr.texture = open_tex
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.centered = false
			spr.hframes = maxi(1, int(round(float(open_tex.get_width()) / maxf(1.0, float(rect[2])))))
			spr.position = Vector2(float(rect[0]), float(rect[1]) + TOP)
			add_child(spr)                   # under the fighters (this node sits below Actors)
			var front: Sprite2D = null
			var front_tex := _tex(dir, str(d.get("front", "")))
			if front_tex != null:
				front = Sprite2D.new()
				front.texture = front_tex
				front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				front.centered = false
				# Sorted just in front of an enemy standing in the doorway.
				var ex := _spawn_point(rect, exit)
				front.offset = Vector2(float(rect[0]) - ex.x, float(rect[1]) + TOP - ex.y - 1.0)
				front.position = ex + Vector2(0, 1.0)
				actors.add_child(front)
			var sp0 := _spawn_point(rect, exit)
			doors.append({"id": str(d.get("id", "")), "sprite": spr, "front": front,
				"exit": sp0, "enemy": null,
				"face": str(d.get("face", "right")), "t": -1.0, "used_wave": -1,
				"scroll": float(d.get("scroll", 1.0)), "x0": spr.position.x, "exit_x0": sp0.x})
	set_view(_view_left)


# Doors set in a slower-scrolling layer (Level 6 rock plates: "scroll" < 1,
# rect in that layer's coordinates) move with it, so the opening stays fixed to
# the rocks; the enemy still appears at the foot of the opening.
var _view_left := 0.0
func set_view(left: float) -> void:
	_view_left = left
	for d in doors:
		var sc: float = d.get("scroll", 1.0)
		if sc >= 1.0:
			continue
		var dx := roundf(left * (1.0 - sc))
		d["sprite"].position.x = d["x0"] + dx
		d["exit"] = Vector2(d["exit_x0"] + dx, d["exit"].y)
		if d["front"] != null and is_instance_valid(d["front"]):
			d["front"].position.x = d["exit_x0"] + dx


# Where the enemy appears: at the foot of the doorway (just onto the floor),
# under the exit's x, so he walks out of the door rather than popping up on
# the floor in front of it.
const FLOOR_TOP := 377.0
# The exit's own y counts too when it is lower (Kane, Dec 30: L6Z2 exits at 400);
# demo.gd also keeps every door spawn on or in front of the zone's back limit.
func _spawn_point(rect: Array, exit: Array) -> Vector2:
	var y := maxf(float(rect[1]) + float(rect[3]) + TOP + 4.0, FLOOR_TOP)
	if exit.size() > 1:
		y = maxf(y, float(exit[1]))
	return Vector2(float(exit[0]), y)


# The enemy using this door stays hidden until the doors are part open.
func hide_until_open(d: Dictionary, e: Node2D) -> void:
	d["enemy"] = e
	e.visible = false


func _tex(dir: String, file: String) -> Texture2D:
	if file.is_empty():
		return null
	var p := "%s/%s" % [dir, file]
	if ResourceLoader.exists(p):
		return load(p)
	if FileAccess.file_exists(p):          # not imported (tests, user://)
		var img := Image.load_from_file(p)
		return ImageTexture.create_from_image(img) if img != null else null
	return null


# A door inside [left, right] on screen that hasn't been used this wave.
func free_door(left: float, right: float, wave_id: int) -> Dictionary:
	var free: Array = []
	for d in doors:
		var x: float = d["exit"].x
		if x >= left and x <= right and int(d["used_wave"]) != wave_id and float(d["t"]) < 0.0:
			free.append(d)
	return free.pick_random() if not free.is_empty() else {}


func open_door(d: Dictionary, wave_id: int) -> void:
	d["t"] = 0.0
	d["used_wave"] = wave_id


func step(delta: float, hero_rect: Rect2) -> void:
	for a in ambient:
		var sp: Sprite2D = a["sprite"]
		if is_instance_valid(sp):
			a["t"] = float(a["t"]) + delta
			sp.frame = int(float(a["t"]) * float(a["fps"])) % sp.hframes
	for p in pieces:
		if not is_instance_valid(p):
			continue
		var r := Rect2(p.position + p.offset, p.texture.get_size())
		var target := DIM if r.intersects(hero_rect) else 1.0
		p.modulate.a = move_toward(p.modulate.a, target, delta * (1.0 - DIM) / DIM_TIME)
	for d in doors:
		var t: float = d["t"]
		if t < 0.0:
			continue
		t += delta
		d["t"] = t
		var spr: Sprite2D = d["sprite"]
		var opening := 4.0 / DOOR_FPS           # frames 0-4: closed .. open
		var f := 0
		if t < opening:
			f = int(t * DOOR_FPS)
		elif t < opening + DOOR_OPEN_HOLD:
			f = 4
		elif t < opening + DOOR_OPEN_HOLD + 2.0 / DOOR_FPS:
			f = mini(spr.hframes - 1, 5)
		else:
			f = 0
			d["t"] = -1.0
		spr.frame = clampi(f, 0, spr.hframes - 1)
		var en = d.get("enemy")
		if en != null and is_instance_valid(en) and (t >= 2.0 / DOOR_FPS or float(d["t"]) < 0.0):
			en.visible = true
			d["enemy"] = null
