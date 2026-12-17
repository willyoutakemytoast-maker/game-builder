extends Node2D

# Parent to the player's feet. Call step() once per game tick.
signal apex
signal finished
const RELEASE := 0.20
const RISE := 0.40
const PEAK := RELEASE + RISE
const END := PEAK + 0.16

var pose := Sprite2D.new()
var elapsed := -1.0
var coin := Vector2.ZERO
var player: Sprite2D

func _ready() -> void:
	pose.texture = preload("panda_toss.png")
	pose.hframes = 2
	pose.vframes = 2
	pose.position = Vector2(0, -52)
	pose.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pose.show_behind_parent = true
	add_child(pose)
	hide()

func start(body: Sprite2D) -> void:
	if elapsed >= 0:
		return
	player = body
	scale.x = -1.0 if body.flip_h else 1.0
	body.hide()
	elapsed = 0
	show()
	step(0)

func cancel() -> void:
	if elapsed >= 0 and is_instance_valid(player):
		player.show()
	elapsed = -1
	hide()

func step(dt: float) -> void:
	if elapsed < 0:
		return
	var old := elapsed
	elapsed += dt
	var crossing := old < PEAK and elapsed >= PEAK
	if crossing:
		elapsed = PEAK
	if elapsed >= END:
		cancel()
		finished.emit()
		return
	pose.frame = 0 if elapsed < 0.12 else (1 if elapsed < RELEASE else (2 if elapsed < 0.42 else 3))
	if pose.frame == 0:
		coin = Vector2(30, -68)
	elif pose.frame == 1:
		coin = Vector2(23, -86)
	else:
		var t := clampf((elapsed - RELEASE) / RISE, 0, 1)
		coin = Vector2(23 + 11 * t, -91 - 65 * t * (2 - t)).round()
	queue_redraw()
	if crossing:
		apex.emit()

func _draw() -> void:
	if elapsed < 0:
		return
	var width := 5.0
	if elapsed >= RELEASE:
		width = 1 + 4 * absf(cos((elapsed - RELEASE) * TAU * 5))
	if elapsed >= PEAK:
		var flash := 1.0 - (elapsed - PEAK) / (END - PEAK)
		for d in [Vector2.RIGHT, Vector2.DOWN]:
			draw_line(coin - d * 13 * flash, coin + d * 13 * flash, Color(0.86, 0.96, 1, flash), 2)
		width *= flash
	for row in range(-5, 6):
		var r := roundi(width * sqrt(1.0 - row * row / 30.0))
		for col in range(-r - 1, r + 2):
			var color := Color("172037")
			if abs(col) <= r:
				color = Color("e8f6ff") if row < 0 else Color("8b9dbb")
				if abs(col) < r - 1 and abs(row) < 4:
					color = Color("ffffff") if abs(row + col) <= 1 else Color("657a99")
			draw_rect(Rect2(coin + Vector2(col, row), Vector2.ONE), color)
