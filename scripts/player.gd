extends CharacterBody2D

const SPEED := 180.0
const LANE_TOP := 360.0
const LANE_BOTTOM := 470.0
const REST := 28.0
const REACH := 130.0
const ATTACK_OUT := 0.16
const ATTACK_BACK := 0.22

const INK := Color("141416")
const WHITE := Color("f4f0e6")
const COAT := Color("2c2c32")
const PALE := Color("ddd6c8")

var facing := 1.0
var attacking := false
var attack_time := 0.0

@onready var body: Node2D = $Body
@onready var yoyo: Node2D = $Body/Yoyo
@onready var string: Line2D = $Body/String


func _ready() -> void:
	_ensure_input()
	_build_visuals()
	string.z_index = 10
	yoyo.z_index = 11
	_update_yoyo()


func _physics_process(delta: float) -> void:
	var axis := Vector2.ZERO
	if attacking:
		attack_time += delta
		if attack_time >= ATTACK_OUT + ATTACK_BACK:
			attacking = false
			attack_time = 0.0
	else:
		axis = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if axis.x != 0.0:
			facing = signf(axis.x)
		if Input.is_action_just_pressed("attack"):
			start_attack()
			axis = Vector2.ZERO
	velocity = axis * SPEED
	move_and_slide()
	global_position.x = clampf(global_position.x, 48.0, 912.0)
	global_position.y = clampf(global_position.y, LANE_TOP, LANE_BOTTOM)
	_update_yoyo()
	body.scale.x = facing


func start_attack() -> void:
	if attacking:
		return
	attacking = true
	attack_time = 0.0


func yoyo_reach() -> float:
	if not attacking:
		return REST
	if attack_time <= ATTACK_OUT:
		return lerpf(REST, REACH, attack_time / ATTACK_OUT)
	var back := (attack_time - ATTACK_OUT) / ATTACK_BACK
	return lerpf(REACH, REST, clampf(back, 0.0, 1.0))


func _update_yoyo() -> void:
	var reach := yoyo_reach()
	yoyo.position = Vector2(reach, -78.0)
	string.points = PackedVector2Array([Vector2(28, -78), yoyo.position])


func _ensure_input() -> void:
	if InputMap.has_action("attack"):
		return
	for action in ["move_left", "move_right", "move_up", "move_down", "attack"]:
		InputMap.add_action(action, 0.2)
	_add_key("move_left", KEY_A)
	_add_key("move_left", KEY_LEFT)
	_add_key("move_right", KEY_D)
	_add_key("move_right", KEY_RIGHT)
	_add_key("move_up", KEY_W)
	_add_key("move_up", KEY_UP)
	_add_key("move_down", KEY_S)
	_add_key("move_down", KEY_DOWN)
	_add_key("attack", KEY_J)
	_add_button("move_left", JOY_BUTTON_DPAD_LEFT)
	_add_button("move_right", JOY_BUTTON_DPAD_RIGHT)
	_add_button("move_up", JOY_BUTTON_DPAD_UP)
	_add_button("move_down", JOY_BUTTON_DPAD_DOWN)
	_add_button("attack", JOY_BUTTON_A)
	_add_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_axis("move_up", JOY_AXIS_LEFT_Y, -1.0)
	_add_axis("move_down", JOY_AXIS_LEFT_Y, 1.0)


func _add_key(action: String, keycode: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	InputMap.action_add_event(action, event)


func _add_button(action: String, button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	InputMap.action_add_event(action, event)


func _add_axis(action: String, axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	InputMap.action_add_event(action, event)


func _build_visuals() -> void:
	if body.get_node_or_null("Coat") != null:
		return
	_poly(body, "BackLeg", PackedVector2Array([
		Vector2(-22, -70), Vector2(-6, -70), Vector2(-6, -16), Vector2(-22, -16)
	]), INK)
	_poly(body, "BackBoot", PackedVector2Array([
		Vector2(-28, -16), Vector2(-2, -16), Vector2(-2, -4), Vector2(-28, -4)
	]), PALE)
	_poly(body, "Coat", PackedVector2Array([
		Vector2(-40, -148), Vector2(18, -148), Vector2(34, -78),
		Vector2(22, -24), Vector2(-30, -24), Vector2(-46, -96)
	]), COAT)
	_poly(body, "Shirt", PackedVector2Array([
		Vector2(8, -120), Vector2(28, -120), Vector2(24, -70), Vector2(8, -78)
	]), WHITE)
	for index in 5:
		var origin := Vector2(-34 + index * 12, -156)
		_poly(body, "Spike%s" % index, PackedVector2Array([
			origin, origin + Vector2(6, 16), origin + Vector2(-6, 16)
		]), PALE)
	_circle(body, "Head", Vector2(6, -162), 26, INK)
	_circle(body, "Ear", Vector2(-16, -186), 12, INK)
	_circle(body, "EarInner", Vector2(-16, -186), 5, WHITE)
	_circle(body, "Face", Vector2(22, -160), 13, WHITE)
	_circle(body, "Eye", Vector2(28, -162), 4, INK)
	_circle(body, "Nose", Vector2(32, -154), 3, INK)
	_poly(body, "FrontLeg", PackedVector2Array([
		Vector2(4, -70), Vector2(22, -70), Vector2(22, -16), Vector2(4, -16)
	]), INK)
	_poly(body, "FrontBoot", PackedVector2Array([
		Vector2(0, -16), Vector2(30, -16), Vector2(30, -4), Vector2(0, -4)
	]), PALE)
	_circle(yoyo, "Disc", Vector2.ZERO, 14, INK)
	_circle(yoyo, "Ring", Vector2.ZERO, 7, WHITE)
	_circle(yoyo, "Hub", Vector2.ZERO, 3, INK)


func _poly(parent: Node2D, node_name: String, points: PackedVector2Array, color: Color) -> void:
	var shape := Polygon2D.new()
	shape.name = node_name
	shape.polygon = points
	shape.color = color
	parent.add_child(shape)


func _circle(parent: Node2D, node_name: String, center: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for index in 14:
		var angle := TAU * float(index) / 14.0
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	_poly(parent, node_name, points, color)
