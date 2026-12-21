extends Node2D
signal hit(enemy:Node2D,damage:int,finisher:bool)
signal finished
@export var damage=20
var t=-1.0
var bag=[]
var queue=[]
var target
var aim=Vector2.ZERO
var art=[]
var strikes=0
var landed=false
func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	for file in ["Circle","Portal","Saber","Items","Impact"]:
		art.append(load(get_script().resource_path.get_base_dir().path_join(file+".png")))
func cast(center:Vector2)->bool:
	if t>=0:return false
	global_position=center
	t=0.0
	bag=range(18)
	bag.shuffle()
	bag.resize(6)
	queue.clear()
	strikes=0
	target=null
	return true
func eligible(e):
	return is_instance_valid(e) and e is Node2D and not e.is_queued_for_deletion() and e.is_visible_in_tree() and e.is_in_group("enemies") and not e.is_in_group("players") and get_viewport_rect().has_point(e.get_global_transform_with_canvas().origin)
func aim_at_enemy():
	var point=target.get_node_or_null("ImpactPoint")
	aim=to_local(point.global_position if point is Node2D else target.global_position+Vector2(0,-60))
func cancel():
	if t<0:return
	t=-1.0
	queue.clear()
	target=null
	queue_redraw()
	finished.emit()
func _process(dt):
	if t<0:return
	var prev=t
	t+=dt
	for i in 6:
		var start=0.8+i*0.94
		if prev<start and t>=start:
			landed=false
			queue=queue.filter(eligible)
			if queue.is_empty():
				queue=get_tree().get_nodes_in_group("enemies").filter(eligible)
				queue.shuffle()
			target=null if queue.is_empty() else queue.pop_back()
			aim=Vector2(500,-55)
		if t>=start and prev<start+0.79 and eligible(target):
			aim_at_enemy()
			if t>=start+0.79:
				strikes+=1
				landed=true
				hit.emit(target,damage,i==5)
				if t<0:return
	queue_redraw()
	if t>=7.1:cancel()
func tiles():
	var out=[]
	var fade=smoothstep(0.0,0.38,t)*(1-smoothstep(6.55,7.08,t))
	var open=smoothstep(0.32,0.8,t)*(1-smoothstep(6.05,6.55,t))
	out.append([0,0,0,0,1,0,fade])
	if open>0:out.append([1,int(t*16)%8,-46,-79,open,0,1])
	var i=floori((t-0.8)/0.94)
	var a=t-0.8-i*0.94
	var pose=0
	if i>=0 and i<6:
		pose=1 if a<0.2 else 2 if a<0.32 else 3 if a<0.44 else 4 if a<0.55 else 5 if a<0.72 else 0
	out.append([2,pose,0,-61,1,0,fade])
	if i>=0 and i<6:
		if a>=0.08 and a<0.79:
			var pos=Vector2(-42,-82)
			var angle=0.0
			if pose==2:pos=Vector2(-26,-120)
			if pose==3:pos=Vector2(-32,-126)
			if a>=0.44:
				var u=(a-0.44)/0.35
				pos=Vector2(53,-86).lerp(aim,u)-Vector2(0,380*u*(1-u))
				angle=u*TAU
			out.append([3,bag[i],pos.x,pos.y,smoothstep(0.08,0.2,a),angle,1])
		elif a>=0.79 and landed:
			out.append([4,3+mini(2,int((a-0.79)*20)),aim.x,aim.y,1.4,0,1])
	return out
func _draw():
	if t<0:return
	for b in tiles():
		var size=[Vector2(224,80),Vector2(80,128),Vector2(128,128),Vector2(40,40),Vector2(48,48)][b[0]]
		var cols=[1,8,3,3,3][b[0]]
		draw_set_transform(Vector2(b[2],b[3]).round(),b[5],Vector2.ONE*b[4])
		draw_texture_rect_region(art[b[0]],Rect2(-size/2,size),Rect2(Vector2(b[1]%cols,floori(float(b[1])/cols))*size,size),Color(1,1,1,b[6]))
	draw_set_transform(Vector2.ZERO)
