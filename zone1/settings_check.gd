extends SceneTree
# Release basics (Mark, 2026-12-29): Music and SFX volume buses with saved
# sliders, every sound routed to one of them, and Godot's license shown in
# the game (OPTIONS > LICENSES), as the MIT license requires.

var failures := 0
const GS := preload("res://game_state.gd")


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("settings_check: " + label)
		print("FAIL: " + label)


func _run() -> void:
	GS.ensure_settings()
	var was_m: float = GS.music_volume
	var was_s: float = GS.sfx_volume
	var mi := AudioServer.get_bus_index("Music")
	var si := AudioServer.get_bus_index("SFX")
	expect(mi > 0 and si > 0, "Music and SFX buses exist")
	expect(AudioServer.get_bus_send(mi) == "Master" and AudioServer.get_bus_send(si) == "Master", "both buses feed Master")

	var menu = load("res://menu/menu.gd").new()
	expect(menu.menu_items.has("OPTIONS"), "the title menu has OPTIONS")
	for item in ["FLASH", "MUSIC", "SFX", "LICENSES", "BACK"]:
		expect(menu.options_items.has(item), "OPTIONS has %s" % item)
	GS.music_volume = 1.0
	menu.change_volume("MUSIC", -0.5)
	expect(is_equal_approx(GS.music_volume, 0.5), "left lowers music by steps (%.2f)" % GS.music_volume)
	expect(absf(AudioServer.get_bus_volume_db(mi) - linear_to_db(0.5)) < 0.05, "the Music bus follows the slider in dB")
	expect(menu.item_label("MUSIC") == "MUSIC: 50%", "the row shows the percentage (%s)" % menu.item_label("MUSIC"))
	menu.change_volume("SFX", -2.0)
	expect(GS.sfx_volume == 0.0 and AudioServer.is_bus_mute(si), "SFX at 0% mutes the bus")
	menu.change_volume("SFX", 5.0)
	expect(GS.sfx_volume == 1.0 and not AudioServer.is_bus_mute(si), "and caps at 100%")
	# Saved and loaded back.
	GS.music_volume = 0.3
	GS.save_settings()
	GS.music_volume = 0.9
	GS.load_settings()
	expect(is_equal_approx(GS.music_volume, 0.3), "volume is saved between runs")

	# Godot license in the game.
	var lines: PackedStringArray = menu.license_lines()
	var all := "\n".join(lines)
	expect(all.contains("Permission is hereby granted"), "the Godot MIT license text is shown")
	expect(all.contains("This game uses Godot Engine"), "with the line saying the game uses Godot")
	expect(all.contains("third-party components"), "and the engine's third-party components")
	var too_long := 0
	for l in lines:
		if l.length() > 100:
			too_long += 1
	expect(too_long == 0, "license lines are wrapped to fit the panel")
	menu.free()

	# Every sound player goes through a volume bus.
	var sfx = preload("res://fx/sfx.gd").new()
	root.add_child(sfx)
	await process_frame
	var routed := true
	for p in sfx.get_children():
		if p is AudioStreamPlayer and p.bus != "SFX":
			routed = false
	expect(routed, "hit sounds play on the SFX bus")
	sfx.queue_free()
	var unrouted := []
	for path in ["res://nachtnova/nova.gd", "res://reaper/requiem.gd", "res://mango/legion.gd"]:
		var src := FileAccess.get_file_as_string(path)
		if not src.contains("bus") or not src.contains("SFX"):
			unrouted.append(path)
	expect(unrouted.is_empty(), "special-move sounds use the SFX bus %s" % str(unrouted))
	expect(FileAccess.get_file_as_string("res://bonus/beat_bonus.gd").contains('music.bus = "Music"'), "Drop the Beat's music uses the Music bus")

	GS.music_volume = was_m
	GS.sfx_volume = was_s
	GS.save_settings()
	print("settings_check: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)
