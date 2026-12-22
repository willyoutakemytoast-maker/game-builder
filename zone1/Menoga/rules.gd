extends RefCounted
# World coordinates at feet. One instance per boss.
var chain := 0
var combo_left := 0.0
var immunity := 0.0
var rear_time := 0.0
var support_spent := {}
const RING_SPEED := 240.0
const RING_DELAY := 0.6
const HALF_BAND := 12.0
const MAX_RADIUS := 480.0
const LAUNCHABLE := false

func tick(dt:float, behind:bool) -> void:
	immunity=maxf(0,immunity-dt)
	combo_left=maxf(0,combo_left-dt)
	if combo_left<=0:chain=0
	rear_time=rear_time+dt if behind else 0.0

func consume_backhand() -> bool:
	if rear_time<0.99999:return false
	rear_time=0
	return true

func light_hit() -> String:
	if immunity>0:return "lean"
	chain+=1
	combo_left=0.8
	if chain<8:return "lean"
	chain=0
	immunity=3.0
	return "stagger"

func support_damage(cast_id, raw:float, max_hp:float) -> float:
	var spent:float=support_spent.get(cast_id,0.0)
	var actual=clampf(raw,0.0,maxf(0,max_hp*0.05-spent))
	support_spent[cast_id]=spent+actual
	return actual

func crash_seconds(phase:int, leg:int) -> float:
	if phase==3:return 1.8 if leg==2 else 0.0
	return 2.5

func spawn_count(speed_alive_or_pending:int) -> int:
	return clampi(2-speed_alive_or_pending,0,2)

func toss_sweeps(previous:Vector2, current:Vector2, thug:Vector2) -> bool:
	var scale=Vector2(1,3)
	var p=Geometry2D.get_closest_point_to_segment(thug*scale, previous*scale,current*scale)
	return p.distance_to(thug*scale)<=54

func radii(age:float, phase:int) -> Dictionary:
	var result={}
	for i in (3 if phase==3 else 1):
		var r=24.0+(age-i*RING_DELAY)*RING_SPEED
		if r>=24.0 and r<=MAX_RADIUS:result[i]=r
	return result

func ring_hit(offset:Vector2,radius:float) -> bool:
	return absf((offset*Vector2(1,3)).length()-radius)<=HALF_BAND
