extends Sprite2D
# White hit flash (arcade classics polish, part 1 #3): a child of an enemy
# sprite that copies its current frame as a white silhouette for a few frames
# after a hit, the way the Konami brawlers flash a struck enemy. Its own
# shader, so the enemy's palette shader is untouched; runs on the phone
# renderer too. Lives in scaled time, so it holds through hit-stop.

static var flash_on := true

const SHADER := preload("res://fx/hit_flash.gdshader")
const LIFE := 0.075

var t := 0.0


func _ready() -> void:
	use_parent_material = false
	material = ShaderMaterial.new()
	material.shader = SHADER
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	show_behind_parent = false
	visible = false


func flash() -> void:
	if not flash_on:
		return
	t = LIFE
	_copy()
	visible = true


func _copy() -> void:
	var src := get_parent() as Sprite2D
	if src == null:
		return
	texture = src.texture
	hframes = src.hframes
	vframes = src.vframes
	frame = src.frame
	offset = src.offset
	flip_h = src.flip_h
	flip_v = src.flip_v
	centered = src.centered
	region_enabled = src.region_enabled
	region_rect = src.region_rect
	rotation = 0.0


func _process(delta: float) -> void:
	if not visible:
		return
	t -= delta
	var src := get_parent() as Sprite2D
	# Hidden owner (burning, gone): no flash.
	if t <= 0.0 or src == null or src.texture == null or src.self_modulate.a < 0.5 or src.modulate.a < 0.05:
		visible = false
		return
	_copy()
	(material as ShaderMaterial).set_shader_parameter("strength", clampf(t / LIFE, 0.0, 1.0) * 0.85)
