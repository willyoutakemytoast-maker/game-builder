extends Node2D
@export var hat_offset=Vector2(-1,-107)
@export var worn_width=36.0
@export var tilt=-0.12
var socket:Node2D
signal blessed(player:Node2D,restored:float)
signal finished
@export var demo=false
var target:Node2D
var clock=-1.0
var heal:Callable
var pool:Sprite2D
var actor:Sprite2D
var hat:Sprite2D
var aura:Sprite2D
var panda:Sprite2D
var bar:ProgressBar
var right=false
var helm:Sprite2D
var compass:Sprite2D
var compass_r:Sprite2D
var crest:Sprite2D
var glint:Sprite2D
var motes_node:Node2D
var motes=[]
var mote_acc=0.0
var glint_at=-1.0
const MOTES=preload("res://jes/cb_hat_motes.png")   # 6 x 16x16, centre, pure light
func _step_blessing_fx(t:float,dt:float,dest:Vector2,anchor:Vector2):
	var feet=actor.position
	# Caster compass: open 0.14-0.50, turn loop, close 4.78-5.61.
	var cf=-1
	if t>=0.14 and t<5.61:cf=clampi(int((t-0.14)*8),0,2) if t<0.5 else (3+int((t-0.5)*6)%3 if t<4.78 else clampi(6+int((t-4.78)*2.4),6,7))
	compass.visible=cf>=0
	compass.frame=maxi(cf,0)
	compass.position=feet
	# Helm behind her: appear 0.14-0.50, turn, fade 2.10-2.45.
	var hf=-1
	if t>=0.14 and t<2.45:hf=clampi(int((t-0.14)*11),0,3) if t<0.5 else (4+int((t-0.5)*8)%4 if t<2.1 else clampi(8+int((t-2.1)*11),8,11))
	helm.visible=hf>=0
	helm.frame=maxi(hf,0)
	helm.position=feet+Vector2(0,-58)*actor.scale.y
	helm.scale=actor.scale
	# Crest and recipient compass at the real heal, 3.18-5.18.
	var rf=-1
	if t>=3.18 and t<5.18:rf=clampi(int((t-3.18)*16),0,5) if t<3.56 else (6+int((t-3.56)*8)%4 if t<4.98 else clampi(10+int((t-4.98)*10),10,11))
	crest.visible=rf>=0
	crest.frame=maxi(rf,0)
	crest.position=dest
	var pf=-1
	if t>=3.18 and t<5.18:pf=clampi(int((t-3.18)*8),0,2) if t<3.56 else (3+int((t-3.56)*6)%3 if t<4.98 else clampi(6+int((t-4.98)*10),6,7))
	compass_r.visible=pf>=0
	compass_r.frame=maxi(pf,0)
	compass_r.position=dest
	var ga=t-glint_at
	glint.visible=glint_at>=0 and ga>=0 and ga<0.3
	glint.frame=clampi(int(ga*20),0,5)
	glint.position=anchor
	# Motes dropped along the hat's real path 1.46-3.18, each plays once where it fell.
	if t>1.46 and t<3.18:
		mote_acc+=dt
		while mote_acc>=0.04:
			mote_acc-=0.04
			motes.append([hat.position,0.0])
	for m in motes:m[1]+=dt
	motes=motes.filter(func(m):return m[1]<0.3)
	motes_node.queue_redraw()
func _draw_motes():
	for m in motes:
		motes_node.draw_texture_rect_region(MOTES,Rect2(Vector2(m[0]).round()-Vector2(8,8),Vector2(16,16)),Rect2(mini(5,int(m[1]*20))*16,0,16,16))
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
		var street=sprite("Street",1,1,0)
		street.centered=false
		street.modulate=Color(0.68,0.69,0.8)
		panda=sprite("PreviewPlayer",2,2,-50)
		panda.frame=3
		panda.position=Vector2(340,449)
		bar=ProgressBar.new()
		bar.position=Vector2(20,10)
		bar.size=Vector2(270,26)
		bar.value=24
		add_child(bar)
		var label=Label.new()
		label.position=Vector2(320,10)
		label.text="JES MAID     /     Arrows to move    •    Enter to restart after blessing"
		add_child(label)
	pool=sprite("Sanctuary",6,4,-96)
	actor=sprite("Jes-Maid-Cast",3,2,-80)
	hat=sprite("Pirate-Hat",1,1,0)
	aura=sprite("Blessing",6,4,-96)
	# Captain's Blessing native FX (Kane, test only), 1:1.
	helm=sprite("cb_helm",4,3,0)
	move_child(helm,0)                       # behind the sanctuary and Jes
	compass=sprite("cb_compass",8,1,0)
	compass_r=sprite("cb_compass",8,1,0)
	crest=sprite("cb_crest",4,3,0)
	crest.centered=false
	crest.offset=-Vector2(96,156)
	for fl in [compass,compass_r]:
		fl.z_as_relative=false
		fl.z_index=-2                        # floor, under every fighter
	for bk in [crest,aura]:
		bk.z_as_relative=false
		bk.z_index=-1                        # behind the recipient
	var add=CanvasItemMaterial.new()
	add.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	glint=sprite("cb_healing_glint",6,1,0)
	glint.material=add
	motes_node=Node2D.new()
	motes_node.material=add
	motes_node.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	motes_node.draw.connect(_draw_motes)
	add_child(motes_node)
	clear_fx()
	if demo:cast(panda,to_global(Vector2(609,449)),demo_heal)
func demo_heal(_player):
	var missing=bar.max_value-bar.value
	if bar.value<=0:return 0.0
	bar.value=bar.max_value
	return missing
func clear_fx():
	for s in [actor,pool,hat,aura]:s.hide()
	for s in [helm,compass,compass_r,crest,glint]:
		if s!=null:s.hide()
	motes.clear()
	glint_at=-1.0
	if motes_node!=null:motes_node.queue_redraw()
	clock=-1.0
	target=null
	socket=null
	heal=Callable()
func cast(player:Node2D,spawn_global:Vector2,restore_full:Callable)->bool:
	if clock>=0 or not is_instance_valid(player) or not restore_full.is_valid():return false
	target=player
	socket=player.get_node_or_null("HatSocket")
	heal=restore_full
	clock=0.0
	actor.global_position=spawn_global
	pool.position=actor.position
	right=player.global_position.x>spawn_global.x
	actor.flip_h=right
	return true
func cancel():
	if clock<0:return
	clear_fx()
	finished.emit()
func _process(dt):
	if demo:
		panda.position=(panda.position+Input.get_vector("ui_left","ui_right","ui_up","ui_down")*dt*200).clamp(Vector2(80,370),Vector2(880,510))
		if clock<0 and Input.is_action_just_pressed("ui_accept"):
			bar.value=24
			cast(panda,to_global(Vector2(609,449)),demo_heal)
	if clock<0:return
	if not is_instance_valid(target) or target.is_queued_for_deletion() or not target.is_inside_tree() or not heal.is_valid():
		cancel()
		return
	var prev=clock
	clock+=dt
	var t=clock
	var dest=to_local(target.global_position)
	pool.visible=t<2
	pool.frame=mini(23,int(t*12))
	actor.visible=t>=0.35 and t<5.28
	actor.modulate.a=smoothstep(0.35,0.85,t)*(1-smoothstep(4.78,5.28,t))
	actor.frame=0 if t<1.12 else 1 if t<1.45 else 2 if t<2.08 else 3 if t<2.38 else 4 if t<3.58 else 5
	var v=clampf((t-2.38)/0.8,0,1)
	var reach=smoothstep(2.04,2.38,t)
	var hand=actor.position+Vector2((1 if right else -1)*(27+25*reach),-72-25*reach)
	var anchor=to_local(socket.global_position) if is_instance_valid(socket) else dest+hat_offset
	var facing_left=target is Sprite2D and target.flip_h
	if facing_left and not is_instance_valid(socket):anchor.x=dest.x-hat_offset.x
	hat.flip_h=facing_left
	hat.rotation=tilt*(-1 if facing_left else 1)
	hat.position=hand.lerp(anchor,v)-Vector2(0,295*v*(1-v))
	hat.scale=Vector2.ONE*maxf(0.001,smoothstep(1.46,2.20,t)*lerpf(0.64,worn_width/hat.texture.get_width(),v))
	hat.visible=t>1.46 and t<5.18
	hat.modulate.a=smoothstep(0.0,0.333,5.18-t)
	hat.z_index=1
	aura.visible=t>=3.18 and t<5.18
	aura.position=dest
	aura.frame=clampi(int((t-3.18)*12),0,23)
	if prev<3.18 and t>=3.18:
		var amount=heal.call(target)
		if float(amount)>0.0:glint_at=t   # glint only when health really came back
		blessed.emit(target,amount)
	_step_blessing_fx(t,dt,dest,anchor)
	if t>=5.65:cancel()
