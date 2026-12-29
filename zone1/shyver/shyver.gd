extends Node2D
signal recharge(player: Node2D, fraction: float)
signal finished
@export var demo=false
@export var head_offset=Vector2(6,-95)
var target:Node2D
var clock=-1.0
var origin:Vector2
var meter=0.18
var pool:Sprite2D
var actor:Sprite2D
var pool_front:Sprite2D
var hat:Sprite2D
var gel:Sprite2D
var panda:Sprite2D
var bar:ProgressBar
func sprite(file:String,cols:int,rows:int,offset_y:int):
	var s=Sprite2D.new()
	s.texture=load(get_script().resource_path.get_base_dir().path_join(file+".png"))
	s.hframes=cols
	s.vframes=rows
	s.offset.y=offset_y
	add_child(s)
	return s
func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	if demo:
		panda=sprite("PreviewPlayer",2,2,-50)
		panda.frame=3
		panda.position=Vector2(340,449)
		bar=ProgressBar.new()
		bar.position=Vector2(20,12)
		bar.size=Vector2(270,28)
		bar.value=18
		add_child(bar)
		recharge.connect(func(_p,a):meter=minf(1.0,meter+0.82*a);bar.value=meter*100)
	# Kane's water tube replaces the old Geyser: rear layer behind Shyver, front
	# layer after her (6 x 4 of 160x192, foot anchor 80,168), same 12 fps.
	pool=sprite("water_summon_back",6,4,-72)
	actor=sprite("Shyver-V3-Cast",3,2,-80)
	pool_front=sprite("water_summon_front",6,4,-72)
	gel=sprite("Jelly",6,4,-64)
	hat=sprite("Shyver-V3-Cast",3,2,-80)
	hat.frame=5
	clear_fx()
	if demo:cast(panda,to_global(Vector2(609,449)))
func clear_fx():
	for s in [actor,pool,pool_front,gel,hat]:s.hide()
	clock=-1.0
	target=null
func cast(player:Node2D,spawn_global:Vector2)->bool:
	if clock>=0 or not is_instance_valid(player):return false
	target=player
	clock=0.0
	origin=to_local(spawn_global)
	actor.position=origin
	pool.position=origin
	pool_front.position=origin
	actor.flip_h=target.global_position.x>spawn_global.x
	return true
func _process(delta):
	if clock<0:return
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		clear_fx()
		finished.emit()
		return
	var before=clock
	clock+=delta
	var t=clock
	var v=clampf((t-2.91)/1.04,0,1)
	var u=clampf((t-3.95)/2.0,0,1)
	var head=to_local(target.global_position)+head_offset
	pool.visible=t<2
	pool.frame=mini(23,int(t*12))
	pool_front.visible=pool.visible
	pool_front.frame=pool.frame
	actor.visible=t>0.45 and t<6.41
	actor.modulate.a=smoothstep(0.45,0.95,t)*(1.0-smoothstep(5.91,6.41,t))
	actor.frame=0 if t<1.53 else 1 if t<2.04 else 2 if t<2.91 else 3 if t<3.38 else 4
	hat.visible=t>=1.53 and t<5.95
	var grow=smoothstep(1.53,2.49,t)
	var lift=smoothstep(1.88,2.28,t)
	var toss=smoothstep(2.72,2.91,t)
	var hand=Vector2((1 if actor.flip_h else -1)*(19+16*lift+7*toss),-54-13*lift-19*toss)
	hat.scale=Vector2.ONE*maxf(0.001,0.66*grow+0.34*v)
	hat.position=(origin+hand).lerp(head,v)-Vector2(0,432*v*(1-v))
	queue_redraw()
	hat.modulate.a=1.0-smoothstep(0.75,1.0,u)
	gel.visible=t>=3.95 and t<5.95
	gel.position=head+Vector2(0,95)
	gel.frame=mini(23,int(24*u))
	var amount=u-clampf((before-3.95)/2.0,0,1)
	if amount>0:recharge.emit(target,amount)
	if t>=7.10:
		clear_fx()
		finished.emit()
		if demo:
			meter=0.18
			bar.value=18
			cast(panda,to_global(Vector2(609,449)))
func _draw():
	if clock<1.53 or clock>=2.91:return
	var b=smoothstep(1.53,2.49,clock)
	for i in 7:
		var a=i*TAU/7+clock*4
		var pt=hat.position+Vector2(cos(a)*(10+14*b),-5+sin(a)*(8+7*b))
		var r=1.5+sin(a*3)
		draw_line(pt-Vector2.RIGHT*r,pt+Vector2.RIGHT*r,Color.WHITE,1)
		draw_line(pt-Vector2.DOWN*r*1.5,pt+Vector2.DOWN*r*1.5,Color.LIGHT_CYAN,2)
