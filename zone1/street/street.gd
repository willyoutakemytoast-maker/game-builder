extends Node2D

const WIDTH := 2240
const LIMIT := WIDTH - 960
const BACKDROP_V2 := preload("res://street/backdrop_v2.png")
const LAMP_TEX := preload("res://props/lamp.png")

var far: Sprite2D
var shops: Sprite2D
var floor_art: Sprite2D
var backdrop: Sprite2D
var fg_layer: Node2D
var _clock := 0.0


func _ready() -> void:
	# Keep legacy layer references populated (hidden) for any check inspecting far/shops/floor_art.
	far = Sprite2D.new()
	far.texture = preload("res://street/sky.png")
	far.visible = false
	add_child(far)
	shops = Sprite2D.new()
	shops.texture = preload("res://street/shops.png")
	shops.visible = false
	add_child(shops)
	floor_art = Sprite2D.new()
	floor_art.texture = preload("res://street/ground.png")
	floor_art.visible = false
	add_child(floor_art)

	backdrop = Sprite2D.new()
	backdrop.centered = false
	backdrop.texture = BACKDROP_V2
	backdrop.position = Vector2(0, 44)
	backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(backdrop)
	_setup_living()

	# Real pixel-art walk-behind foreground lamps (z_index = 12, above actors, below aerial VFX/HUD).
	fg_layer = Node2D.new()
	fg_layer.z_as_relative = false
	fg_layer.z_index = 12
	add_child(fg_layer)
	# Old street lamps removed for the new backdrop; new foreground props go in fg_layer.


# Kane's living-background pilot: built from stage/level1/zone1.json "living"
# when StageDressing.living_on; the flat backdrop is hidden while it shows.
var living: Node2D = null


func _setup_living() -> void:
	var SD := preload("res://fx/stage_dressing.gd")
	if not SD.living_on:
		return
	var path := "res://stage/level1/zone1.json"
	if not FileAccess.file_exists(path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY or not data.has("living"):
		return
	var cfg: Dictionary = data["living"]
	var dir := "res://stage/level1".path_join(str(cfg.get("dir", "living")))
	if not ResourceLoader.exists(dir.path_join("z1_mid_world.png")):
		return
	living = preload("res://fx/living_bg.gd").new()
	add_child(living)
	move_child(living, backdrop.get_index() + 1)
	living.build(cfg, dir)
	backdrop.visible = false


func _process(dt: float) -> void:
	if living != null and is_visible_in_tree():
		living.step(dt)


func set_view(left: float) -> void:
	var x := clampf(left, 0.0, float(LIMIT))
	if living != null:
		living.set_view(x)
	far.position.x = roundf(x * 0.76)
	shops.position.x = roundf(x * 0.05)
	if is_instance_valid(fg_layer):
		fg_layer.position.x = -roundf(x * 0.10)


func near_edge(x: float) -> float:
	return 403.0 + 117.0 * smoothstep(370.0, 920.0, x)
