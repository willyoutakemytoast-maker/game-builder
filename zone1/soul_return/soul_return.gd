extends Sprite2D
# Soul Return (kit): plays on the hit that costs a life.
#   Revive (lives left): the hero falls, the soul rises out of the body and
#   comes back, the hero gets up. Frame 39 is back on guard: the game takes over.
#   Last (no lives left): the soul leaves; the body stays down on the last frame
#   until the fail screen takes over.
# Sheets: 8 x 6 cells of 192 x 256, foot anchor (96, 238) -> centered offset
# (0, -110), played once at 12 fps. The 25 px recoil is baked in; the art faces
# right and is flipped around the feet to face left.
#
# Lives under the player's foot root (the actor). While it plays, the normal
# hero sprite, weapon and effects are hidden; the lane shadow stays.

const FPS := 12.0
const FRAMES := 48
const REVIVE_GUARD_FRAME := 39
const HERO_KEYS := {
	"enter2credits": "Enter2Credits",
	"mags_noctis": "Mags",
	"comet_eclipse": "Comet-Eclipse",
	"bowman": "Bowman",
	"e_va": "E-Va",
	"dark_kyubi": "Kyubi",
}

var game: Node = null
var last := false
var t := -1.0
var _hidden := {}
var _sheets := {}


func setup(host: Node) -> void:
	game = host
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	centered = true
	offset = Vector2(0, -110)
	hframes = 8
	vframes = 6
	visible = false
	z_as_relative = true


func playing() -> bool:
	return t >= 0.0


func current_frame() -> int:
	return mini(FRAMES - 1, int(floor(t * FPS))) if t >= 0.0 else -1


# The revive is back on guard: the game can hand control back.
func revive_done() -> bool:
	return t >= 0.0 and not last and current_frame() >= REVIVE_GUARD_FRAME


# The last life has played out and the body is holding on the ground.
func last_done() -> bool:
	return t >= 0.0 and last and t >= float(FRAMES) / FPS + 0.35


func start(is_last: bool, from_x: float) -> bool:
	var key: String = HERO_KEYS.get(str(game.character_id), "")
	if key == "":
		return false
	var path := "res://soul_return/%s-%s.png" % [key, "Last" if is_last else "Revive"]
	if not _sheets.has(path):
		_sheets[path] = load(path)
	texture = _sheets[path]
	last = is_last
	t = 0.0
	frame = 0
	# Face the hit: the art faces right toward an attacker on the right.
	flip_h = game.feet.x > from_x
	var vs: Dictionary = game.IdleAnimFx.CHARACTER_VISUAL_SCALES
	var sc := float(vs.get(str(game.character_id), 1.0))
	scale = Vector2(sc, sc)
	position = Vector2.ZERO
	_hide_hero()
	visible = true
	return true


func step(dt: float) -> void:
	if t < 0.0:
		return
	t += dt
	frame = current_frame()


func stop() -> void:
	t = -1.0
	visible = false
	_show_hero()


func _hide_hero() -> void:
	if not _hidden.is_empty():
		return
	for c in game.actor.get_children():
		if c == self or c == game.player_shadow or not (c is CanvasItem):
			continue
		_hidden[c] = c.visible
		c.visible = false


func _show_hero() -> void:
	for c in _hidden:
		if is_instance_valid(c):
			c.visible = _hidden[c]
	_hidden.clear()
