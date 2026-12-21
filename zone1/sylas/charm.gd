extends RefCounted
# Pass living visible enemies only. Return null while alone.
var marked=[]
var remaining=0.0
func cast(foes:Array,seconds:float=4.0)->bool:
	if remaining>0:return false
	marked=foes.filter(eligible)
	if marked.size()<2:
		clear()
		return false
	remaining=seconds
	return true
func eligible(unit):
	return is_instance_valid(unit) and not unit.is_queued_for_deletion() and not unit.is_in_group("players") and unit.is_in_group("enemies")
func active(unit):
	return remaining>0 and unit in marked and eligible(unit)
func target(unit):
	if not active(unit):return null
	var best=null
	var score=INF
	for other in marked:
		if other==unit or not eligible(other):continue
		var delta=other.global_position-unit.global_position
		var distance=absf(delta.x)+3*absf(delta.y)
		if distance<score:
			score=distance
			best=other
	return best
func advance(dt):
	remaining-=dt
	if remaining<=0:clear()
func clear():
	marked.clear()
	remaining=0.0
