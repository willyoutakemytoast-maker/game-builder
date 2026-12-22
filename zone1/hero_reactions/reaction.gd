extends RefCounted
const HEROES=["Enter2Credits","Comet-Eclipse","E-Va","Bowman","Kyubi","Mags"]
const CLIPS={
"jab":[0],"cross":[1],"backhand":[2,3,8,9],"hammer":[1,8,9],
"bull_rush":[3,7,8,9],"earthbreaker":[3,8,9],"grab":[4],
"lift":[5],"carry":[6],"throw":[7,8],"down":[9],"get_up":[10,11]}
const SPEED=[10,10,12,12,10,10,10,10,10,6,5,6]
static func build(hero:String)->SpriteFrames:
	assert(hero in HEROES)
	var frames=SpriteFrames.new()
	frames.remove_animation("default")
	var sheet=load("res://hero_reactions/"+hero+".png")
	var k=0
	for clip in CLIPS:
		frames.add_animation(clip)
		frames.set_animation_speed(clip,SPEED[k])
		frames.set_animation_loop(clip,false)
		for cell in CLIPS[clip]:
			var tile=AtlasTexture.new()
			tile.atlas=sheet
			tile.region=Rect2(cell%4*192,floori(cell/4.0)*160,192,160)
			tile.filter_clip=true
			frames.add_frame(clip,tile)
		k+=1
	return frames
# Menoga facing left. Offsets give hero sprite center from boss feet.
static func carry(frame:int,mirror:bool=false)->Vector2:
	var p:Vector2=[Vector2(-78,-64),Vector2(-54,-64),Vector2(-33,-111),Vector2(-4,-155),Vector2(0,-155),Vector2(0,-155),Vector2(25,-153),Vector2(25,-153)][frame]
	return Vector2(-p.x,p.y) if mirror else p
static func grabbed_pose(frame:int)->int:
	return 4 if frame<=1 else (5 if frame==2 else 6)
static func fall(u:float,travel:float=275.0)->Vector2:
	u=clampf(u,0,1)
	return Vector2(25-(travel+25)*u,lerpf(-153,-64,u)-260*u*(1-u))
