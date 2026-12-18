extends RefCounted
# Playable character registry for Zone 1.
# Keeps Enter2Credits as the default (index 0) and registers Mags Noctis and Comet Eclipse alongside.

const ENTER2CREDITS_ID := "enter2credits"
const MAGS_NOCTIS_ID := "mags_noctis"
const COMET_ECLIPSE_ID := "comet_eclipse"

const ENTER2CREDITS_PORTRAIT := preload("res://street/panda_throw.png")
const MAGS_PORTRAIT := preload("res://Mags/Mags-Combo.png")
const COMET_PORTRAIT := preload("res://Comet/Comet-Combo.png")

const ROSTER := [
	{
		"id": ENTER2CREDITS_ID,
		"name": "Enter2Credits",
		"hud_name": "ENTER2CREDITS",
		"weapon": "YO-YO",
		"style": "Mid-range yo-yo combo & BONK",
		"reach": 150.0,
		"has_bonk": true,
		"portrait_texture": ENTER2CREDITS_PORTRAIT,
		"portrait_region": Rect2(115, 2, 36, 36),
	},
	{
		"id": MAGS_NOCTIS_ID,
		"name": "Mags Noctis",
		"hud_name": "MAGS NOCTIS",
		"weapon": "KATANA",
		"style": "Fast, controlled sword attacks",
		"reach": 90.0,
		"standing_height": 108,
		"has_bonk": false,
		"portrait_texture": MAGS_PORTRAIT,
		"portrait_region": Rect2(138, 70, 38, 38),
	},
	{
		"id": COMET_ECLIPSE_ID,
		"name": "Comet Eclipse",
		"hud_name": "COMET ECLIPSE",
		"weapon": "BRAWLER",
		"style": "4-arm back strikes & fist uppercut",
		"reach": 84.0,
		"standing_height": 108,
		"has_bonk": false,
		"portrait_texture": COMET_PORTRAIT,
		"portrait_region": Rect2(146, 68, 38, 38),
	},
]

static func all() -> Array:
	return ROSTER

static func ids() -> Array[String]:
	var out: Array[String] = []
	for entry in ROSTER:
		out.append(entry["id"])
	return out

static func count() -> int:
	return ROSTER.size()

static func get_by_id(character_id: String) -> Dictionary:
	for entry in ROSTER:
		if entry["id"] == character_id:
			return entry
	return ROSTER[0]

static func get_by_index(index: int) -> Dictionary:
	return ROSTER[posmod(index, ROSTER.size())]

static func index_of(character_id: String) -> int:
	for i in ROSTER.size():
		if ROSTER[i]["id"] == character_id:
			return i
	return 0

static func is_registered(character_id: String) -> bool:
	for entry in ROSTER:
		if entry["id"] == character_id:
			return true
	return false
