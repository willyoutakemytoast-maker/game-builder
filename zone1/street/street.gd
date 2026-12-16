extends Node2D

const WIDTH := 2240
const LIMIT := WIDTH - 960
var far: Sprite2D
var shops: Sprite2D
var floor_art: Sprite2D

func layer(tex: Texture2D, top: int) -> Sprite2D:
	var s := Sprite2D.new()
	s.centered = false
	s.texture = tex
	s.position.y = top
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(s)
	return s

func _ready() -> void:
	far = layer(preload("sky.png"), 44)
	shops = layer(preload("shops.png"), 76)
	floor_art = layer(preload("ground.png"), 360)

# World space. Camera2D supplies the remaining negative motion.
func set_view(left: float) -> void:
	var x := clampf(left, 0, LIMIT)
	far.position.x = roundf(x * 0.76)
	shops.position.x = roundf(x * 0.05)

func near_edge(x: float) -> float:
	return 403.0 + 117.0 * smoothstep(370.0, 920.0, x)
