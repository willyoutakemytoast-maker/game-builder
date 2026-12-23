extends RefCounted
# The supplied SpriteFrames owns the timing. Keep combat on the same clock
# as the atlas, including when a slow update crosses multiple poses.
signal contact(stage: int)
const CLIP := preload("res://SilverCombo/Combo.tres")
const SHEET := preload("res://SilverCombo/Combo.png")
const CONTACTS := [5, 12, 20] # zero-based: throw, slash, slam
const LINK_WINDOW := 0.25
# The combo plays 10% faster than the authored SpriteFrames timing.
const COMBO_SPEED := 1.10
var frame := -1
var next_start := 0
var remaining := 0.0
var queued := 0
var hold_chains := false   # demo.COMBO_HOLD_CHAINS: true lets a held button chain the combo (old feel)
var was_down := false

func cancel() -> void:
	frame = -1
	next_start = 0
	remaining = 0.0
	queued = 0
	pass  # keep was_down: a button still held after a cancel is not a new press

func frame_seconds() -> float:
	return CLIP.get_frame_duration(&"combo", frame) / CLIP.get_animation_speed(&"combo") / COMBO_SPEED

func advance(dt: float, down: bool, taps: int) -> void:
	# A held button counts as one press; the next hit needs a new press.
	if down and not was_down:
		taps = maxi(taps, 1)
	was_down = down
	queued = mini(queued + taps, 3)
	remaining -= dt
	if frame < 0:
		if remaining <= 0.0:
			next_start = 0
		if queued == 0 and not (hold_chains and down):   # each hit needs its own press unless hold_chains
			return
		frame = next_start
		queued = maxi(0, queued - 1)
		remaining = frame_seconds()
		return

	while remaining <= 0.000001:
		frame += 1
		if frame in [8, 15, 24]:
			next_start = frame % 24
			if queued == 0 and not (hold_chains and down):   # each hit needs its own press unless hold_chains
				frame = -1
				remaining += LINK_WINDOW
				return
			queued = maxi(0, queued - 1)
			frame = next_start
		remaining += frame_seconds()
		var stage := CONTACTS.find(frame)
		if stage >= 0:
			contact.emit(stage)
