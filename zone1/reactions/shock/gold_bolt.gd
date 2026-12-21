extends Node2D
var tip=Vector2.ZERO
var time=0.0
var noise=RandomNumberGenerator.new()
func strike(source:Vector2, target:Vector2):
	global_position=source
	tip=to_local(target)
	time=0.55
	queue_redraw()
func _process(dt):
	if time>0:
		time=maxf(0.0,time-dt)
		queue_redraw()
func _draw():
	if time<=0:return
	noise.seed=int(time*12)
	var points=PackedVector2Array([Vector2.ZERO])
	for i in range(1,18):
		points.append(tip*i/18.0+Vector2(noise.randf_range(-24,24),noise.randf_range(-6,6)))
	points.append(tip)
	for layer in [[21,"ff8c002d"],[10,"ffa30085"],[5,"ffdc24"],[2.5,"fffde6"]]:
		var tint=Color(layer[1])
		tint.a*=minf(1,time*6)
		draw_polyline(points,tint,layer[0])
