extends Node2D
# Breakable street props (Level 1 breakables kit).
#
# Each kind has an intact sprite and a break sheet: 4 x 3 cells of 160 x 144,
# anchor (80,128) on the floor, 12 fps. On the last hit the intact sprite is
# swapped for the break sheet, frames 0-11 play once, then the debris holds
# and fades. Hydrant water, fusebox arcs and brazier fire loop frames 8-11
# while their effect lasts. The game (demo.gd) applies the effect itself.
#
#   crate, barrel        heal 2 HP, or a support drop at full HP
#   trash_can, ice_bucket heal 2 HP
#   newspaper_box, gold_urn  a support drop (gacha)
#   lucky_crate          a support drop, Epic or better
#   hydrant              water jet pushes enemies
#   fusebox              shocks enemies nearby
#   brazier              leaves fire that burns enemies standing in it

signal broken(prop: Node2D, kind: String, world_pos: Vector2)

const GOLD_ARCS_TEX := preload("res://reactions/shock/Gold-Arcs.png")
const ART_SCALE := 0.8          # kit art scaled about its floor anchor to sit with the fighters
const CELL := Vector2(160, 144)
const ANCHOR := Vector2(80, 128)
const FPS := 12.0
const KINDS := {
	"crate": {"tex": preload("res://props/crate.png"), "brk": preload("res://props/wooden_crate_break.png"), "hp": 2, "loop": 0.0},
	"barrel": {"tex": preload("res://props/barrel.png"), "brk": preload("res://props/oil_barrel_break.png"), "hp": 2, "loop": 0.0},
	"trash_can": {"tex": preload("res://props/trash_can.png"), "brk": preload("res://props/trash_can_break.png"), "hp": 2, "loop": 0.0},
	"newspaper_box": {"tex": preload("res://props/newspaper_box.png"), "brk": preload("res://props/newspaper_box_break.png"), "hp": 2, "loop": 0.0},
	"ice_bucket": {"tex": preload("res://props/ice_bucket.png"), "brk": preload("res://props/ice_bucket_break.png"), "hp": 2, "loop": 0.0},
	"gold_urn": {"tex": preload("res://props/gold_urn.png"), "brk": preload("res://props/gold_urn_break.png"), "hp": 2, "loop": 0.0},
	"lucky_crate": {"tex": preload("res://props/lucky_crate.png"), "brk": preload("res://props/lucky_crate_break.png"), "hp": 2, "loop": 0.0},
	"hydrant": {"tex": preload("res://props/hydrant.png"), "brk": preload("res://props/hydrant_break.png"), "hp": 1, "loop": 1.6},
	"fusebox": {"tex": preload("res://props/fusebox.png"), "brk": preload("res://props/fusebox_break.png"), "hp": 1, "loop": 0.75},
	"brazier": {"tex": preload("res://props/brazier.png"), "brk": preload("res://props/brazier_break.png"), "hp": 1, "loop": 3.0},
	# Level 3 (Crimson Coast kit): 4-frame strips (intact, then breaking), 96x96
	# cells, pivot (48,88), at the kit's 1:1 scale. One hit breaks them.
	"cooler": {"strip": preload("res://Level3/props/cooler.png"), "hp": 1, "loop": 0.0},
	"beach_chair": {"strip": preload("res://Level3/props/chair.png"), "hp": 1, "loop": 0.0},
	"beach_barrel": {"strip": preload("res://Level3/props/barrel.png"), "hp": 1, "loop": 0.0},
	# Level 4 (Lemon kit): intact, cracked, burst, debris; 160x144, pivot (80,136).
	"citrus_crate": {"strip": preload("res://Level4/props/crate.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	"lemon_stand": {"strip": preload("res://Level4/props/stand.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	"sugar": {"strip": preload("res://Level4/props/sugar.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	"statue": {"strip": preload("res://Level4/props/statue.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	"dispenser": {"strip": preload("res://Level4/props/dispenser.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	"acid_barrel": {"strip": preload("res://Level4/props/barrel.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	# Level 8 (pixel-art pack): breaks into one support drop
	"muffin_crate": {"strip": preload("res://Level8/props/muffin_crate.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	# Levels 2, 6 and 7 (Kane): two heal 2, one heals 3, one drops a support.
	"speaker_stack": {"strip": preload("res://level2/props/speaker_stack.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	"champagne_bucket": {"strip": preload("res://level2/props/champagne_bucket.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	"vip_stanchion": {"strip": preload("res://level2/props/vip_stanchion.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	"boiler_valve_drum": {"strip": preload("res://level2/props/boiler_valve_drum.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	"bone_pile": {"strip": preload("res://Level6/props/bone_pile.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	"brimstone_urn": {"strip": preload("res://Level6/props/brimstone_urn.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	"soul_lantern": {"strip": preload("res://Level6/props/soul_lantern.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	"obsidian_shard": {"strip": preload("res://Level6/props/obsidian_shard.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	"flight_case": {"strip": preload("res://Level7/props/flight_case.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	"server_crate": {"strip": preload("res://Level7/props/server_crate.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	"camera_dolly": {"strip": preload("res://Level7/props/camera_dolly.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	"water_cooler": {"strip": preload("res://Level7/props/water_cooler.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	# Level 5 (Butter kit)
	"milk": {"strip": preload("res://Level5/props/milk.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	"butter_crate": {"strip": preload("res://Level5/props/crate.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	"churn": {"strip": preload("res://Level5/props/churn.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	"cream_drum": {"strip": preload("res://Level5/props/drum.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	"toast_stack": {"strip": preload("res://Level5/props/toast.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
	"golden_cow": {"strip": preload("res://Level5/props/cow.png"), "cell": Vector2(160, 144), "pivot": Vector2(80, 136), "hp": 1, "loop": 0.0},
}
const STRIP_CELL := Vector2(96, 96)
const STRIP_PIVOT := Vector2(48, 88)
const STRIP_FPS := 9.0
const DEBRIS_HOLD := 1.6
const DEBRIS_FADE := 0.6
# Props whose effect loops (hydrant water, fusebox arcs, brazier fire) keep
# animating to the end and leave quickly once the effect stops, instead of
# freezing on the last frame with the effect stuck mid-air.
const LOOPER_HOLD := 0.15
const LOOPER_FADE := 0.4
# Hydrant jet: a horizontal stream along the floor in the hit direction while
# the water runs (the host pushes enemies standing in it).
const JET_REACH := 260.0
const JET_LANE := 56.0
# Kane's jet art (props/hydrant_jet.png): a horizontal strip of equal cells,
# the nozzle at the left middle of each cell, looping at 12 fps. Until it
# exists nothing extra is drawn (the break sheet's own water shows).
const JET_TEX_PATH := "res://props/hydrant_jet.png"
const JET_FRAMES := 6
static var _jet_tex: Texture2D = null
static var _jet_checked := false

var kind := "crate"
var hp := 2
var intact := true
var fx_timer := 0.0           # seconds the kind's effect stays active after breaking
var flash_timer := 0.0
var clock := 0.0
var break_t := -1.0
var _jet_dir := 1
var sprite: Sprite2D = null
var fx_overlay: Node2D = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func setup(p_kind: String, pos: Vector2) -> void:
	kind = p_kind if KINDS.has(p_kind) else "crate"
	var spec: Dictionary = KINDS[kind]
	position = pos
	hp = int(spec["hp"])
	intact = true
	fx_timer = 0.0
	flash_timer = 0.0
	break_t = -1.0
	clock = fmod(pos.x * 0.017, 6.28)
	if sprite == null:
		sprite = Sprite2D.new()
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.scale = Vector2(ART_SCALE, ART_SCALE)
		add_child(sprite)
	if fx_overlay == null:
		fx_overlay = _PropFxOverlay.new()
		fx_overlay.owner_prop = self
		fx_overlay.z_index = 2
		fx_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(fx_overlay)
	if spec.has("strip"):
		sprite.texture = spec["strip"]
		sprite.hframes = 4
		sprite.vframes = 1
		sprite.frame = 0
		sprite.centered = true
		sprite.scale = Vector2.ONE
		var cell: Vector2 = spec.get("cell", STRIP_CELL)
		sprite.offset = cell * 0.5 - Vector2(spec.get("pivot", STRIP_PIVOT))
		sprite.position = Vector2.ZERO
		sprite.flip_h = false
		sprite.visible = true
		sprite.modulate = Color.WHITE
		queue_redraw()
		return
	sprite.scale = Vector2(ART_SCALE, ART_SCALE)
	var tex: Texture2D = spec["tex"]
	sprite.texture = tex
	sprite.hframes = 1
	sprite.vframes = 1
	sprite.frame = 0
	sprite.centered = true
	sprite.offset = Vector2(0.0, -float(tex.get_height()) * 0.5)
	sprite.position = Vector2.ZERO
	sprite.flip_h = false
	sprite.visible = true
	sprite.modulate = Color.WHITE
	queue_redraw()


func is_strip() -> bool:
	return KINDS[kind].has("strip")


func intact_half_width() -> float:
	if is_strip():
		return (30.0 if not KINDS[kind].has("cell") else 44.0) * absf(scale.x)
	return float((KINDS[kind]["tex"] as Texture2D).get_width()) * ART_SCALE * 0.5 * absf(scale.x)


func intact_height() -> float:
	if is_strip():
		return 70.0 if not KINDS[kind].has("cell") else 100.0
	return float((KINDS[kind]["tex"] as Texture2D).get_height()) * ART_SCALE


func take_hit(from_x: float) -> bool:
	if not intact:
		return false
	hp -= 1
	flash_timer = 0.14
	_jet_dir = 1 if position.x >= from_x else -1
	if hp <= 0:
		intact = false
		fx_timer = float(KINDS[kind]["loop"])
		break_t = 0.0
		if is_strip():
			sprite.frame = 1
			sprite.flip_h = _jet_dir < 0
			broken.emit(self, kind, position)
			queue_redraw()
			return true
		sprite.texture = KINDS[kind]["brk"]
		sprite.hframes = 4
		sprite.vframes = 3
		sprite.frame = 0
		sprite.offset = CELL * 0.5 - ANCHOR
		sprite.flip_h = _jet_dir < 0
		sprite.modulate = Color.WHITE
		broken.emit(self, kind, position)
	queue_redraw()
	return not intact


func step(dt: float) -> void:
	clock += dt
	flash_timer = maxf(0.0, flash_timer - dt)
	if intact:
		sprite.modulate = Color(1.65, 1.55, 1.4) if flash_timer > 0.0 else Color.WHITE
		if is_instance_valid(fx_overlay):
			fx_overlay.queue_redraw()
		return
	fx_timer = maxf(0.0, fx_timer - dt)
	break_t += dt
	if is_strip():
		sprite.frame = mini(3, 1 + int(break_t * STRIP_FPS))
		sprite.modulate.a = clampf(1.0 - (break_t - 3.0 / STRIP_FPS - DEBRIS_HOLD) / DEBRIS_FADE, 0.0, 1.0)
		queue_redraw()
		return
	var f := floori(break_t * FPS)
	var looping := float(KINDS[kind]["loop"]) > 0.0
	if f >= 12:
		f = (8 + (f - 12) % 4) if looping else 11
	sprite.frame = clampi(f, 0, 11)
	# Hold the debris, then fade it. Loopers keep animating and leave quickly
	# once their effect stops.
	if looping:
		var end := maxf(12.0 / FPS, float(KINDS[kind]["loop"])) + LOOPER_HOLD
		sprite.modulate.a = clampf(1.0 - (break_t - end) / LOOPER_FADE, 0.0, 1.0)
	else:
		var settle := 12.0 / FPS + DEBRIS_HOLD
		sprite.modulate.a = clampf(1.0 - (break_t - settle) / DEBRIS_FADE, 0.0, 1.0)
	if is_instance_valid(fx_overlay):
		fx_overlay.queue_redraw()
	queue_redraw()


# The hydrant's jet is running (for the host's push and the drawn stream).
func jet_active() -> bool:
	return kind == "hydrant" and not intact and fx_timer > 0.0


func jet_dir() -> int:
	return _jet_dir


func done() -> bool:
	return not intact and sprite.modulate.a <= 0.0


func _draw() -> void:
	if intact:
		draw_colored_polygon(PackedVector2Array([
			Vector2(-24, 3), Vector2(24, 3), Vector2(18, -3), Vector2(-18, -3)
		]), Color(0.02, 0.02, 0.06, 0.52))


# A live crackle over an intact fusebox hints that it's worth hitting.
class _PropFxOverlay extends Node2D:
	var owner_prop = null

	func _draw() -> void:
		if owner_prop != null and owner_prop.kind == "hydrant" and owner_prop.jet_active():
			_draw_jet_strip()
			return
		if owner_prop == null or owner_prop.kind != "fusebox" or not owner_prop.intact:
			return
		var clock: float = owner_prop.clock
		if fmod(clock * 1.6, 1.0) >= 0.45:
			return
		var arc_tex: Texture2D = owner_prop.GOLD_ARCS_TEX
		var cell := Vector2(arc_tex.get_width() / 4.0, arc_tex.get_height())
		var f := int(clock * 20.0) % 4
		var h: float = owner_prop.intact_height()
		draw_texture_rect_region(arc_tex, Rect2(-22, -h - 4, 44, 44), Rect2(Vector2(f * cell.x, 0.0), cell), Color(1.0, 0.96, 0.65, 0.9))

	func _draw_jet_strip() -> void:
		var p = owner_prop
		if not p._jet_checked:
			p._jet_checked = true
			p._jet_tex = load(p.JET_TEX_PATH) if ResourceLoader.exists(p.JET_TEX_PATH) else null
		var tex: Texture2D = p._jet_tex
		if tex == null:
			return
		var cw := float(tex.get_width()) / float(p.JET_FRAMES)
		var ch := float(tex.get_height())
		var f: int = int(p.break_t * 12.0) % int(p.JET_FRAMES)
		var dir: float = float(p.jet_dir())
		draw_set_transform(Vector2(0, -30), 0.0, Vector2(dir, 1.0))
		draw_texture_rect_region(tex, Rect2(Vector2(0, -ch * 0.5), Vector2(cw, ch)), Rect2(Vector2(f * cw, 0), Vector2(cw, ch)))
		draw_set_transform(Vector2.ZERO)