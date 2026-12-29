extends RefCounted
# Carries choices from the menus into the game scene.
static var chosen_hero := ""
# Arcade attract loop (intro -> title -> demo -> intro): the demo is a bot
# playing the real game; it never saves anything.
static var attract := false
static var intro_seen := false
static var hero_before_demo := ""
# Player settings saved between runs (user://settings.cfg).
# Reduced flash: LAST CALL holds steady (no flicker, shake or pulse) and
# full-screen white flashes are toned down.
const SETTINGS_PATH := "user://settings.cfg"
static var reduced_flash := false
# Sound: Music and SFX buses under Master, 0..1 each (0 mutes the bus).
const MUSIC_BUS := "Music"
const SFX_BUS := "SFX"
static var music_volume := 0.8
static var sfx_volume := 1.0
static var _settings_loaded := false


static func load_settings() -> void:
	_settings_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		reduced_flash = bool(cfg.get_value("display", "reduced_flash", false))
		music_volume = clampf(float(cfg.get_value("audio", "music", 0.8)), 0.0, 1.0)
		sfx_volume = clampf(float(cfg.get_value("audio", "sfx", 1.0)), 0.0, 1.0)
	apply_audio()


static func ensure_settings() -> void:
	if not _settings_loaded:
		load_settings()
	else:
		apply_audio()


# Makes sure the Music and SFX buses exist (they route into Master) and sets
# their volume from the sliders. Volume isn't linear, hence linear_to_db.
static func apply_audio() -> void:
	for bus_name in [MUSIC_BUS, SFX_BUS]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus_name)
			AudioServer.set_bus_send(i, "Master")
	_set_bus(MUSIC_BUS, music_volume)
	_set_bus(SFX_BUS, sfx_volume)


static func _set_bus(bus_name: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus_name)
	AudioServer.set_bus_mute(i, v <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("display", "reduced_flash", reduced_flash)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.save(SETTINGS_PATH)
