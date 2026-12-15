extends SceneTree

func _initialize() -> void:
	var packed := load("res://scenes/street.tscn") as PackedScene
	if packed == null:
		push_error("street scene failed to load")
		quit(1)
		return
	var street := packed.instantiate()
	root.add_child(street)
	var player: CharacterBody2D = street.get_node("Player")
	var shown: String = street.get_node("HUD/Name").text
	if shown != "ENTER2CREDITS":
		push_error("HUD name is %s" % shown)
		quit(1)
		return
	player.start_attack()
	player.attack_time = player.ATTACK_OUT
	var extended: float = player.yoyo_reach()
	if extended < player.REACH - 1.0:
		push_error("yo-yo reach was %s" % extended)
		quit(1)
		return
	player.attacking = false
	player.attack_time = 0.0
	var watcher_script := load("res://tests/walk_check.gd") as Script
	var watcher := Node.new()
	watcher.set_script(watcher_script)
	watcher.set("player", player)
	street.add_child(watcher)
