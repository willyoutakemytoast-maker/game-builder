extends RefCounted
signal frozen(target)
signal burn(target,damage:int)
signal released(target)
const CONTACT:=1.0
const HOLD:=2.0
const INTERVAL:=0.5
var charges:=3
var time:=-1.0
var ticks:=0
var targets:Array=[]
var locked:=false
func cast(living:Array)->bool:
	if time>=0 or charges<=0:return false   # an empty screen still casts
	targets=[]
	for e in living:
		if not targets.has(e): targets.append(e)
	time=0
	charges-=1
	ticks=0
	return true
func unlock():
	if locked:
		locked=false
		for e in targets:released.emit(e)
func cancel():
	unlock()
	time=-1
	targets.clear()
func advance(dt:float):
	if time<0:return
	var prev:=time
	time+=dt
	if prev<CONTACT and time>=CONTACT:
		locked=true
		for e in targets:frozen.emit(e)
	while ticks<4 and time>=CONTACT+ticks*INTERVAL:
		ticks+=1
		for e in targets:burn.emit(e,1)
	if time>=CONTACT+HOLD:unlock()
	if time>=3.52:cancel()
func pose()->int:
	if time<0.08 or time>3.43:return 0
	if time<0.24 or time>3.32:return 1
	if time<0.46 or time>3.18:return 2
	if time<0.67 or time>3.04:return 3
	if time<0.83 or time>2.88:return 4
	return 5
