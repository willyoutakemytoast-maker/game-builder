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
	clear_fx()
	if demo:cast(panda,to_global(Vector2(609,449)),demo_heal)
func demo_heal(_player):
	var missing=bar.max_value-bar.value
	if bar.value<=0:return 0.0
	bar.value=bar.max_value
	return missing
func clear_fx():
	for s in [actor,pool,hat,aura]:s.hide()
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
		blessed.emit(target,amount)
	if t>=5.65:cancel()
