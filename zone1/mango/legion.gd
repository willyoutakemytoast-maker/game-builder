extends Node2D
signal hit(enemy:Node2D,damage:int,finisher:bool)
signal finished
@export var rifle_damage=2
@export var tank_damage=24
var t=-1.0
var cast_origin=Vector2.ZERO
var art=[]
var sparks=[]
var sounds=[]
const SIZES=[Vector2(224,80),Vector2(128,128),Vector2(96,80),Vector2(288,104),Vector2(48,48),Vector2(160,160)]
func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	var dir=get_script().resource_path.get_base_dir()
	for file in ["Circle","Commander","Infantry","Tank","Fire","Burst"]:
		art.append(load(dir.path_join(file+".png")))
	for file in ["Volley","Cannon"]:
		var audio=AudioStreamPlayer.new()
		audio.bus="SFX"
		add_child(audio)
		audio.stream=load(dir.path_join(file+".wav"))
		sounds.append(audio)
func cast(center:Vector2)->bool:
	if t>=0:return false
	global_position=center
	# Lock the squad to the street: positions are laid out from where the screen was at cast time.
	cast_origin=get_global_transform_with_canvas().origin
	t=0
	return true
func cancel():
	if t<0:return
	t=-1
	sparks.clear()
	for audio in sounds:audio.stop()
	queue_redraw()
	finished.emit()
func _process(dt):
	if t<0:return
	var prev=t
	t+=dt
	for i in 9:
		var moment=4.65 if i==8 else 2.35+0.24*i
		if prev>=moment or t<moment:continue
		var final=i==8
		if DisplayServer.get_name()!="headless":sounds[int(final)].play()
		for e in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(e) or not e is Node2D or e.is_in_group("players") or e.is_queued_for_deletion() or not e.is_visible_in_tree():continue
			if not get_viewport_rect().has_point(e.get_global_transform_with_canvas().origin):continue
			var p=to_local(e.global_position)+Vector2(8*sin(i*4),-46 if final else -60+12*cos(i*2))
			sparks.append([p,moment,final])
			hit.emit(e,tank_damage if final else rifle_damage,final)
			if t<0:return
	queue_redraw()
	if t>=6.8:cancel()
func tiles():
	var out=[]
	var front=[]
	var origin=cast_origin
	var f=0 if t<0.68 or t>5.5 else (1 if t<1.05 or t>5.18 else 2)
	var fade=smoothstep(0.21,0.57,t)*(1-smoothstep(6.13,6.57,t))
	out.append([0,0,0,0,1,1,smoothstep(0,0.24,t)*(1-smoothstep(6.28,6.77,t))])
	var commander=[1,f,0,-62,1,1,fade]
	# Vertical file sorted by foot position.
	var travel=clampf((t-1.39)/0.78,0,1)-clampf((t-5.08)/0.76,0,1)
	for i in 4:
		var pos=Vector2(80-140*(1-travel),368+51*i)
		var running=travel<0.99999
		var face=-1 if t>5.08 else 1
		var frame=int(t*12+i)%2 if running else 2
		var a=t-2.35
		var shoot=a>=0 and a<1.92 and fmod(a,0.24)<0.13
		var layer=out if pos.y<origin.y else front
		pos-=origin
		pos.y-=39+int(frame==1)*3
		if shoot:pos.x-=2
		layer.append([2,frame,pos.x,pos.y,face,1,1])
		if shoot:layer.append([4,int(fmod(a,0.24)*21),pos.x+36,pos.y-18,1,1,1])
	out.append(commander)
	out.append_array(front)
	var impact=t-4.65
	var roll=smoothstep(1.06,2.33,t)-smoothstep(5.31,6.72,t)
	var tank=Vector2(lerpf(-155,282,roll),483)-origin
	if impact>=0:tank.x-=16*exp(-impact*8)
	out.append([3,0,tank.x,tank.y,1,1,1])
	if impact>=0 and impact<0.21:out.append([4,int(impact*14),tank.x+152,tank.y-20,3,3,1])
	for spark in sparks:
		var age=t-spark[1]
		var p=spark[0]
		if spark[2] and age<0.6:out.append([5,int(age*20),p.x,p.y,1,1,1])
		elif not spark[2] and age<0.125:out.append([4,3+int(age*24),p.x,p.y,1,1,1])
	return out
func _draw():
	if t<0:return
	for b in tiles():
		var s=SIZES[b[0]]
		var cols=int(art[b[0]].get_width()/s.x)
		draw_set_transform(Vector2(b[2],b[3]).round(),0,Vector2(b[4],b[5]))
		draw_texture_rect_region(art[b[0]],Rect2(-s/2,s),Rect2(Vector2(b[1]%cols,floori(float(b[1])/cols))*s,s),Color(1,1,1,b[6]))
	draw_set_transform(Vector2.ZERO)
