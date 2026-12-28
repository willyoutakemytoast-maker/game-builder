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


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func set_stage(z: int) -> void:
	zone = clampi(z, 0, 2)
	queue_redraw()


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
			draw_rect(Rect2(l[0], TOP + l[1], l[2], l[3]), _c(off_colour))
	if zone == 1:
		_master_control(frame)


# Monitor static (flat 1-3 px blocks kept inside the glass) and the two audio
# meters (glass cleared, bars rising from the baseline).
func _master_control(frame: int) -> void:
	var z = ZONE_LIGHTS[1]
	for k in z.STATIC:
		if k[0] + k[2] < view_left - 4.0 or k[0] > view_left + 964.0:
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
		draw_rect(Rect2(m[0], TOP + m[1], m[2], m[3]), _c(m[10]))
		var top_room: int = m[4] - m[1] - 3
		for j in int(m[5]):
			var h := roundi(4 + (top_room - 4) * absf(sin(j * 0.6 + clock * (3 + j % 4))))
			draw_rect(Rect2(m[8] + m[7] * j, TOP + m[4] - h, m[6], h), _c(m[9]))
