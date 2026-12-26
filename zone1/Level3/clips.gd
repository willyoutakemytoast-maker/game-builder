extends RefCounted
## Attach generated SpriteFrames to a centered AnimatedSprite2D at (0,-42).
const IDS = ["red_snapper","blue_shell","sand_creeper","coconut","fiddler","ghost"]
const ACTION = ["pinch","shield_bash","ambush","throw","grab","rush"]
const HP = [2,4,3,6,5,2]

static func build(id:String) -> SpriteFrames:
	var i := IDS.find(id)
	assert(i >= 0)
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var regular := load("res://Level3/enemies/"+id+".png") as Texture2D
	var status := load("res://Level3/reactions/"+id+".png") as Texture2D
	add(frames,regular,"idle",[0,1,0,3],4,true)
	add(frames,regular,"walk",[0,1,2,3],10,true)
	add(frames,regular,ACTION[i],[4,5,6,7],6,false)
	add(frames,regular,"hit",[8],6,false)
	add(frames,regular,"launch",[8,9],10,false)
	add(frames,regular,"knockdown",[9,10,10],7,false)
	add(frames,regular,"get_up",[10,9,8,0],10,false)
	add(frames,regular,"defeat",[8,9,10,11],9,false)
	for r in 4:
		var j := r*4
		add(frames,status,["burn","rosa_burn","shock","freeze"][r],[j,j+1,j+2,j+3],8,r<2)
	return frames

static func add(frames:SpriteFrames, sheet:Texture2D, key:String, indices:Array, fps:int, looped:bool):
	frames.add_animation(key)
	frames.set_animation_speed(key,fps)
	frames.set_animation_loop(key,looped)
	for k in indices:
		var tile := AtlasTexture.new()
		tile.atlas=sheet
		tile.region=Rect2(k%4*160,floori(k/4.0)*112,160,112)
		tile.filter_clip=true
		frames.add_frame(key,tile)
