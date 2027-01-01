extends Node2D
signal hit(enemy:Node2D,damage:int,finisher:bool)
signal finished
@export var damage=40
@export var hud_height=44
var t=-1.0
var locks=[]
var art=[]
var sizes=[Vector2(224,80),Vector2(128,128),Vector2(128,64),Vector2(128,512),Vector2(192,192),Vector2(272,136),Vector2(160,56),Vector2(192,160)]
var facing=1            # support.gd sets the caster facing
var reduced_flash=false # host Reduced Flash setting
func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	# Orbital Judgment V4 (Kane, Mark Jan 1): neon green circle, same geometry as Circle.png.
	for name_ in ["circle_neon_green","JC","Lock","Beam","Blast","coding_panels","aperture","impact"]:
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
	if prev<1.9 and t>=1.9:
		var foes=get_tree().get_nodes_in_group("enemies").filter(eligible)
		foes.sort_custom(func(a,b):return a.global_position.x<b.global_position.x)
		for i in foes.size():
			locks.append({"unit":foes[i],"point":foes[i].global_position,"time":3.1+0.84*i/maxi(1,foes.size()-1),"active":true})
	for mark in locks:
		if not mark.active or prev>=mark.time:continue
		if not eligible(mark.unit):
			mark.active=false
			continue
		mark.point=mark.unit.global_position
		if t>=mark.time:
			hit.emit(mark.unit,damage,true)
			if t<0:return
	queue_redraw()
	if t>=6:cancel()
func pose():
	if t<0.78 or t>=5.18:return 0
	if t<1.04 or t>=5.02:return 1
	if t<1.26 or t>=4.82:return 2
	if t<1.48 or t>=4.6:return 3
	if t>=2.52 and t<2.94:return 5
	return 4
func tiles():
	var f=pose()
	var out=[[0,0,0,0,1,1,smoothstep(0,0.3,t)*(1-smoothstep(5.55,6,t))]]
	# Orbital Judgment V4 coding hologram (Kane): 4x3 of 272x136 behind JC.
	if t>=0.84 and t<5.28:
		var hf=clampi(int((t-0.84)/0.64*6),0,5) if t<1.48 else 6+int((t-1.48)*8)%6
		out.append([5,hf,-5*facing,-173,1,1,1-smoothstep(4.8,5.28,t)])
	out.append_array([
	[1,f,[-17,-12,-10,-15,-11,-9][f],-59,1,1,smoothstep(0.22,0.58,t)*(1-smoothstep(5.32,5.78,t))]])
	var top=(get_global_transform_with_canvas().affine_inverse()*Vector2(0,hud_height)).y
	for m in locks:
		if not m.active:continue
		var p=to_local(m.point)
		var a=t-m.time
		if a<0:
			var scale_=1+0.45*(1-smoothstep(1.9,2.5,t))
			out.append([2,int(t*16)%12,p.x,p.y,scale_,scale_,1])
		if a>=-0.14 and a<0.55:
			var w=0.045 if a<0 else ((0.75 if reduced_flash else 0.75+0.25*sin(a*26))*(1-smoothstep(0.29,0.55,a)))
			out.append([3,int(t*24)%8,p.x,(p.y+top)/2,w,(p.y-top)/512,0.6 if reduced_flash else 1.0])
			# Aperture (Kane): 6 x 160x56, top centre (80,8) on the beam top under the HUD.
			var af=clampi(int((a+0.14)/0.14*2),0,1) if a<0 else 2+int(a*20)%4
			out.append([6,af,p.x,top+20,1,1,1-smoothstep(0.29,0.55,a)])
		if a>=0 and a<0.75:
			out.append([4,int(a*16),p.x,p.y-43,1,1,1])
		if a>=0 and a<0.5:
			out.append([7,int(a*16),p.x,p.y-43,1,1,1])   # Kane's blue/gold impact over Blast
	return out
func _draw():
	if t<0:return
	for b in tiles():
		var s=sizes[b[0]]
		var cols=int(art[b[0]].get_width()/s.x)
		var dst=s*Vector2(b[4],b[5])
		draw_texture_rect_region(art[b[0]],Rect2(Vector2(b[2],b[3])-dst/2,dst),Rect2(Vector2(b[1]%cols,floori(float(b[1])/cols))*s,s),Color(1,1,1,b[6]))
