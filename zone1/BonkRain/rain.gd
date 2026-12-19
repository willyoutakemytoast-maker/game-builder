extends RefCounted
signal impact(point:Vector2, radius:float)
const FALL:=0.66
const GAP:=0.37
const FIRST:=0.65
const END:=2.85
var t:=-1.0
var marks:Array[Vector2]=[]
var fired:=0
var charges:=3
var side:=1
func cast(targets:Array[Vector2],direction:int)->bool:
	if t>=0 or charges<=0 or targets.is_empty(): return false
	marks.clear()
	for i in 3: marks.append(targets[i%targets.size()])
	side=direction
	fired=0
	charges-=1
	t=0
	return true
func step(dt:float):
	if t<0:return
	t+=dt
	while fired<3 and t>=FIRST+GAP*fired+FALL:
		var p:=marks[fired]
		fired+=1
		impact.emit(p,52.0)
	if t>=END:t=-1
func pose()->int:
	if t<0.04 or t>2.78:return -1
	if t<0.19 or t>2.63:return 0
	if t<0.41 or t>2.40:return 1
	return 2

func lift()->float:
	var blend:=smoothstep(0.14,0.68,t)*(1.0-smoothstep(2.23,2.70,t))
	return roundf(blend*(64.0+3.0*sin(t*6.3)))
