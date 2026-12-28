extends Node2D
# Level 7 · Tartarus Media Network: the practical lights over the three
# backdrops (from the kit's tour.gd studio()), in world coordinates:
#   zone 0 Server Vault  : blinking rack lights
#   zone 1 Master Control: monitor static and two bouncing audio meters
#   zone 2 Press Stage   : red tally lights and twinkling map points
# Positions are in backdrop pixels of the native 2560-wide art; screen y is
# TOP + y. motion_on = false holds them still.

const TOP := 44

static var motion_on := true

# All three zones are Kane's native 2560 backdrops with their lights painted on
# (switched on): a light blinks by drawing its dark "off" housing over it. The
# light lists come from each zone's lights.json (Level7/zoneN/lights.gd).
const ZONE_LIGHTS := [
	preload("res://Level7/zone1/lights.gd"),
	preload("res://Level7/zone2/lights.gd"),
	preload("res://Level7/zone3/lights.gd"),
]
const BEZEL := ["081621", "0c0c1a", "2a0b14"]
const MAP_OFF := "74411f"

var zone := 0
var view_left := 0.0
var clock := 0.0
var _colors := {}
# Kane's light art (Level7/fx/studio_lights): an off/on strip per light,
# monitor static strips and the audio meter glass + bar heights. The code
# still decides which light is off on which frame; only the drawing is his.
const ART_DIR := "res://Level7/fx/studio_lights/"
var _map := {}          # zone -> {"x,y": Texture2D}
var _zone_art: Array = []
var _tex := {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func set_stage(z: int) -> void:
	zone = clampi(z, 0, 2)
	_load_art()
	queue_redraw()


func _art(file: String) -> Texture2D:
	if not _tex.has(file):
		_tex[file] = load(ART_DIR + file) if ResourceLoader.exists(ART_DIR + file) else null
	return _tex[file]


func _load_art() -> void:
	if not _zone_art.is_empty():
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(ART_DIR + "lights_map.json"))
	if parsed is Dictionary:
		_zone_art = parsed["zones"]
	for zi in _zone_art.size():
		var m := {}
		for l in _zone_art[zi]["lights"]:
			m["%d,%d" % [int(l[0]), int(l[1])]] = str(l[2])
		_map[zi] = m


func _light_tex(l: Array) -> Texture2D:
	var m: Dictionary = _map.get(zone, {})
	var f: String = m.get("%d,%d" % [int(l[0]), int(l[1])], "")
	return _art(f) if f != "" else null


func _process(delta: float) -> void:
	if motion_on:
		clock += delta
	queue_redraw()


func _c(hex: String) -> Color:
	if not _colors.has(hex):
		_colors[hex] = Color(hex)
	return _colors[hex]


func _draw() -> void:
	var frame := int(clock * 10.0)
	var lights: Array = ZONE_LIGHTS[zone].LIGHTS
	for i in lights.size():
		var l: Array = lights[i]
		if l[0] + l[2] < view_left - 4.0 or l[0] > view_left + 964.0:
			continue
		var off := false
		var off_colour: String = BEZEL[zone]
		match l[5]:
			"tally", "on_air":
				off = frame % 25 >= 22
			_:
				if zone == 2:  # world-map pins twinkle: mostly dim, now and then bright
					off = sin(frame / 3.0 + i * 13) <= 0.67
					off_colour = MAP_OFF
				else:
					off = (int(frame / 3) + i * 17 + (i % 6) * 7) % 7 < 2
		if off:
			var lt := _light_tex(l)
			if lt != null:
				draw_texture_rect_region(lt, Rect2(l[0], TOP + l[1], l[2], l[3]), Rect2(0, 0, l[2], l[3]))
			else:
				draw_rect(Rect2(l[0], TOP + l[1], l[2], l[3]), _c(off_colour))
	if zone == 1:
		_master_control(frame)


# Monitor static (flat 1-3 px blocks kept inside the glass) and the two audio
# meters (glass cleared, bars rising from the baseline).
func _master_control(frame: int) -> void:
	var z = ZONE_LIGHTS[1]
	var za: Dictionary = _zone_art[1] if _zone_art.size() > 1 else {}
	for k in z.STATIC:
		if k[0] + k[2] < view_left - 4.0 or k[0] > view_left + 964.0:
			continue
		var st: Texture2D = null
		for a in za.get("static", []):
			if int(a["rect"][0]) == int(k[0]) and int(a["rect"][1]) == int(k[1]):
				st = _art(str(a["file"]))
		if st != null:
			draw_texture_rect_region(st, Rect2(k[0], TOP + k[1], k[2], k[3]), Rect2((frame % 8) * k[2], 0, k[2], k[3]))
			continue
		var pal: Array = k[4]
		for i in int(k[2] * k[3] / 10):
			var bw := 1 + (i * 7 + frame) % 3
			var u: int = (i * 137 + frame * 23 + i * frame) % maxi(1, int(k[2]) - bw + 1)
			var v: int = (i * 79 + frame * 13 + i * i) % int(k[3])
			draw_rect(Rect2(k[0] + u, TOP + k[1] + v, bw, 1), _c(pal[(i + frame) % pal.size()]))
	for m in z.METERS:
		if m[0] + m[2] < view_left - 4.0 or m[0] > view_left + 964.0:
			continue
		var glass: Texture2D = null
		var bars: Texture2D = null
		for a in za.get("meters", []):
			if int(a["x"]) == int(m[0]):
				glass = _art(str(a["background_file"]))
				bars = _art(str(a["height_file"]))
		if glass != null:
			draw_texture(glass, Vector2(m[0], TOP + m[1]))
		else:
			draw_rect(Rect2(m[0], TOP + m[1], m[2], m[3]), _c(m[10]))
		var top_room: int = m[4] - m[1] - 3
		for j in int(m[5]):
			var h := roundi(4 + (top_room - 4) * absf(sin(j * 0.6 + clock * (3 + j % 4))))
			if bars != null:
				draw_texture_rect_region(bars, Rect2(m[8] + m[7] * j, TOP + m[1], 4, m[3]), Rect2(clampi(h, 0, 43) * 4, 0, 4, m[3]))
			else:
				draw_rect(Rect2(m[8] + m[7] * j, TOP + m[4] - h, m[6], h), _c(m[9]))
