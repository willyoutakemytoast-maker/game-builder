extends Node2D
signal hit(actor:Node2D, damage:int)
signal finished
@export var street=Rect2(30,370,900,148)
@export var radius=Vector2(86,35)
@export var throws=6
@export var friendly_damage=12
@export var enemy_damage=35
# Zone 1 integration: Ember and her trolley follow the street depth scale like every hero.
@export var figure_scale=1.0
var last_blast=Vector2.ZERO
var points=[]
var actors={}
var clock=-1.0
var rng=RandomNumberGenerator.new()
var sheet:Texture2D
var circle:Texture2D
var burst:Texture2D
var base=Vector2(115,403)
const FOX_BURST=preload("res://embershade/FoxBurst.png")   # 4x3 of 336x336, pivot 168,326 (grounded)
const EMBER_WAVE=preload("res://embershade/ember_wave.png") # 8 x 320x96, pivot 160,48
const TEA_STEAM=preload("res://embershade/tea_steam.png")   # 6 x 32x64, pivot 16,62
var reduced_flash=false
var wave_node:Node2D
var warn_node:Node2D
func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	var dir=get_script().resource_path.get_base_dir()
	sheet=load(dir.path_join("Ember-Cast.png"))
	circle=load(dir.path_join("Circle.png"))
	burst=load(dir.path_join("Burst.png"))
	rng.randomize()
	# Foxfire V3 floor layers (Kane): the ember wave on the floor (z -2) and the
	# warning ellipse just above it (z -1), both behind every actor.
	for z in [-2, -1]:
		var n := Node2D.new()
		n.z_as_relative = false
		n.z_index = z
		n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(n)
		n.draw.connect(_draw_wave if z == -2 else _draw_warnings.bind(n))
		if z == -2: wave_node = n
		else: warn_node = n
func cast(players:Array,enemies:Array)->bool:
	if clock>=0:return false
	points.clear()
	actors.clear()
	for e in enemies:actors[e]=enemy_damage
	for p in players:actors[p]=friendly_damage
	for i in throws:
		points.append(street.position+Vector2(rng.randf(),rng.randf())*street.size)
	clock=0.0
	queue_redraw()
	_redraw_layers()
	return true
func detonate(point):
	last_blast=point
	for a in actors.keys():
		if is_instance_valid(a) and a is Node2D and a.is_inside_tree() and not a.is_queued_for_deletion() and a.is_visible_in_tree():
			var pos=to_local(a.global_position)
			if street.has_point(pos) and ((pos-point)/radius).length_squared()<=1.0:
				hit.emit(a,actors[a])
func _process(dt):
	if clock<0:return
	var prev=clock
	clock+=dt
	for i in points.size():
		var boom=2.6+0.68*i
		if prev<boom and clock>=boom:detonate(points[i])
	queue_redraw()
	_redraw_layers()
	if clock>=3.2+0.68*throws:
		clock=-1.0
		actors.clear()
		finished.emit()
func stamp(n:int,p:Vector2,alpha:float=1.0):
	draw_set_transform(p,0,Vector2(figure_scale,figure_scale))
	draw_texture_rect_region(sheet,Rect2(-Vector2(96,176),Vector2(192,192)),Rect2(Vector2(n%3,floori(n/3.0))*192,Vector2(192,192)),Color(1,1,1,alpha))
	draw_set_transform(Vector2.ZERO)
func cancel():
	if clock<0:return
	clock=-1.0
	points.clear()
	actors.clear()
	queue_redraw()
	_redraw_layers()
	finished.emit()
func _draw():
	var t=clock
	if t<0:return
	var opacity=clampf(minf((t-0.3)*3,(3.0+throws*0.68-t)*2),0,1)
	draw_set_transform(base,0,Vector2(figure_scale,figure_scale))
	draw_texture(circle,Vector2(-79,-40),Color(1,1,1,clampf(minf(t*5,(1.65-t)*2),0,1)))
	draw_set_transform(Vector2.ZERO)
	var phase=fposmod(t-0.9,0.68)
	var pose=0
	if t>=0.9 and t<0.9+throws*0.68:pose=1 if phase<0.21 else 2 if phase<0.45 else 3
	stamp(pose,base,opacity)
	stamp(4,base+Vector2(68,5),opacity)
	var steam_a=opacity*smoothstep(0.48,1.13,t)
	if steam_a>0.01:
		var spout=base+Vector2(68,5)+Vector2(12,-67)*figure_scale
		draw_set_transform(spout,0,Vector2(figure_scale,figure_scale))
		draw_texture_rect_region(TEA_STEAM,Rect2(-Vector2(16,62),Vector2(32,64)),Rect2((int(t*8)%6)*32,0,32,64),Color(1,1,1,steam_a))
		draw_set_transform(Vector2.ZERO)
	for i in points.size():
		var p:Vector2=points[i]
		var age=t-1.35-0.68*i
		if age<0 or age>=1.85:continue
		if age<1.25:
			var u=minf(1,age/0.82)
			# Release point follows her hand at her lane scale (was unscaled: the bomb left a gap in the near/far lanes).
			stamp(5,(base+Vector2(52,-102)*figure_scale).lerp(p-Vector2(0,9),u)-Vector2(0,600*u*(1-u)))
		else:
			# Fox burst, 1:1 at its on-screen size (no more 1.74x scaling), grounded on the impact.
			var j=clampi(int((age-1.25)*20),0,11)
			if reduced_flash and (j==3 or j==4):j=2
			draw_texture_rect_region(FOX_BURST,Rect2(p.round()-Vector2(168,326),Vector2(336,336)),Rect2(Vector2(j%4,floori(j/4.0))*336,Vector2(336,336)))

func _redraw_layers():
	if is_instance_valid(wave_node):wave_node.queue_redraw()
	if is_instance_valid(warn_node):warn_node.queue_redraw()
func _draw_warnings(canvas:CanvasItem):
	var t=clock
	if t<0:return
	for i in points.size():
		var p:Vector2=points[i]
		var age=t-1.35-0.68*i
		if age<0 or age>=1.25:continue
		canvas.draw_set_transform(p,0,radius)
		canvas.draw_circle(Vector2.ZERO,1,Color(1,0.06,0,0.23))
		canvas.draw_arc(Vector2.ZERO,1,0,TAU,64,Color.ORANGE_RED,0.055)
		canvas.draw_arc(Vector2.ZERO,1-age/1.25,0,TAU,64,Color.YELLOW,0.035)
		canvas.draw_set_transform(Vector2.ZERO)
func _draw_wave():
	var t=clock
	if t<0:return
	for i in points.size():
		var p:Vector2=points[i]
		var a=t-2.6-0.68*i
		if a<0 or a>=0.5:continue
		wave_node.draw_texture_rect_region(EMBER_WAVE,Rect2(p.round()-Vector2(160,48),Vector2(320,96)),Rect2(mini(7,int(a*16))*320,0,320,96))
