extends SceneTree
# Arcade classics polish part 1: hit sounds, white hit flash, defeat blink.
const Juice := preload("res://fx/juice.gd")
const Sfx := preload("res://fx/sfx.gd")
const Flash := preload("res://fx/hit_flash.gd")
var g; var n := 0; var fails := 0; var e; var alphas := []

func _initialize():
	g = load("res://demo.tscn").instantiate(); root.add_child(g)

func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1; print("FAIL ", msg)

func _process(_d):
	n += 1
	if n == 5:
		g.debug_goto(1, 1); g.god_mode = true
		for x in g.enemies.duplicate(): g.hit_enemy(x, 99)
		g.enemies.clear(); g.wave_active = false
		check(is_instance_valid(g.sfx), "sfx player exists")
		for clip in Sfx.CLIPS: check(Sfx.CLIPS[clip] != null, "clip %s loads" % clip)
		e = g.spawn_thug(Vector2(g.feet.x + 60, g.feet.y), 0, 5, false, "right", "knife")
		e.set_meta("entered", true)
		# Wall impact: a launch clamped at the edge reports once.
		var w = g.spawn_thug(Vector2(g.feet.x - 80, g.feet.y), 0, 5, false, "left", "bottle")
		var hits := [0]
		w.reaction.wall_hit.connect(func(_side): hits[0] += 1)
		w.reaction.launch_start_x = w.position.x
		w.reaction._wall_hit_sent = false
		w.reaction.launch_dir = -1
		var wall := Vector2(w.position.x - 10.0, 1e9)
		for t in [0.2, 0.3, 0.4, 0.5]:
			w.reaction._sample_launch(t, wall, true)
		check(hits[0] == 1, "wall impact reported once (%d)" % hits[0])
		check(w.position.x >= wall.x, "clamped at the wall")
		g.enemies.erase(w); w.queue_free()
	if n == 20:
		# Drawn hit flash: a strip of square cells plays when the sheet exists.
		var img := Image.create(48 * 4, 48, false, Image.FORMAT_RGBA8); img.fill(Color.WHITE)
		g.fx._hit_sheets["hit_light"] = ImageTexture.create_from_image(img)
		var hits_before: int = g.fx.drawn_hits
		var before: int = g.sfx.plays
		g.hit_enemy(e, 1)
		check(g.sfx.plays == before + 1, "a hit plays one sound (%d -> %d)" % [before, g.sfx.plays])
		check(g.fx.drawn_hits == hits_before + 1, "a drawn hit flash plays when its sheet exists")
		check(g.fx.hit_flash(Vector2.ZERO, "hit_nonexistent") == false, "a missing sheet draws nothing")
		for k in ["hit_light", "hit_heavy", "hit_finisher", "hit_block", "hit_fire", "hit_ice", "hit_shock"]:
			check(ResourceLoader.exists("res://fx/hits/%s.png" % k), "Kane's %s is installed" % k)
		var d0: int = g.fx.drawn_hits
		e.apply_freeze("test", 0.3)
		check(g.fx.drawn_hits == d0 + 1, "freezing an enemy plays the ice flash")
		var f = e.get_node_or_null("HitFlash")
		check(f != null and f.visible, "hit flash shows on the enemy")
		if f != null:
			check(f.texture == e.texture and f.frame == e.frame, "flash copies the enemy frame")
			check(f.material is ShaderMaterial, "flash uses its own shader")
	if n == 40:
		var f = e.get_node_or_null("HitFlash")
		check(f != null and not f.visible, "flash is gone after a few frames")
		# Switches off: silent, no flash.
		Sfx.sound_on = false; Flash.flash_on = false
		var before: int = g.sfx.plays
		e.set_meta("fx_spark_ms", -100000)
		g.hit_enemy(e, 1)
		check(g.sfx.plays == before, "sound_on=false is silent")
		check(not e.get_node("HitFlash").visible, "flash_on=false shows no flash")
		Sfx.sound_on = true; Flash.flash_on = true
		g.play_sfx("break"); check(g.sfx.last_clip == "break", "prop break clip")
		e.set_meta("fx_spark_ms", -100000)
		g.hit_enemy(e, 99)        # kill: finisher sound, then the defeat blink
		check(g.sfx.last_clip == "hit_finisher", "a kill plays the finisher (%s)" % g.sfx.last_clip)
	if n > 40 and n < 400 and is_instance_valid(e):
		alphas.append(snappedf(e.modulate.a, 0.01))
	if n == 400 or (n > 40 and not is_instance_valid(e) and alphas.size() > 0):
		var zeros := alphas.count(0.0); var ones := alphas.count(1.0)
		var flips := 0
		for i in range(1, alphas.size()):
			if alphas[i] != alphas[i - 1]: flips += 1
		check(Juice.defeat_blink_on, "blink switch on by default")
		check(zeros > 0 and flips >= 4, "defeated enemy blinks (flips %d, zeros %d, ones %d)" % [flips, zeros, ones])
		# Milk splats: with a sheet, 5-7 splats pop in, hold, then clear.
		var st = g.level2_street
		var img := Image.create(320 * 4, 256 * 6, false, Image.FORMAT_RGBA8); img.fill(Color.WHITE)
		st.milk_tex = ImageTexture.create_from_image(img)
		st.blind(Vector2(500, 450))
		check(st.milk_splats.size() >= 5 and st.milk_splats.size() <= 7, "milk splats placed (%d)" % st.milk_splats.size())
		for i in 200: st.step_butter(1.0 / 60.0, false, Vector2(500, 450), 1)
		check(st.milk_splats.is_empty(), "milk splats clear after hold + drip")
		st.milk_tex = null
		print("arcade_polish_check: fails=%d" % fails)
		quit(1 if fails > 0 else 0)
	return false
