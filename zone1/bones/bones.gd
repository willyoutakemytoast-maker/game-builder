extends Node2D
signal hit(enemy:Node2D,damage:int,finisher:bool)
signal finished
@export var damage=10
var t=-1.0
var art=[]
var crew=[]
var sparks=[]
var host
const SIZES=[Vector2(224,80),Vector2(128,128),Vector2(128,128),Vector2(80,96),Vector2(48,48),Vector2(112,32),Vector2(128,48),Vector2(48,48),Vector2(64,128),Vector2(240,240)]
# Grave Call native FX (Kane): 6 grave 8x128x48, 7 hit impact 3x48x48, 8 dismissal wisps 6x64x128 (pivot 32,124), 9 spectral skull 4x3 of 240x240.
func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	for file in ["Circle","Bones-Jangles","Skeleton","GreenFire","Fire","Grave","GraveCall-Grave","GraveCall-Impact","GraveCall-Wisps","GraveCall-Skull"]:
		art.append(load(get_script().resource_path.get_base_dir().path_join(file+".png")))
func cast(center:Vector2)->bool:
	if t>=0:return false
	global_position=center
	t=0
	return true
func eligible(e):
	return is_instance_valid(e) and e is Node2D and not e.is_queued_for_deletion() and e.is_in_group("enemies") and not e.is_in_group("players") and e.is_visible_in_tree() and get_viewport_rect().has_point(e.get_global_transform_with_canvas().origin)
func cancel():
	if t<0:return
	t=-1
	crew.clear()
	sparks.clear()
	queue_redraw()
	finished.emit()
func raise_crew():
	var foes=get_tree().get_nodes_in_group("enemies").filter(eligible)
	foes.sort_custom(func(a,b):return a.global_position.x<b.global_position.x)
	var top:float=float(host.STREET_TOP_Y) if host!=null and "STREET_TOP_Y" in host else 373.0
	for i in 4:
		var e=null if foes.is_empty() else foes[i%foes.size()]
		var scale_factor=0.68 if i==0 or i==3 else 1.0
		var p=Vector2(340+265*int(i/2.0),400+100*(1-i%2))
		if e!=null:
			p=e.get_global_transform_with_canvas().origin
			p.x+=-196 if p.x>310 else 196
			p.y=clampf(p.y,top,518)
		var slot=int(i/maxi(1,foes.size()))
		if e!=null and slot>0:
			var anchor=e.get_global_transform_with_canvas().origin
			var side=1 if slot%2==1 else -1
			p.x=clampf(anchor.x+side*(146 if slot<2 else 86),44,916)
			p.y=clampf(anchor.y+[-0,24,-28,-32][slot],top-5,520)
		var home=get_global_transform_with_canvas().affine_inverse()*p
		crew.append({"target":e,"slot":slot,"home":home,"p":home,"size":scale_factor,"delay":1.12+0.14*i,"dir":1,"frame":0,"hits":0,"next":0.0,"last":-2.0})
func _process(dt):
	if t<0:return
	t+=dt
	if t>=1.1 and crew.is_empty():raise_crew()
	for m in crew:
		var age=t-m.delay
		if age<0.98:continue
		m.frame=1
		if age<1.16 or t>=5.72 or m.hits>=4 and t-m.last>0.17:continue
		if t-m.last<0.17:
			m.frame=5 if m.hits%2 else 7
			continue
		if not eligible(m.target):
			var foes=get_tree().get_nodes_in_group("enemies").filter(eligible)
			if foes.is_empty():continue
			foes.sort_custom(func(a,b):return m.p.distance_squared_to(to_local(a.global_position))<m.p.distance_squared_to(to_local(b.global_position)))
			m.target=foes[0]
		var goal=to_local(m.target.global_position)
		m.dir=1 if goal.x>=m.p.x else -1
		var stop=goal-Vector2(51*m.dir*m.size,-2 if m.slot<2 else 19)
		var speed=235 if m.size<1 else 205
		m.p=m.p.move_toward(stop,speed*dt)
		var top:float=float(host.STREET_TOP_Y) if host!=null and "STREET_TOP_Y" in host else 373.0
		var tr=get_global_transform_with_canvas()
		var screen:Vector2=tr*m.p
		var lane_y=clampf(screen.y,top,520)
		if lane_y!=screen.y:
			screen.y=lane_y
			m.p=Vector2(m.p.x,(tr.affine_inverse()*screen).y)
		if m.p.distance_to(stop)>3:
			m.frame=2+int(age*12)%2
			m.next=t+0.18
			continue
		if t>=m.next and m.hits<4:
			m.last=t
			m.next=t+0.57
			m.hits+=1
			sparks.append([t,goal-Vector2(9*m.dir,57*m.size)])
			hit.emit(m.target,damage,m.hits==4)
			if t<0:return
		if t-m.last<0.17:m.frame=5 if m.hits%2 else 7
		elif m.next-t<0.24:m.frame=4 if m.hits%2==0 else 6
	queue_redraw()
	if t>=6.85:cancel()
func tiles():
	var out=[]
	var f=0 if t<0.61 or t>5.9 else (1 if t<1.06 else (2 if t<2.47 or t>5.42 else 3))
	# Spectral skull behind everything in the kit, centre 175 above the circle.
	if t>=0.72 and t<2.60:
		var sf=clampi(int((t-0.72)*12),0,3) if t<1.05 else (4+int((t-1.05)*8)%4 if t<2.27 else clampi(8+int((t-2.27)*12),8,11))
		out.append([9,sf,0,-175,1,1,1,1])
	out.append([0,0,0,0,1,1,smoothstep(0,0.3,t)*(1-smoothstep(6.32,6.83,t)),1])
	out.append([1,f,[0,8,0,4][f],-61,1,1,smoothstep(0.23,0.6,t)*(1-smoothstep(6,6.58,t)),1])
	var order=crew.duplicate()
	order.sort_custom(func(a,b):return a.p.y<b.p.y)
	for m in order:
		var age=t-m.delay
		if age<=0:continue
		var k=m.size
		var reveal=smoothstep(0.22,0.93,age)*(1-smoothstep(5.87,6.46,t))
		var fire=smoothstep(0,0.25,age)*(1-smoothstep(0.86,1.32,age))+smoothstep(5.63,5.93,t)*(1-smoothstep(6.26,6.68,t))
		var p=m.home if t<5.6 else m.p
		var flame=int(age*14)%8
		# Grave opens, holds and closes as real frames at the skeleton's size (no more growing).
		var gf=-1
		if age<1.32:
			gf=int(age/0.06) if age<0.12 else (clampi(2+int((age-0.12)/0.044),2,4) if age<0.25 else (5 if age<0.86 else clampi(6+int((age-0.86)/0.23),6,7)))
		elif t>=5.63 and t<6.68:
			gf=clampi(int((t-5.63)/0.05),0,5) if t<5.93 else (5 if t<6.26 else clampi(6+int((t-6.26)/0.21),6,7))
		if gf>=0:out.append([6,gf,p.x,p.y,k,k,1,1])
		if fire>0:
			out.append([3,flame,p.x,p.y-34*k*fire,1.18*k,k*fire*0.8,fire,1])
		if reveal>0:
			out.append([2,m.frame if t<5.88 else 0,m.p.x,m.p.y+(64-125*reveal)*k,k*m.dir,k,1,reveal])
		if t>=5.87 and t<6.47:
			out.append([8,int((t-5.87)*10),m.p.x,m.p.y-60*k,k,k,1,1])   # wisps, pivot 32,124 on the feet
		if fire>0:out.append([3,(flame+3)%8,p.x,p.y-14*k*fire,k,k*fire*0.39,fire,1])
	for spark in sparks:
		var age=t-spark[0]
		if age<0.15:out.append([7,mini(2,int(age*20)),spark[1].x,spark[1].y,1,1,1,1])
	return out
func _draw():
	if t<0:return
	for b in tiles():
		var s=SIZES[b[0]]
		var cols=int(art[b[0]].get_width()/s.x)
		draw_set_transform(Vector2(b[2],b[3]).round(),0,Vector2(b[4],b[5]))
		var region=Vector2(s.x,s.y*b[7])
		draw_texture_rect_region(art[b[0]],Rect2(-s/2,region),Rect2(Vector2(b[1]%cols,floori(float(b[1])/cols))*s,region),Color(1,1,1,b[6]))
	draw_set_transform(Vector2.ZERO)
