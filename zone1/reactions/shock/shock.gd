class_name ThugShock
extends Sprite2D
enum Kind { STANDARD, SPEED, HEAVY }
@export var kind:Kind=Kind.STANDARD
@export var reduced_flash=false
@export var body:CanvasItem
# Host addition: an enemy type with its own one-row shock strip (rivals kit).
var custom_sheet:Texture2D
signal finished
var elapsed=-1.0
var restore=false
var arcs=Sprite2D.new()
func _ready():
	texture=custom_sheet if custom_sheet else load(get_script().resource_path.get_base_dir().path_join("Thug-Shock-WBW.png"))
	hframes=4
	vframes=1 if custom_sheet else 3
	offset=Vector2(0,-54)
	arcs.texture=load(get_script().resource_path.get_base_dir().path_join("Gold-Arcs.png"))
	arcs.hframes=4
	arcs.vframes=2
	arcs.offset=offset
	arcs.show_behind_parent=true
	add_child(arcs)
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	hide()
	set_process(false)
func trigger(facing_right=false)->bool:
	if elapsed>=0 or not is_instance_valid(body) or not body.visible:return false
	restore=body.visible
	body.hide()
	flip_h=facing_right
	elapsed=0.0
	show()
	set_process(true)
	_process(0)
	return true
func _process(delta):
	if elapsed<0:return
	elapsed+=delta
	if elapsed>=0.55 or not is_instance_valid(body):
		cancel()
		return
	var white=reduced_flash or elapsed<0.17 or elapsed>=0.36
	arcs.visible=not reduced_flash
	arcs.frame=mini(7,int(elapsed*15))
	frame=(0 if custom_sheet else int(kind)*4)+(1 if white else 2)
func cancel():
	if elapsed<0:return
	hide()
	set_process(false)
	elapsed=-1.0
	if is_instance_valid(body):body.visible=restore
	finished.emit()
func _exit_tree():
	cancel()
