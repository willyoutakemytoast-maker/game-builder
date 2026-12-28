extends Node2D
signal wave(index:int, radius:float)
var rules=preload("rules.gd").new()
var age=-1.0
var phase=1
func start(value:int):
	age=0.0
	phase=value
	queue_redraw()
func _physics_process(dt):
	if age<0:return
	age+=dt
	for k in rules.radii(age,phase):
		wave.emit(k,rules.radii(age,phase)[k])
	if age>3.11:age=-1.0
	queue_redraw()
# Kane's fire ring: 4 x 400x144 at 8 fps, centreline 192x64, scaled to each
# wave's radius (same 3:1 squash as before).
const FIRE_RING := preload("res://Menoga/fx/fire_ring.png")
func _draw():
	if age<0:return
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var f := int(age*8.0)%4
	for r in rules.radii(age,phase).values():
		var k: float = float(r)/192.0
		draw_texture_rect_region(FIRE_RING, Rect2(Vector2(-200,-72)*k, Vector2(400,144)*k), Rect2(f*400,0,400,144))
