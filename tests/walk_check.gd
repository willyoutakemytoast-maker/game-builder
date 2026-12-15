extends Node

var player: CharacterBody2D
var start_x := 0.0
var frames := 0


func _ready() -> void:
	start_x = player.global_position.x
	Input.action_press("move_right")


func _process(_delta: float) -> void:
	frames += 1
	if frames < 30:
		return
	Input.action_release("move_right")
	var moved := player.global_position.x > start_x + 12.0
	if moved:
		print("BOOT_OK")
		get_tree().quit(0)
	else:
		push_error("walk failed %s -> %s" % [start_x, player.global_position.x])
		get_tree().quit(1)
