extends Node2D
signal hit(enemy:Node2D,damage:int,finisher:bool)
signal finished
@export var rifle_damage=2
@export var tank_damage=24
var t=-1.0
var cast_origin=Vector2.ZERO
var art=[]
var sparks=[]
const MOON=preload("res://mango/ll_wicked_moon.png")        # 5x4 of 240x240, centre
const SPARK=preload("res://mango/ll_arcade_spark.png")      # 3 x 64x64, centre
const ACCENT=preload("res://mango/ll_final_blast_accent.png") # 12 x 192x192, centre
const SHOCK=preload("res://mango/ll_ground_shock.png")      # 8 x 320x64, pivot 160,32
const DUST=preload("res://mango/ll_tread_dust.png")         # 6 x 96x40, pivot 48,36
var layers=[]
func _tank_at(time:float)->Vector2:
	var roll=smoothstep(1.06,2.33,time)-smoothstep(5.31,6.72,time)
	return Vector2(lerpf(-155,282,roll),483)-cast_origin
func _draw_moon(n:Node2D):
	if t<0.35 or t>=6.48:return
	var f=0
	if t<1.0:f=clampi(int((t-0.35)*8),0,4)
	elif t<4.65 or (t>=5.15 and t<5.8):f=5+int(t*6)%4
	elif t<5.15:f=10+clampi(int((t-4.65)*10),0,4)
	else:f=15+clampi(int((t-5.8)*7.5),0,4)
	n.draw_texture_rect_region(MOON,Rect2(Vector2(500,166)-cast_origin-Vector2(120,120),Vector2(240,240)),Rect2((f%5)*240,floori(f/5.0)*240,240,240))
func _draw_floor(n:Node2D):
	if t<0:return
	# Tread dust: a puff every 0.1 s at the rear tread while the tank rolls.
	for w in [[1.06,2.33],[5.31,6.72]]:
		var k=0
		while w[0]+k*0.1<w[1]:
			var tk=w[0]+k*0.1
			var age=t-tk
			if age>=0 and age<0.4:
				var p=_tank_at(tk)+Vector2(-110,48)
				n.draw_texture_rect_region(DUST,Rect2(p.round()-Vector2(48,36),Vector2(96,40)),Rect2(mini(5,int(age*15))*96,0,96,40))
			k+=1
	for spark in sparks:
		var age=t-spark[1]
		if spark[2] and age>=0 and age<0.57:
			var feet=Vector2(spark[0])+Vector2(0,46)
			n.draw_texture_rect_region(SHOCK,Rect2(feet.round()-Vector2(160,32),Vector2(320,64)),Rect2(mini(7,int(age*14))*320,0,320,64))
var sounds=[]
const SIZES=[Vector2(224,80),Vector2(128,128),Vector2(96,80),Vector2(288,104),Vector2(48,48),Vector2(160,160),Vector2(64,64),Vector2(192,192)]
func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	var dir=get_script().resource_path.get_base_dir()
	for file in ["Circle","Commander","Infantry","Tank","Fire","Burst","ll_arcade_spark","ll_final_blast_accent"]:
		art.append(load(dir.path_join(file+".png")))
	for file in ["Volley","Cannon"]:
		var audio=AudioStreamPlayer.new()
		audio.bus="SFX"
		add_child(audio)
		audio.stream=load(dir.path_join(file+".wav"))
		sounds.append(audio)
	# Lunar Legion native FX (Kane, test only): moon behind the fighters (z -4), dust and
	# shock on the floor (z -2); both draw in this kit's space.
	for z in [-4, -2]:
		var n=Node2D.new()
		n.z_as_relative=false
		n.z_index=z
		n.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(n)
		n.draw.connect(_draw_moon.bind(n) if z==-4 else _draw_floor.bind(n))
		layers.append(n)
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
		if spark[2] and age<0.6:
			out.append([5,int(age*20),p.x,p.y,1,1,1])
			out.append([7,int(age*20),p.x,p.y,1,1,1])   # Kane's violet/amber accent over Burst
		elif not spark[2] and age<0.125:out.append([6,mini(2,int(age*24)),p.x,p.y,1,1,1])   # arcade spark
	return out
func _draw():
	for n in layers:n.queue_redraw()
	if t<0:return
	for b in tiles():
		var s=SIZES[b[0]]
		var cols=int(art[b[0]].get_width()/s.x)
		draw_set_transform(Vector2(b[2],b[3]).round(),0,Vector2(b[4],b[5]))
		draw_texture_rect_region(art[b[0]],Rect2(-s/2,s),Rect2(Vector2(b[1]%cols,floori(float(b[1])/cols))*s,s),Color(1,1,1,b[6]))
	draw_set_transform(Vector2.ZERO)
