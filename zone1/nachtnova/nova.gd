extends Node2D
signal hit(enemy:Node2D,damage:int,finisher:bool)
signal finished
@export var damage=40
var snap=AudioStreamPlayer.new()
var crash=AudioStreamPlayer.new()
var t=-1.0
var locks=[]
var art=[]
var sizes=[Vector2(224,80),Vector2(128,128),Vector2(192,64),Vector2(224,80),Vector2(96,96),Vector2(288,144),Vector2(192,160)]
func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(snap)
	add_child(crash)
	snap.bus="SFX"
	crash.bus="SFX"
	snap.stream=load(get_script().resource_path.get_base_dir().path_join("snap.wav"))
	crash.stream=load(get_script().resource_path.get_base_dir().path_join("crash.wav"))
	for name_ in ["Circle","NachtNova","Cars","Circle","Nova","ws_sky_tear","ws_fall_trail"]:
		art.append(load(get_script().resource_path.get_base_dir().path_join(name_+".png")))
func cast(center:Vector2)->bool:
	if t>=0:return false
	global_position=center
	locks.clear()
	t=0.0
	return true
func eligible(e):
	return is_instance_valid(e) and e is Node2D and e.is_in_group("enemies") and not e.is_in_group("players") and not e.is_queued_for_deletion() and e.is_visible_in_tree() and get_viewport_rect().has_point(e.get_global_transform_with_canvas().origin)
func cancel():
	if t<0:return
	t=-1.0
	locks.clear()
	queue_redraw()
	finished.emit()
func _process(dt):
	if t<0:return
	var prev=t
	t+=dt
	if prev<1.25 and t>=1.25:
		if DisplayServer.get_name()!="headless":snap.play()
		var cars=range(8)
		cars.shuffle()
		var foes=get_tree().get_nodes_in_group("enemies").filter(eligible)
		foes.shuffle()
		for i in 4:
			var e=null if foes.is_empty() else foes[i%foes.size()]
			var p=get_global_transform_with_canvas().affine_inverse()*Vector2(390+140*i,445)
			locks.append({"car":cars[i],"time":2.35+0.65*i,"unit":e,"point":to_local(e.global_position) if e!=null else p})
	for m in locks:
		if prev>=m.time:continue
		if eligible(m.unit) and prev<m.time-0.52:m.point=to_local(m.unit.global_position)
		if t>=m.time:
			if DisplayServer.get_name()!="headless":crash.play()
			for e in get_tree().get_nodes_in_group("enemies"):
				if not eligible(e):continue
				var diff=(to_local(e.global_position)-m.point).abs()
				if diff.x<=72 and diff.y<=26:hit.emit(e,damage,true)
				if t<0:return
	queue_redraw()
	if t>=5.85:cancel()
func pose():
	if t<0.75 or t>=4.82:return 0
	if t<0.97:return 1
	if t<1.25:return 2
	if t<1.52:return 3
	if t<4.45:return 4
	return 5
# Wrecking Sky V2 floor layer (Kane, test only): cracks, shards, smoke, dust and the
# wheel puffs draw here at z -2, on the floor and behind every fighter.
const CRACKS=preload("res://nachtnova/ws_floor_cracks.png")   # 8 x 272x80, pivot 136,40
const SHARDS=preload("res://nachtnova/ws_shards.png")         # 3 x 320x160, pivot 160,150
const SMOKE=preload("res://nachtnova/ws_smoke.png")           # 6 x 336x176, pivot 168,168
const DUST=preload("res://nachtnova/ws_dust_clear.png")       # 4 x 336x80, pivot 168,72
var floor_node:Node2D
func _ensure_floor():
	if floor_node!=null:return
	floor_node=Node2D.new()
	floor_node.z_as_relative=false
	floor_node.z_index=-2
	floor_node.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(floor_node)
	floor_node.draw.connect(_draw_floor)
func _draw_floor():
	if t<0:return
	for m in locks:
		var a=t-m.time
		if a<0 or a>=0.95:continue
		var p:Vector2=m.point.round()
		var cf=int(a*12) if a<0.25 else clampi(3+int((a-0.25)*9),3,7)
		if a<0.88:floor_node.draw_texture_rect_region(CRACKS,Rect2(p-Vector2(136,40),Vector2(272,80)),Rect2(mini(cf,7)*272,0,272,80))
		if a<0.15:floor_node.draw_texture_rect_region(SHARDS,Rect2(p-Vector2(160,150),Vector2(320,160)),Rect2(mini(2,int(a*20))*320,0,320,160))
		if a>=0.15 and a<0.66:floor_node.draw_texture_rect_region(SMOKE,Rect2(p-Vector2(168,168),Vector2(336,176)),Rect2(mini(5,int((a-0.15)*12))*336,0,336,176))
		if a>=0.66:floor_node.draw_texture_rect_region(DUST,Rect2(p-Vector2(168,72),Vector2(336,80)),Rect2(mini(3,int((a-0.66)*14))*336,0,336,80))
		if a<0.36:
			for side in [-1,1]:
				var c=Vector2(p.x+side*56,p.y-10)
				var d=Vector2(96,96*0.65)
				floor_node.draw_texture_rect_region(art[4],Rect2(c-d/2,d),Rect2(Vector2(int(a*25)%10*96,0),Vector2(96,96)))
func tiles():
	var f=pose()
	var out=[[0,0,0,0,1,1,smoothstep(0,0.3,t)*(1-smoothstep(5.25,5.8,t))],
	[1,f,[-3,2,5,-3,2,5][f],-60,1,1,smoothstep(0.2,0.58,t)*(1-smoothstep(5.08,5.65,t))]]
	if t>=1.25 and t<1.55:
		out.append([4,int((t-1.25)*30),24,-106,0.47,0.47,1])
	var top=(get_global_transform_with_canvas().affine_inverse()*Vector2(0,44)).y
	for m in locks:
		var a=t-m.time
		if a< -0.85 or a>0.95:continue
		var p=m.point
		if a<0:out.append([3,0,p.x,p.y,0.78,0.42,0.85])
		if a< -0.52:continue
		if a<-0.055:
			var tf=clampi(int((a+0.85)*15),0,2) if a<-0.65 else (3+int((a+0.65)*10)%3 if a<-0.25 else clampi(6+int((a+0.25)/0.0975),6,7))
			var tear_y=(get_global_transform_with_canvas().affine_inverse()*Vector2(0,116)).y
			out.append([5,tf,p.x,tear_y,1,1,1])
		var base=p.y-[31,32,32,32,29,29,31,29][m.car]
		var y=lerpf(top-33,base,pow(1+a/0.52,2)) if a<0 else base-absf(sin(a*15))*22*exp(-6*a)
		if a<0.1:out.append([6,int((a+0.52)*20)%6,p.x,y-76,1,1,1.0-smoothstep(0.0,0.1,a)])   # trail, pivot 96,156 on the car centre
		out.append([2,m.car,p.x,y,1,1,1-smoothstep(0.61,0.95,a)])
	return out
func _draw():
	_ensure_floor()
	floor_node.queue_redraw()
	if t<0:return
	for b in tiles():
		var s=sizes[b[0]]
		var cols=int(art[b[0]].get_width()/s.x)
		var dst=s*Vector2(b[4],b[5])
		var src=Vector2(b[1]%cols,floori(float(b[1])/cols))*s
		if b[0]==2 or b[0]==6:
			var top=(get_global_transform_with_canvas().affine_inverse()*Vector2(0,44)).y
			if b[0]==6:
				var cut6=maxf(0,top-(b[3]-80))
				if cut6>=160:continue
				src.y+=cut6
				s.y-=cut6
				dst.y-=cut6
				b[3]+=cut6/2
				draw_set_transform(Vector2(b[2],b[3]),0.0)
				draw_texture_rect_region(art[6],Rect2(-dst/2,dst),Rect2(src,s),Color(1,1,1,b[6]))
				continue
			var cut=maxf(0,top-b[3]+32)
			if cut>=64:continue
			src.y+=cut
			s.y-=cut
			dst.y-=cut
			b[3]+=cut/2
		draw_set_transform(Vector2(b[2],b[3]),b[7] if b.size()>7 else 0.0)
		draw_texture_rect_region(art[b[0]],Rect2(-dst/2,dst),Rect2(src,s),Color(1,1,1,b[6]))
