extends SceneTree
# Rosa Hellfire Rose upgrade: tall summon fire, hellfire rose, spiral witchfire
# and ignition burst follow Kane's cue map without changing the cast or burn.

var failures := 0

func _initialize() -> void:
	call_deferred("verify")

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", label)

func verify() -> void:
	var d = load("res://demo.tscn").instantiate()
	root.add_child(d)
	await process_frame
	var s = d.support
	expect(s.tall.texture.get_size() == Vector2(720, 1024) and s.tall.hframes == 3 and s.tall.vframes == 2, "tall fire is Kane's 3x2 sheet of 240x512")
	expect(s.flower.texture.get_size() == Vector2(896, 448) and s.flower.hframes == 4 and s.flower.vframes == 2, "hellfire rose is Kane's 4x2 sheet of 224x224")
	expect(s.tall.show_behind_parent and s.flower.show_behind_parent, "tall fire and rose draw behind Rosa and her circles")
	expect(s.flower.position == Vector2(80, -82), "rose centered on the hand circle offset (80,-82)")

	for lane_y in [380.0, 440.0, 500.0]:
		d.reset_wave()
		d.spawn_support_drop(d.feet, s)
		d.step_support_drops(1.0)
		s.advance(1.0, false)
		s.advance(0.01, false)
		d.feet = Vector2(360, lane_y)
		d.refresh()
		var seen_tall := {}
		var tall_open_frames := []
		var tall_exit_frames := []
		var flower_frames := {}
		var flower_at_ignition := -1
		var burst_at_ignition := false
		var tall_top_min := 9999.0
		var prev_cast := -1.0
		for i in 240:
			s.advance(1.0 / 60.0, i == 0)
			var c: float = s.cast
			if c >= 0:
				if s.tall.visible:
					var xf: Transform2D = s.get_viewport().get_canvas_transform() * s.tall.get_global_transform()
					tall_top_min = minf(tall_top_min, (xf * Vector2(0, -496)).y)   # tallest tip, local to the pivot
					if c < 1.0:
						if not tall_open_frames.has(s.tall.frame):
							tall_open_frames.append(s.tall.frame)
					else:
						if not tall_exit_frames.has(s.tall.frame):
							tall_exit_frames.append(s.tall.frame)
					expect(c >= 0.25 and (c < 1.0 or c >= 2.5), "tall fire only in its open and exit windows (t=%.3f)" % c)
				if s.flower.visible:
					flower_frames[s.flower.frame] = true
					expect(c >= 1.675 and c < 2.075, "rose only t1.675-2.075 (t=%.3f)" % c)
				if prev_cast < s.IGNITION and c >= s.IGNITION:
					flower_at_ignition = s.flower.frame
					burst_at_ignition = s.bursts.size() >= 1
				prev_cast = c
			d.fight(1.0 / 60.0, false)
		expect(tall_open_frames == [0, 1, 2, 3, 4, 5], "tall fire opens F1-6 in order, lane %d: %s" % [lane_y, tall_open_frames])
		expect(tall_exit_frames == [0, 1, 2, 3, 4, 5], "tall fire exits F1-6 in order, lane %d: %s" % [lane_y, tall_exit_frames])
		expect(flower_frames.size() == 8, "rose plays all 8 frames, lane %d" % lane_y)
		expect(flower_at_ignition == 4, "rose is on F5 at ignition, lane %d (got F%d)" % [lane_y, flower_at_ignition + 1])
		expect(burst_at_ignition, "ignition burst starts at ignition, lane %d" % lane_y)
		expect(tall_top_min >= 51.5, "tall fire tips stay below y 52, lane %d (top %.1f)" % [lane_y, tall_top_min])
		expect(is_equal_approx(s.tall.scale.x, s.tall.scale.y) and s.tall.scale.x <= 1.0 / maxf(0.001, s.rose.get_global_transform().get_scale().y) + 0.001, "tall fire scale uniform and never above native, lane %d" % lane_y)
		expect(not s.rose.visible and not s.tall.visible and not s.flower.visible, "summon layers gone after the cast, lane %d" % lane_y)

	# Spiral witchfire and burst on a plain target, and cleanup
	var e := Sprite2D.new()
	d.add_child(e)
	e.set_meta("life", 100)
	e.set_meta("max_hp", 100)
	e.set_meta("rank", "miniboss")   # capped rank: no burn reaction on a plain sprite
	s.ignite(e)
	var fx = e.get_meta("fire")
	expect(fx is Sprite2D and fx.texture.get_size() == Vector2(896, 144) and fx.hframes == 8 and fx.show_behind_parent, "spiral back half behind the target")
	var front = fx.get_meta("front")
	expect(front.texture.get_size() == Vector2(896, 144) and front.z_index == 1 and front.offset == Vector2(-56, -140), "spiral front half in front, pivot 56,140 on the feet")
	var b0: int = s.bursts.size()
	expect(b0 >= 1 and s.bursts[-1]["frames"].size() == 6 and is_equal_approx(s.bursts[-1]["fps"], 18.0), "ignition burst 6 frames at 18 fps")
	var burst = s.bursts[-1]
	expect(burst["rear"].scale == Vector2.ONE * 0.74 and burst["rear"].offset == Vector2(-80, -188), "burst at 0.74, pivot 80,188")
	s.tick(e, 0.5)
	expect(fx.frame == int(0.5 * 13) % 8 and front.frame == fx.frame, "spiral front and back share the 13 fps loop")
	var life_before: int = e.get_meta("life")
	s.tick(e, 0.3)   # crosses the first 0.75 tick
	expect(e.get_meta("life") == life_before - 3, "miniboss burn tick damage unchanged (15 cap / 5)")
	expect(s.bursts.size() >= 1 and s.bursts[-1]["frames"] == [1, 2, 3, 4], "tick echo plays burst frames 2-5")
	for _i in 30:
		s._step_bursts(1.0 / 60.0)
	expect(s.bursts.is_empty(), "bursts clean up after 0.333 s")
	s.extinguish(e)
	await process_frame
	expect(not is_instance_valid(fx) or fx.is_queued_for_deletion(), "extinguish removes the spiral")
	e.queue_free()

	print("rosa_upgrade_check: ", "PASS" if failures == 0 else "%d failures" % failures)
	quit(1 if failures else 0)
