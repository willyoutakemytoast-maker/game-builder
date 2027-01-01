extends Node2D
signal hit(enemy:Node2D,damage:int,finisher:bool)
signal finished
@export var damage=5
@export var enemies_group=&"enemies"
@export var players_group=&"players"
@export var reduced_flash=false
var t=-1.0
var sheet:Texture2D
var circle:Texture2D
var flashes:Texture2D
var points=[]
var impact_time=-1.0
# Tartarus Security V4 native FX (Kane, test only), 1:1 at kit scale.
const DOOR_L=preload("res://cora/sec_door_left.png")    # 8 x 112x200, pivot 112,198 (seam)
const DOOR_R=preload("res://cora/sec_door_right.png")   # 8 x 112x200, pivot 0,198 (seam)
const HIT_FX=preload("res://cora/sec_impact.png")       # 3 x 64x64, centre
const SMOKE_FX=preload("res://cora/sec_smoke.png")      # 6 x 64x64, centre
const FINALE_FX=preload("res://cora/sec_finale.png")    # 10 x 160x160, centre
var facing=1
var hit_log=[]   # [time, points, n] so smoke/finale outlive the next hit's point reset
var muzzles=[[[[-126,-121],[-139,-105],[-139,-83],[-118,-65],[-96,-56]],[[127,-121],[137,-107],[125,-87],[140,-75],[116,-59]]],[[[-124,-125],[-138,-110],[-139,-88],[-119,-69],[-98,-59]],[[127,-121],[137,-107],[125,-87],[140,-75],[116,-59]]],[[[-126,-121],[-139,-105],[-139,-83],[-118,-65],[-96,-56]],[[125,-125],[136,-112],[125,-91],[141,-80],[118,-63]]]]
func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	var dir=get_script().resource_path.get_base_dir()
	flashes=load(dir.path_join("Cora-Flashes.png"))
	sheet=load(dir.path_join("Cora-Grip.png"))
	circle=load(dir.path_join("Circle.png"))
func cast(center:Vector2)->bool:
	if t>=0:return false
	global_position=center
	t=0.0
	hit_log.clear()
	return true
func targets():
	var found=[]
	for e in get_tree().get_nodes_in_group(enemies_group):
		if not e is Node2D or e.is_in_group(players_group) or e.is_queued_for_deletion() or not e.is_visible_in_tree():continue
		if get_viewport_rect().has_point(e.get_global_transform_with_canvas().origin):found.append(e)
	return found
func cancel():
	if t<0:return
	t=-1.0
	points.clear()
	hit_log.clear()
	impact_time=-1.0
	queue_redraw()
	finished.emit()
func _process(dt):
	if t<0:return
	var prev=t
	t+=dt
	for n in 10:
		var time=1.46+n*0.26
		if prev<time and t>=time:
			points.clear()
			impact_time=time
			for e in targets():
				if t<0:return
				if is_instance_valid(e) and not e.is_queued_for_deletion():
					var marker=e.get_node_or_null("ImpactPoint")
					var offset=Vector2(5*sin(n*1.7+points.size()),-60+7*cos(points.size()*3+n*4))
					points.append(to_local(marker.global_position) if marker is Node2D else to_local(e.global_position)+offset)
					hit.emit(e,damage,n==9)
			hit_log.append([time,points.duplicate(),n])
	queue_redraw()
	if t>=5.65:cancel()
func pose(at:float)->int:
	if at<0.84:return 0
	if at<0.96:return 1
	if at<1.07:return 2
	if at<1.17:return 3
	if at<1.27:return 4
	if at<1.30:return 5
	if at<3.86:return [5,6,5,7][floori((at-1.30)*16)%4]
	if at<4.12:return 5
	if at<4.25:return 4
	if at<4.38:return 3
	if at<4.51:return 2
	if at<4.64:return 1
	return 0
func _draw():
	if t<0:return
	var fade=smoothstep(0.14,0.47,t)*(1-smoothstep(4.93,5.43,t))
	var firing=t>=1.3 and t<3.86
	draw_texture(circle,Vector2(-112,-40),Color(1,1,1,smoothstep(0,0.25,t)*(1-smoothstep(4.9,5.4,t))))
	var frame=pose(t)
	draw_texture_rect_region(sheet,Rect2(-192,-176,384,192),Rect2(frame%4*384,floori(frame/4.0)*192,384,192),Color(1,1,1,fade))
	# Security doors in front of Cora: emerge, slide 66 px outward (a move, not a stretch), sink.
	if t>=0.05 and t<1.36:
		var df=clampi(int((t-0.05)*14),0,3) if t<0.96 else clampi(4+int((t-0.96)*10),4,7)
		var slide=66.0*smoothstep(0.30,0.87,t)
		draw_texture_rect_region(DOOR_L,Rect2(Vector2(-112-slide,-198),Vector2(112,200)),Rect2(df*112,0,112,200))
		draw_texture_rect_region(DOOR_R,Rect2(Vector2(slide,-198),Vector2(112,200)),Rect2(df*112,0,112,200))
	if reduced_flash:return
	var tick=floori((t-1.30)*24)
	if firing:
		for side in 2:
			for k in 3:
				var n=tick-k
				if n<0 or (n+side)%3==2:continue
				var slot=(n*3+side)%5
				var tip=muzzles[frame-5][side][slot]
				var d=side*2-1
				draw_set_transform(Vector2(tip[0],tip[1]),d*(slot-2)*0.115,Vector2(d,1))
				draw_texture_rect_region(flashes,Rect2(-24,-24,48,48),Rect2(k*48,0,48,48))
		draw_set_transform(Vector2.ZERO)
	for h in hit_log:
		var age=t-float(h[0])
		if age<0:continue
		for point in h[1]:
			var c=Vector2(point).round()
			if int(h[2])==9:
				if age<0.5:draw_texture_rect_region(FINALE_FX,Rect2(c-Vector2(80,80),Vector2(160,160)),Rect2(int(age*20)*160,0,160,160))
			else:
				if age<0.3:draw_texture_rect_region(SMOKE_FX,Rect2(c-Vector2(32,32),Vector2(64,64)),Rect2(int(age*20)*64,0,64,64))
				if age<0.125:draw_texture_rect_region(HIT_FX,Rect2(c-Vector2(32,32),Vector2(64,64)),Rect2(mini(2,int(age*24))*64,0,64,64))
