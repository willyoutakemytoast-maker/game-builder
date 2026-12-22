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
func _draw():
	if age<0:return
	for r in rules.radii(age,phase).values():
		draw_set_transform(Vector2.ZERO,0,Vector2(1,1.0/3))
		draw_arc(Vector2.ZERO,r,0,TAU,128,Color("bf3528ad"),24)
		draw_arc(Vector2.ZERO,r,0,TAU,128,Color("ff8838"),10)
		draw_arc(Vector2.ZERO,r,0,TAU,128,Color("fff1a8"),4)
