extends Node2D
# Arcade intro: plays the shots in intro/story.json (Kane's art) with fades,
# then the title menu. Any button or tap skips straight to the title.
const STORY := "res://intro/story.json"
const MENU := "res://menu/menu.tscn"
const FADE := 0.25
const GameState := preload("res://game_state.gd")

var shots: Array = []
var textures: Array = []
var i := 0
var t := 0.0
var top_bar := 42.0
var leaving := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var data = JSON.parse_string(FileAccess.get_file_as_string(STORY)) if FileAccess.file_exists(STORY) else null
	if typeof(data) == TYPE_DICTIONARY:
		top_bar = float(data.get("letterbox_top", 42))
		for s in data.get("shots", []):
			var p := "res://intro/frames/%s" % str(s.get("image", ""))
			if ResourceLoader.exists(p):
				shots.append(s)
				textures.append(load(p))
	GameState.intro_seen = true
	if shots.is_empty():
		_leave()


func _leave() -> void:
	if leaving:
		return
	leaving = true
	get_tree().change_scene_to_file.call_deferred(MENU)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventScreenTouch or event is InputEventMouseButton):
		get_viewport().set_input_as_handled()
		_leave()


func _process(dt: float) -> void:
	if leaving or shots.is_empty():
		return
	t += dt
	if t >= float(shots[i].get("seconds", 3.0)):
		t = 0.0
		i += 1
		if i >= shots.size():
			_leave()
			return
	queue_redraw()


func _draw() -> void:
	if i >= shots.size():
		return
	var s: Dictionary = shots[i]
	var dur := float(s.get("seconds", 3.0))
	var shake := float(s.get("shake", 0.0))
	var off := Vector2.ZERO
	if shake > 0.0 and t < 0.6:
		off = Vector2(randf_range(-shake, shake), randf_range(-shake, shake)) * (1.0 - t / 0.6)
	draw_rect(Rect2(0, 0, 960, 540), Color.BLACK)
	draw_texture(textures[i], off.round())
	# Hide the storyboard's shot label strip.
	draw_rect(Rect2(0, 0, 960, top_bar), Color.BLACK)
	var a := 0.0
	if t < FADE:
		a = 1.0 - t / FADE
	elif t > dur - FADE:
		a = (t - (dur - FADE)) / FADE
	if a > 0.0:
		draw_rect(Rect2(0, 0, 960, 540), Color(0, 0, 0, clampf(a, 0.0, 1.0)))
