extends Node
signal impact(target:Node2D, damage:int)
signal warning(center:Vector2, radii:Vector2)
signal finished
@export var radii=Vector2(325,84)
@export var player_damage=25
@export var enemy_damage=80
var center:Vector2
var elapsed=-1.0
# Call at coin apex. Actor roots are feet in world coordinates.
func cast(point:Vector2)->bool:
	if elapsed>=0:return false
	center=point
	elapsed=0.0
	return true
func inside(feet:Vector2)->bool:
	return ((feet-center)/radii).length_squared()<=1.0
func _physics_process(dt):
	if elapsed<0:return
	var old=elapsed
	elapsed+=dt
	if old<0.73 and elapsed>=0.73:warning.emit(center,radii)
	if old<3.1 and elapsed>=3.1:
		var victims={}
		for group in [&"enemies",&"players"]:
			for actor in get_tree().get_nodes_in_group(group):
				if actor is Node2D and actor.is_visible_in_tree() and inside(actor.global_position):
					victims[actor]=player_damage if group==&"players" else enemy_damage
		for actor in victims:
			if is_instance_valid(actor):impact.emit(actor,victims[actor])
	if elapsed>=5.0:cancel()
func cancel():
	if elapsed>=0:
		elapsed=-1.0
		finished.emit()
