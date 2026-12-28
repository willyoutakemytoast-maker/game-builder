extends Node2D
# Level 7 · Tartarus Media Network: the practical lights over the three
# backdrops (from the kit's tour.gd studio()), in world coordinates:
#   zone 0 Server Vault  : blinking rack lights
#   zone 1 Master Control: monitor static and two bouncing audio meters
#   zone 2 Press Stage   : red tally lights and twinkling map points
# Positions are in the kit's original artwork grid (1672 wide, 244/241/250
# high) and scaled onto the 2560 x 330 upper backdrop. motion_on = false
# holds them still.

const TOP := 44
const ART_H := [244, 241, 250]

static var motion_on := true

# Server Vault (zone 0) is the redrawn native 2560 backdrop with its rack lights
# painted on; each blinks off (a dark bezel drawn over it) part of the time.
const VAULT := preload("res://Level7/zone1/vault_lights.gd")
const BEZEL := "081621"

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


# The backdrops are drawn in even 2 x 2 pixels (tools/pixel_clean.py), so the
# lights snap to that grid too and are never thinner than one art pixel.
func _lamp(u: float, v: float, w: int, h: int, hex: String) -> void:
	var x := roundi(u * 2560.0 / 1672.0) & ~1
	if x + w < view_left - 4.0 or x > view_left + 964.0:
		return
	var y := (TOP + roundi(v * 330.0 / ART_H[zone])) & ~1
	draw_rect(Rect2(x, y, maxi(2, (w + 1) & ~1), maxi(2, (h + 1) & ~1)), _c(hex))


func _draw() -> void:
	var frame := int(clock * 10.0)
	match zone:
		0:
			var lights: Array = VAULT.LIGHTS
			for i in lights.size():
				var l: Array = lights[i]
				if l[0] + l[2] < view_left - 4.0 or l[0] > view_left + 964.0:
					continue
				if (int(frame / 3) + i * 17 + (i % 6) * 7) % 7 < 2:
					draw_rect(Rect2(l[0], TOP + l[1], l[2], l[3]), _c(BEZEL))
		1:
			for k in [[526, 42, 29, 21], [531, 98, 44, 34], [1176, 105, 47, 31]]:
				if k[0] * 1.53 < view_left - 110.0 or k[0] * 1.53 > view_left + 980.0:
					continue
				for i in 96:
					var u: int = (i * 137 + frame * 23 + i * frame) % int(k[2])
					var v: int = (i * 79 + frame * 13 + i * i) % int(k[3])
					_lamp(k[0] + u, k[1] + v, 3, 1, ["d8eeff", "192861", "979bff"][i % 3])
			for j in 13:
				var h := roundi(4 + 8 * absf(sin(j * 0.6 + clock * (3 + j % 4))))
				_lamp(713 + 6 * j, 123, 4, h, "00eab3")
				_lamp(1041 + 8 * j, 123, 4, h, "f468ff")
		2:
			for u in [91, 1610]:
				_lamp(u, 89, 9, 4, "ff3236" if frame % 25 < 22 else "a42026")
			for i in 12:
				var a := frame / 3.0 + i * 13
				var col := 435 + int(105 * cos(i * 2.7))
				var row := 109 + int(43 * sin(i * 1.3))
				if sin(a) > 0.67:
					_lamp(col, row, 3, 3, "ffedad")
