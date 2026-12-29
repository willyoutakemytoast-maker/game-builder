extends Node2D
signal hit(enemy:Node2D,damage:int,finisher:bool)
signal finished
@export var damage=40
var snap=AudioStreamPlayer.new()
var crash=AudioStreamPlayer.new()
var t=-1.0
var locks=[]
var art=[]
var sizes=[Vector2(224,80),Vector2(128,128),Vector2(192,64),Vector2(224,80),Vector2(96,96)]
func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(snap)
	add_child(crash)
	snap.bus="SFX"
	crash.bus="SFX"
	snap.stream=load(get_script().resource_path.get_base_dir().path_join("snap.wav"))
	crash.stream=load(get_script().resource_path.get_base_dir().path_join("crash.wav"))
	for name_ in ["Circle","NachtNova","Cars","Circle","Nova"]:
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
		var base=p.y-[31,32,32,32,29,29,31,29][m.car]
		var y=lerpf(top-33,base,pow(1+a/0.52,2)) if a<0 else base-absf(sin(a*15))*22*exp(-6*a)
		out.append([2,m.car,p.x,y,1,1,1-smoothstep(0.61,0.95,a)])
		if a>=0 and a<0.36:
			for side in [-1,1]:
				out.append([4,int(a*25),p.x+side*56,p.y-10,1,0.65,1])
	return out
func _draw():
	if t<0:return
	for b in tiles():
		var s=sizes[b[0]]
		var cols=int(art[b[0]].get_width()/s.x)
		var dst=s*Vector2(b[4],b[5])
		var src=Vector2(b[1]%cols,floori(float(b[1])/cols))*s
		if b[0]==2:
			var top=(get_global_transform_with_canvas().affine_inverse()*Vector2(0,44)).y
			var cut=maxf(0,top-b[3]+32)
			if cut>=64:continue
			src.y+=cut
			s.y-=cut
			dst.y-=cut
			b[3]+=cut/2
		draw_set_transform(Vector2(b[2],b[3]),b[7] if b.size()>7 else 0.0)
		draw_texture_rect_region(art[b[0]],Rect2(-dst/2,dst),Rect2(src,s),Color(1,1,1,b[6]))
