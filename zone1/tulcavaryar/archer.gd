extends Node2D
signal hit(enemy:Node2D,damage:int,finisher:bool)
signal finished
@export var damage=40
@export var splash_radius=128.0
const RELEASE=1.0
const GAP=0.2083333333
const FALL=2.25
const STEP=0.1666666667
signal fired(index:int)
signal landed(index:int)
const LAND=2.82
const SIZES=[Vector2(224,80),Vector2(160,160),Vector2(66,20),Vector2(256,192),Vector2(48,48),Vector2(64,64),Vector2(48,48),Vector2(96,24),Vector2(256,192),Vector2(160,160),Vector2(160,160),Vector2(160,160)]
var art=[]
var t=-1.0
var aims=[]
var sparks=[[],[],[],[]]
var facing=1
var street_top=373.0   # the zone's top walkable line (support.gd sets it)
const RIPPLE=preload("res://tulcavaryar/wv_root_ripple.png")   # 8 x 256x48, pivot 128,24
const TREES=preload("res://tulcavaryar/wv_woodland_trees.png")  # 992x336
const MATTE=preload("res://tulcavaryar/wv_woodland_matte.png")  # 992x336
const LEAVES=preload("res://tulcavaryar/wv_woodland_leaves.png") # 6 x 16x16
var floor_node:Node2D
var wood_node:Node2D
func _ensure_layers():
	if floor_node!=null:return
	floor_node=Node2D.new()
	floor_node.z_as_relative=false
	floor_node.z_index=-2
	floor_node.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(floor_node)
	floor_node.draw.connect(_draw_floor)
	wood_node=Node2D.new()
	wood_node.top_level=true
	wood_node.z_as_relative=false
	wood_node.z_index=-6
	wood_node.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(wood_node)
	wood_node.draw.connect(_draw_wood)
func _draw_floor():
	if t<0:return
	for i in aims.size():
		var impact=t-LAND-i*STEP
		if impact>=0 and impact<0.66:
			var a=Vector2(aims[i]).round()
			floor_node.draw_texture_rect_region(RIPPLE,Rect2(a-Vector2(128,24),Vector2(256,48)),Rect2(mini(7,int(impact*12))*256,0,256,48))
func _draw_wood():
	if t<0.08 or t>=4.26:return
	var al=smoothstep(0.08,0.74,t)*(1-smoothstep(3.58,4.26,t))
	var line=(get_viewport().get_canvas_transform()*Vector2(0,street_top)).y
	var r=Rect2(480-496,line-336,992,336)
	wood_node.draw_texture_rect_region(MATTE,r,Rect2(0,0,992,336),Color(1,1,1,al))
	wood_node.draw_texture_rect_region(TREES,r,Rect2(0,0,992,336),Color(1,1,1,al))
	for i in 12:
		var x=fposmod(40+i*79+t*14+sin(t*1.3+i)*10,992)-16
		var y=line-320+fposmod(i*53+t*34,300)
		wood_node.draw_texture_rect_region(LEAVES,Rect2(Vector2(x,y).round()-Vector2(8,8),Vector2(16,16)),Rect2((int(t*8)+i)%6*16,0,16,16),Color(1,1,1,al))
func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	for file in ["Circle","Tulcavaryar","Mug-Arrow","Splash","Fire","wv_leaf_charge","wv_shot_accent","wv_leaf_trail","wv_root_burst","aim_rough_1","aim_rough_2","aim_rough_3"]:
		art.append(load(get_script().resource_path.get_base_dir().path_join(file+".png")))
func foes():
	var found=[]
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Node2D and not e.is_queued_for_deletion() and not e.is_in_group("players") and e.is_visible_in_tree() and get_viewport_rect().has_point(e.get_global_transform_with_canvas().origin):
			found.append(e)
	return found
func cast(center:Vector2)->bool:
	if t>=0:return false
	var group=foes()
	global_position=center
	aims.clear()
	if group.is_empty():
		# Nobody on screen: the arrows still fly, into the street ahead.
		facing=1
		for i in 4:
			aims.append(Vector2(260+i*70,(i%2)*14-6))
			sparks[i].clear()
	else:
		group.sort_custom(func(a,b):return a.global_position.x<b.global_position.x)
		facing=-1 if group[0].global_position.x+group[-1].global_position.x<2*center.x else 1
		if facing<0:group.reverse()
		for i in 4:
			aims.append(to_local(group[i%group.size()].global_position))
			sparks[i].clear()
	t=0.0
	return true

func cancel():
	if t<0:return
	t=-1.0
	queue_redraw()
	finished.emit()

func _process(dt):
	if t<0:return
	var prev=t
	t+=dt
	for i in 4:
		var release=RELEASE+i*GAP
		if prev<release and t>=release:
			fired.emit(i)
			if t<0:return
	for i in 4:
		var land=LAND+i*STEP
		if prev<land and t>=land:
			landed.emit(i)
			if t<0:return
			for e in foes():
				if not is_instance_valid(e):continue
				var p=to_local(e.global_position)
				if p.distance_to(aims[i])<=splash_radius:
					sparks[i].append(p-Vector2(0,57))
					hit.emit(e,damage,true)
					if t<0:return
	queue_redraw()
	if t>=4.35:cancel()

func tiles():
	var fade=smoothstep(0.18,0.54,t)*(1-smoothstep(3.53,4.19,t))
	var out=[[0,0,0,0,1,1,smoothstep(0,0.22,t)*(1-smoothstep(3.9,4.35,t)),0]]
	var frame=0
	if t>=0.54 and t<0.85:
		frame=1
	elif t>=0.85 and t<1.98:
		frame=2
		for k in 4:
			var elapsed=t-RELEASE-k*GAP
			if elapsed>=-0.00001:
				frame=3 if elapsed<0.076 else (4 if elapsed<0.119 or k==3 else 2)
	elif t>=1.98:
		frame=5
	if t>=0.74 and t<1.98:out.append([5,int(t*12)%6,19*facing,-116,1,1,1,0])   # leaf charge behind her
	# V2 aim in-betweens (Kane's roughs, pilot): ready -> raised over 0.64-0.85 in 0.07 s steps.
	var rough=-1
	if t>=0.64 and t<0.85:rough=clampi(int((t-0.64)/0.07),0,2)
	if rough>=0:out.append([9+rough,0,0,-71,facing,1,fade,0])
	else:out.append([1,frame,0,-71,facing,1,fade,0])
	for k in 4:
		var se=t-RELEASE-k*GAP
		if se>=0 and se<0.2:out.append([6,int(se*20),19*facing,-116,1,1,1,0])   # shot accent
	var angle=-0.51
	var start=Vector2(19,-116)
	if frame==2:
		out.append([2,0,start.x*facing,start.y,facing,1,1,angle*facing])
	var top=get_global_transform_with_canvas().affine_inverse()*Vector2.ZERO
	for i in 4:
		var age=t-RELEASE-i*GAP
		if age>=-0.00001 and age<0.55:
			var u=maxf(age,0.0)
			var direction=Vector2.from_angle(angle)
			var speed=maxf(1320.0,(start.y-top.y+40.0)/(-direction.y*0.54))
			var p=start+direction*speed*u
			out.append([7,int(t*20)%6,p.x*facing,p.y,facing,1,1,angle*facing])   # leaf trail behind the mug
			out.append([2,0,p.x*facing,p.y,facing,1,1,angle*facing])
		var aim=aims[i]
		var u=(t-FALL-i*STEP)/(LAND-FALL)
		if u>=0 and u<1:
			var y=lerpf(top.y-36,aim.y-83,u*(0.55+0.45*u))
			out.append([7,int(t*20)%6,aim.x,y,1,1,1,PI/2])
			out.append([2,0,aim.x,y,1,1,1,PI/2])
		var impact=t-LAND-i*STEP
		if impact>=0 and impact<0.75:
			out.append([8,int(impact*16),aim.x,aim.y,1,1,1,0])   # root burst, pivot 128,186 on the feet
			if impact<0.15:
				for p in sparks[i]:out.append([4,3+int(impact*20),p.x,p.y,1,1,1,0])
	return out

func _draw():
	_ensure_layers()
	floor_node.queue_redraw()
	wood_node.global_transform=get_viewport().get_canvas_transform().affine_inverse()
	wood_node.queue_redraw()
	if t<0:return
	for b in tiles():
		var s=SIZES[b[0]]
		var cols=int(art[b[0]].get_width()/s.x)
		var origin=Vector2(b[1]%cols,floori(float(b[1])/cols))*s
		draw_set_transform(Vector2(b[2],b[3]),b[7],Vector2(b[4],b[5]))
		var r=Rect2(-s/2,s)
		if b[0]==7:r=Rect2(Vector2(-33-90,-12),s)   # trail pivot 90,12 touches the back of the 66-wide mug
		elif b[0]==8:r=Rect2(-Vector2(128,186),s)
		draw_texture_rect_region(art[b[0]],r,Rect2(origin,s),Color(1,1,1,b[6]),false,true)
	draw_set_transform(Vector2.ZERO)
