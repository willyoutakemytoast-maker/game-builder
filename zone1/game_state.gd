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
static var _settings_loaded := false


static func load_settings() -> void:
	_settings_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		reduced_flash = bool(cfg.get_value("display", "reduced_flash", false))


static func ensure_settings() -> void:
	if not _settings_loaded:
		load_settings()


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("display", "reduced_flash", reduced_flash)
	cfg.save(SETTINGS_PATH)
