extends Node2D
# Afterburn (user-supplied design): child of the enemy's sprite. Call ignite
# when it finishes getting up from the burn. A heat-tinted copy of the current
# frame pulses over the body, and five procedural flame tongues, embers and a
# smoke trail sit on its head and shoulders. Orange, or green for Rosa.
# Host adaptation: works with an AnimatedSprite2D parent (as written) or a
# Sprite2D using a sprite sheet (hframes/vframes or a region), like the thugs.
var elapsed := 3.0
var rosa := false
var cache := {}
var cover: Sprite2D
var sparks: Sprite2D
var last := -1
var source: Node2D               # AnimatedSprite2D or Sprite2D
var _atlas := {}                 # Sprite2D sheet frame -> AtlasTexture
var pad := Vector2i(24,48)
const HOT = [Color("be2314"),Color("ff530b"),Color("ffab0b"),Color("fff57d"),Color("fffdd2")]
const GREEN = [Color("007455"),Color("00cc60"),Color("64fa39"),Color("daff62"),Color("ffffd6")]

func _ready():
	source = get_parent() as Node2D
	if not (source is AnimatedSprite2D or source is Sprite2D): source = null
	if not source: return
	z_index = 1
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cover = Sprite2D.new()
	sparks = Sprite2D.new()
	add_child(cover)
	add_child(sparks)
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform vec3 heat;
uniform float intensity;
varying vec4 tint;
void vertex(){tint=COLOR;}
void fragment(){
 vec4 s=texture(TEXTURE,UV);
 COLOR=vec4(mix(s.rgb,heat,0.35+0.65*max(s.r,max(s.g,s.b))),s.a*intensity)*tint;
}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	cover.material = mat
	extinguish()

func ignite(green := false):
	rosa = green
	elapsed = 0.0
	last = -1
	show()
	set_process(true)
	_process(0.0)

func extinguish():
	elapsed = 3.0
	hide()
	set_process(false)

func pulse(t: float) -> float:
	return (0.32+0.15*sin(t*TAU*2.5))*smoothstep(0.0,1.0,3.0-t)

func _process(delta):
	elapsed += delta
	if elapsed >= 3.0:
		extinguish()
		return
	if not source: return
	var tex := _frame_texture()
	if not tex:
		cover.hide()
		sparks.hide()
		last = -1
		return
	cover.show()
	sparks.show()
	for child in [cover,sparks]:
		child.flip_h = source.flip_h
		child.flip_v = source.flip_v
		child.position = source.offset + (Vector2.ZERO if source.centered else tex.get_size()*0.5)
	cover.material.set_shader_parameter("heat",Vector3(0.22,1.0,0.14) if rosa else Vector3(1.0,0.31,0.02))
	cover.material.set_shader_parameter("intensity",pulse(elapsed))
	var tick := int(elapsed*20)
	if tick == last and cover.texture == tex: return
	last = tick
	cover.texture = tex
	if not cache.has(tex): cache[tex] = anchors(tex.get_image())
	var im := flames(Vector2i(tex.get_size()),cache[tex],elapsed,rosa)
	if sparks.texture and sparks.texture.get_size() == Vector2(im.get_size()):
		sparks.texture.update(im)
	else:
		sparks.texture = ImageTexture.create_from_image(im)

# The texture of the frame the parent is showing now.
func _frame_texture() -> Texture2D:
	if source is AnimatedSprite2D:
		var a := source as AnimatedSprite2D
		return a.sprite_frames.get_frame_texture(a.animation, a.frame) if a.sprite_frames else null
	var s := source as Sprite2D
	if s.texture == null: return null
	var region := Rect2()
	if s.region_enabled:
		region = s.region_rect
	else:
		var fs := s.texture.get_size() / Vector2(maxi(1, s.hframes), maxi(1, s.vframes))
		region = Rect2(Vector2(s.frame % maxi(1, s.hframes), s.frame / maxi(1, s.hframes)) * fs, fs)
	if region.size == s.texture.get_size(): return s.texture
	var key := [s.texture.get_rid(), region]
	if not _atlas.has(key):
		var at := AtlasTexture.new()
		at.atlas = s.texture
		at.region = region
		_atlas[key] = at
	return _atlas[key]

func is_burning_now() -> bool:
	return visible and elapsed < 3.0

func anchors(im: Image) -> Array:
	if im.is_compressed(): im.decompress()
	var rect := im.get_used_rect()
	if rect.size.y < 5: return []
	var top := rect.position.y
	var scale_px := rect.size.y / 100.0
	var center := 0.0
	var count := 0
	for y in range(top,mini(top+5,rect.end.y)):
		for x in range(rect.position.x,rect.end.x):
			if im.get_pixel(x,y).a > 0.5:
				center += x
				count += 1
	if count == 0: return []
	center = center / count + 2.0
	# Rivals kit: the Acrobat's ponytail sits off-centre; shift the head flame.
	if source and source.has_meta("head_shift"): center += float(source.get_meta("head_shift"))
	var result := []
	for dx in [-6,1,9,19,27]:
		var x := clampi(roundi(center+dx*scale_px),0,im.get_width()-1)
		var start := top if dx < 15 else top+int(scale_px*14)
		var found := false
		for shift in range(16):
			for y in range(start,mini(rect.end.y,top+int(scale_px*36))):
				if im.get_pixel(x,y).a > 0.5:
					result.append(Vector2i(x,y+3)+pad)
					found = true
					break
			if found: break
			x = clampi(x+int(sign(center-x)),0,im.get_width()-1)
	return result

func flames(size: Vector2i, pts: Array, t: float, green: bool) -> Image:
	var im := Image.create(size.x+2*pad.x,size.y+2*pad.y,false,Image.FORMAT_RGBA8)
	var fade := smoothstep(0.0,1.0,3.0-t)
	if pts.size()<5 or fade<0.03: return im
	var pal := GREEN if green else HOT
	for j in range(22):
		var smoke := Vector2i(roundi(0.32*j+2.4*sin(t*5-j*0.35)), -8-j)
		var p: Vector2i = pts[1]+smoke
		im.fill_rect(Rect2i(p,Vector2i(2+j/9,2)),Color(0.13,0.11,0.16,0.65*fade*(1.0-j/22.0)))
	for i in range(5):
		var base: Vector2i = pts[i]
		var phase := 11.0*t+4.1*i
		var h := roundi(fade*([11,17,12,14,10][i]+2.5*sin(phase)+1.4*sin(1.7*phase)))
		for y in range(h):
			var f := float(y)/h
			var bend := roundi(f*(2.6*sin(phase-5*f)+2*f))
			var r := fade*(4.5+0.7*cos(phase-9*f))*pow(1.0-f,0.77)
			for x in range(-floori(r),floori(r)+1):
				var heat := 1.14-f*0.88-0.85*absf(x+0.55*sin(5*f+phase))/(r+0.6)+0.09*sin(phase+0.85*x+6*f)
				var col: Color = pal[clampi(floori(heat*4.1),0,4)]
				col.a = minf(1.0,fade*2)
				im.set_pixel(base.x+x+bend,base.y-y,col)
		var age := fmod(t*1.52+i*0.37,1.0)
		var pos := base+Vector2i(roundi(5*sin(phase*0.45)+age*6),-roundi(7+age*21))
		var ember: Color = pal[3 if age<0.4 else 2]
		ember.a = fade*(1.0-age)
		im.fill_rect(Rect2i(pos,Vector2i(1,2)),ember)
	return im
