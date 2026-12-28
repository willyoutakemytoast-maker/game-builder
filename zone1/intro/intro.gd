extends Node2D
# Arcade intro: Kane's production intro (intro/story_layers.json): six animated
# shots drawn from per-frame draw lists at 12 fps, then the cast reel (one card
# per hero, 1.5 s each), then the title menu. Falls back to the still
# storyboard (intro/story.json) if the production file is missing. Any button
# or tap skips straight to the title.
const LAYERS := "res://intro/story_layers.json"
const STORY := "res://intro/story.json"
const MENU := "res://menu/menu.tscn"
const FADE := 0.25
const CAST_FADE := 0.12
const SHAKE_SHOT := "04"      # Foxu's panic: a small shake, letterbox stays put
const SHAKE := 6.0
const GameState := preload("res://game_state.gd")

# Each shot: {seconds, fade, shake, bg: Texture2D|null, frames: Array, fps}
var shots: Array = []
var _tex := {}
var i := 0
var t := 0.0
var top_bar := 42.0
var leaving := false
var layered := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not _load_layers():
		_load_story()
	GameState.intro_seen = true
	if shots.is_empty():
		_leave()


func _texture(path: String) -> Texture2D:
	var p := path if path.begins_with("res://") else "res://" + path
	if not _tex.has(p):
		_tex[p] = load(p) if ResourceLoader.exists(p) else null
	return _tex[p]


func _load_layers() -> bool:
	if not FileAccess.file_exists(LAYERS):
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(LAYERS))
	if typeof(data) != TYPE_DICTIONARY:
		return false
	top_bar = float(data.get("letterbox_top_px", 42))
	for s in data.get("shots", []):
		var bg := _texture(str(s.get("background", "")))
		if bg == null:
			return _fail_layers()
		for fr in s.get("frames", []):
			for it in fr:
				if _texture(str(it.get("file", ""))) == null:
					return _fail_layers()
		shots.append({"seconds": float(s.get("duration_seconds", 3.0)), "fade": FADE,
			"shake": SHAKE if str(s.get("id", "")) == SHAKE_SHOT else 0.0,
			"bg": bg, "frames": s.get("frames", []), "fps": float(s.get("fps", 12))})
	for c in data.get("cast", []):
		var card := _texture(str(c.get("file", "")))
		if card != null:
			shots.append({"seconds": float(c.get("duration_seconds", 1.5)), "fade": CAST_FADE,
				"shake": 0.0, "bg": card, "frames": [], "fps": 12.0, "hero": str(c.get("hero", ""))})
	layered = not shots.is_empty()
	return layered


func _fail_layers() -> bool:
	shots.clear()
	return false


func _load_story() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(STORY)) if FileAccess.file_exists(STORY) else null
	if typeof(data) != TYPE_DICTIONARY:
		return
	top_bar = float(data.get("letterbox_top", 42))
	for s in data.get("shots", []):
		var tex := _texture("res://intro/frames/%s" % str(s.get("image", "")))
		if tex != null:
			shots.append({"seconds": float(s.get("seconds", 3.0)), "fade": FADE,
				"shake": float(s.get("shake", 0.0)), "bg": tex, "frames": [], "fps": 12.0})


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
	if t >= float(shots[i]["seconds"]):
		t = 0.0
		i += 1
		if i >= shots.size():
			_leave()
			return
	queue_redraw()


# The draw list for shot s at time t (clamped to its last frame).
func frame_list(s: Dictionary, at: float) -> Array:
	var frames: Array = s["frames"]
	if frames.is_empty():
		return []
	return frames[clampi(int(floor(at * float(s["fps"]))), 0, frames.size() - 1)]


func _draw() -> void:
	if i >= shots.size():
		return
	var s: Dictionary = shots[i]
	var dur := float(s["seconds"])
	var shake := float(s["shake"])
	var off := Vector2.ZERO
	if shake > 0.0 and t < 0.6:
		off = (Vector2(randf_range(-shake, shake), randf_range(-shake, shake)) * (1.0 - t / 0.6)).round()
	draw_rect(Rect2(0, 0, 960, 540), Color.BLACK)
	draw_texture(s["bg"], off)
	for it in frame_list(s, t):
		var src: Array = it["src"]
		var dst: Array = it["dst"]
		var tex := _texture(str(it["file"]))
		if tex != null:
			draw_texture_rect_region(tex, Rect2(Vector2(dst[0], dst[1]) + off, Vector2(dst[2], dst[3])), Rect2(src[0], src[1], src[2], src[3]))
	# Letterbox (also hides the storyboard's shot label strip).
	draw_rect(Rect2(0, 0, 960, top_bar), Color.BLACK)
	var fade := float(s["fade"])
	var a := 0.0
	if t < fade:
		a = 1.0 - t / fade
	elif t > dur - fade:
		a = (t - (dur - fade)) / fade
	if a > 0.0:
		draw_rect(Rect2(0, 0, 960, 540), Color(0, 0, 0, clampf(a, 0.0, 1.0)))
