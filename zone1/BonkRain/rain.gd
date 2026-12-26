extends RefCounted
# BONK Rain timing. One asteroid per mark: the game passes 8 marks a cast, half
# homing on enemies and half on random spots (bonk_rain_plan in demo.gd).
signal impact(point:Vector2, radius:float)
const FALL:=0.66
const GAP:=0.37
const MIN_GAP:=0.08
const FIRST:=0.65
const LAST_IMPACT:=2.23 # last rock lands before Mags starts her slow descent
const END:=2.85
const RADIUS:=64.0
var t:=-1.0
var marks:Array[Vector2]=[]
var fired:=0
var charges:=3
var side:=1
var gap:=GAP
func rock_count()->int:
	return marks.size()
func impact_time(i:int)->float:
	return FIRST+gap*i+FALL
func cast(targets:Array[Vector2],direction:int)->bool:
	if t>=0 or charges<=0 or targets.is_empty(): return false
	marks.clear()
	for p in targets: marks.append(p)
	var n:=marks.size()
	gap=GAP if n<=1 else minf(GAP,(LAST_IMPACT-(FIRST+FALL))/float(n-1))
	gap=maxf(gap,MIN_GAP)
	side=direction
	fired=0
	charges-=1
	t=0
	return true
func step(dt:float):
	if t<0:return
	t+=dt
	while fired<marks.size() and t>=impact_time(fired):
		var p:=marks[fired]
		fired+=1
		impact.emit(p,RADIUS)
	if t>=END:t=-1
func pose()->int:
	if t<0.04 or t>2.78:return -1
	if t<0.19 or t>2.63:return 0
	if t<0.41 or t>2.40:return 1
	return 2

func lift()->float:
	var blend:=smoothstep(0.14,0.68,t)*(1.0-smoothstep(2.23,2.70,t))
	return roundf(blend*(64.0+3.0*sin(t*6.3)))
