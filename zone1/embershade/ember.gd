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
func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	var dir=get_script().resource_path.get_base_dir()
	sheet=load(dir.path_join("Ember-Cast.png"))
	circle=load(dir.path_join("Circle.png"))
	burst=load(dir.path_join("Burst.png"))
	rng.randomize()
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
	for i in points.size():
		var p:Vector2=points[i]
		var age=t-1.35-0.68*i
		if age<0 or age>=1.85:continue
		if age<1.25:
			draw_set_transform(p,0,radius)
			draw_circle(Vector2.ZERO,1,Color(1,0.06,0,0.23))
			draw_arc(Vector2.ZERO,1,0,TAU,64,Color.ORANGE_RED,0.055)
			draw_arc(Vector2.ZERO,1-age/1.25,0,TAU,64,Color.YELLOW,0.035)
			draw_set_transform(Vector2.ZERO)
			var u=minf(1,age/0.82)
			stamp(5,(base+Vector2(52,-102)).lerp(p-Vector2(0,9),u)-Vector2(0,600*u*(1-u)))
		else:
			var j=clampi(int((age-1.25)*20),0,11)
			var bs=radius.x/86.0  # explosion grows with the blast radius (1.0 at the kit default)
			draw_set_transform(p,0,Vector2(bs,bs))
			draw_texture_rect_region(burst,Rect2(-Vector2(96,142),Vector2(192,192)),Rect2(Vector2(j%4,floori(j/4.0))*192,Vector2(192,192)))
			draw_set_transform(Vector2.ZERO)
