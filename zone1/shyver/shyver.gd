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
	pool=sprite("Geyser",6,4,-96)
	actor=sprite("Shyver-V3-Cast",3,2,-80)
	gel=sprite("Jelly",6,4,-64)
	hat=sprite("Shyver-V3-Cast",3,2,-80)
	hat.frame=5
	# Jellyfish Blessing V2 native FX (Kane, test only), 1:1.
	rune=sprite("jb_water_rune",8,1,0)
	spiral=sprite("jb_water_spiral",8,1,0)
	spiral.centered=false
	spiral.offset=-Vector2(48,156)
	spirit=sprite("jb_jelly_spirit_descent",4,4,0)
	spirit.centered=false
	spirit.offset=-Vector2(95,28)          # the bell point
	bloom=sprite("jb_recharge_bloom",8,1,0)
	bloom.centered=false
	bloom.offset=-Vector2(80,188)
	var add=CanvasItemMaterial.new()
	add.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	glints=sprite("jb_charge_glints_light",6,1,0)
	glints.material=add
	rune.z_as_relative=false
	rune.z_index=-2                        # floor, under every fighter
	for bk in [spiral,bloom,gel]:
		bk.z_as_relative=false
		bk.z_index=-1                      # behind Shyver / the recipient
	clear_fx()
	if demo:cast(panda,to_global(Vector2(609,449)))
var rune:Sprite2D
var spiral:Sprite2D
var spirit:Sprite2D
var bloom:Sprite2D
var glints:Sprite2D
var glint_at=-1.0
func _step_jelly_fx(before:float,t:float,u:float,head:Vector2):
	var face=1.0 if actor.flip_h else -1.0
	var feet=to_local(target.global_position)+Vector2(head_offset.x,0)
	# Water rune under Shyver, then under the recipient after the landing.
	var rf=-1
	if t>=0.32 and t<2.91:rf=clampi(int((t-0.32)*6.5),0,3) if t<0.93 else 4+int((t-0.93)*8)%4
	elif t>=3.95 and t<6.24:rf=4+int((t-3.95)*8)%4
	rune.visible=rf>=0
	rune.frame=maxi(rf,0)
	rune.position=origin if t<2.91 else feet
	rune.modulate.a=1.0-smoothstep(5.95,6.24,t)
	# Water spiral behind her while the tube plays.
	spiral.visible=t>=0.32 and t<2.0
	spiral.frame=int(t*12)%8
	spiral.position=origin
	# Jelly spirit: reveal, hover, then glide and shrink (in the frames) onto the gift.
	var sf=-1
	if t>=0.32 and t<2.49:sf=clampi(int((t-0.32)*10),0,5) if t<0.93 else (6+int((t-0.93)*8)%2 if t<1.18 else clampi(8+int((t-1.18)/1.31*8),8,15))
	spirit.visible=sf>=0
	spirit.frame=maxi(sf,0)
	var start=origin+Vector2(-30*face,-150)
	var g=smoothstep(1.18,2.49,t)
	spirit.position=start.lerp(hat.position,g)
	spirit.modulate.a=1.0-smoothstep(2.29,2.49,t)
	# Recharge bloom behind the recipient.
	var bf=-1
	if t>=3.95 and t<6.24:bf=clampi(int((t-3.95)*12),0,3) if t<4.28 else 4+int((t-4.28)*8)%4
	bloom.visible=bf>=0
	bloom.frame=maxi(bf,0)
	bloom.position=feet
	bloom.modulate.a=1.0-smoothstep(5.95,6.24,t)
	# Two charge glints at 1/3 and 2/3 of the real recharge.
	var ub=clampf((before-3.95)/2.0,0,1)
	if (ub<1.0/3.0 and u>=1.0/3.0) or (ub<2.0/3.0 and u>=2.0/3.0):glint_at=t
	var ga=t-glint_at
	glints.visible=glint_at>=0 and ga<0.3
	glints.frame=clampi(int(ga*20),0,5)
	glints.position=head
func clear_fx():
	for s in [actor,pool,gel,hat]:s.hide()
	for s in [rune,spiral,spirit,bloom,glints]:
		if s!=null:s.hide()
	glint_at=-1.0
	clock=-1.0
	target=null
func cast(player:Node2D,spawn_global:Vector2)->bool:
	if clock>=0 or not is_instance_valid(player):return false
	target=player
	clock=0.0
	origin=to_local(spawn_global)
	actor.position=origin
	pool.position=origin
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
	hat.modulate.a=(1.0-smoothstep(0.75,1.0,u))*smoothstep(2.29,2.49,t)   # spirit hands over to one cap
	_step_jelly_fx(before,t,u,head)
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
