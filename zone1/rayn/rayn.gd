extends Node
signal pose(frame:int)
signal clouds
signal summon_dagger(enemy:Node2D)
signal drop_dagger(enemy:Node2D, duration:float)
signal stun(enemy:Node2D, duration:float)
signal strike(enemy:Node2D)
signal finished
var elapsed=-1.0
var targets=[]
var marked={}
func cast(enemies:Array)->bool:
	if elapsed>=0:return false
	targets.clear()
	for e in enemies:
		if is_instance_valid(e) and e is Node2D and not targets.has(e):targets.append(e)
	# An empty screen still casts: the storm plays with no one to strike.
	elapsed=0.0
	pose.emit(0)
	return true
func valid(e):
	return is_instance_valid(e) and e.is_inside_tree() and not e.is_queued_for_deletion()
func _physics_process(delta):
	if elapsed<0:return
	var prev=elapsed
	elapsed+=delta
	for cue in [[0.42,1],[0.74,2],[1.84,3],[2.29,4],[3.03,5],[5.02,0]]:
		if prev<cue[0] and elapsed>=cue[0]:
			pose.emit(cue[1])
			if cue[1]==2:clouds.emit()
	for i in targets.size():
		var e=targets[i]
		if not valid(e):continue
		var u=float(i)/maxi(1,targets.size()-1)
		var flight=0.55
		var release=2.29+0.36*u
		var hit=release+flight
		var zap=3.73+0.21*u
		if prev<1.77 and elapsed>=1.77:summon_dagger.emit(e)
		if prev<release and elapsed>=release:drop_dagger.emit(e,flight)
		if prev<hit and elapsed>=hit and e.is_visible_in_tree():
			marked[e]=true
			stun.emit(e,zap-hit+0.55)
		if prev<zap and elapsed>=zap and marked.has(e) and valid(e):
			marked.erase(e)
			strike.emit(e)
	if elapsed>=5.7:cancel()
func cancel():
	if elapsed<0:return
	elapsed=-1.0
	marked.clear()
	targets.clear()
	finished.emit()
