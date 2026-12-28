extends RefCounted
# Playable character registry for Zone 1.
# Keeps Enter2Credits as the default (index 0) and registers Mags Noctis, Comet Eclipse, Bowman, and E-Va alongside.

const ENTER2CREDITS_ID := "enter2credits"
const MAGS_NOCTIS_ID := "mags_noctis"
const COMET_ECLIPSE_ID := "comet_eclipse"
const BOWMAN_ID := "bowman"
const EVA_ID := "e_va"
const DARK_KYUBI_ID := "dark_kyubi"

const ENTER2CREDITS_PORTRAIT := preload("res://street/panda_throw.png")
const MAGS_PORTRAIT := preload("res://Mags/Mags-Combo.png")
const COMET_PORTRAIT := preload("res://Comet/Comet-Combo.png")
const BOWMAN_PORTRAIT := preload("res://Bowman/Bowman-Combo.png")
const EVA_PORTRAIT := preload("res://EVa/EVa-Combo.png")
const KYUBI_PORTRAIT := preload("res://Kyubi/Kyubi-Combo.png")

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
		"portrait_low": "res://hud/last_call/portraits/enter2credits_portrait_low.png",   # LAST CALL worn-out (Kane), same size as portrait_region
		"portrait_region": Rect2(115, 2, 36, 36),
	},
	{
		"id": MAGS_NOCTIS_ID,
		"name": "Mags Noctis",
		"hud_name": "MAGS NOCTIS",
		"weapon": "KATANA",
		"style": "Fast sword combo & BONK Rain",
		"reach": 90.0,
		"standing_height": 108,
		"has_bonk": true,
		"portrait_texture": MAGS_PORTRAIT,
		"portrait_low": "res://hud/last_call/portraits/mags_portrait_low.png",   # LAST CALL worn-out (Kane), same size as portrait_region
		"portrait_region": Rect2(138, 70, 38, 38),
	},
	{
		"id": COMET_ECLIPSE_ID,
		"name": "Comet Eclipse",
		"hud_name": "COMET ECLIPSE",
		"weapon": "BRAWLER",
		"style": "4-arm brawler & Eclipse Beast",
		"reach": 110.0,
		"standing_height": 108,
		"has_bonk": true,
		"portrait_texture": COMET_PORTRAIT,
		"portrait_low": "res://hud/last_call/portraits/comet_portrait_low.png",   # LAST CALL worn-out (Kane), same size as portrait_region
		"portrait_region": Rect2(146, 68, 38, 38),
	},
	{
		"id": BOWMAN_ID,
		"name": "Bowman",
		"hud_name": "BOWMAN",
		"weapon": "FEATHER DAGGERS",
		"style": "Wing daggers & Holy Light",
		"reach": 420.0,
		"standing_height": 108,
		"has_bonk": true,
		"portrait_texture": BOWMAN_PORTRAIT,
		"portrait_low": "res://hud/last_call/portraits/bowman_portrait_low.png",   # LAST CALL worn-out (Kane), same size as portrait_region
		"portrait_region": Rect2(150, 72, 42, 42),
	},
	{
		"id": EVA_ID,
		"name": "E-Va",
		"hud_name": "E-VA",
		"weapon": "NEON GREEN WHIP",
		"style": "Neon whip & Null Rift",
		"reach": 134.0,
		"standing_height": 95,
		"has_bonk": true,
		"portrait_texture": EVA_PORTRAIT,
		"portrait_low": "res://hud/last_call/portraits/eva_portrait_low.png",   # LAST CALL worn-out (Kane), same size as portrait_region
		"portrait_region": Rect2(142, 83, 40, 40),
	},
	{
		"id": DARK_KYUBI_ID,
		"name": "Dark Kyubi",
		"hud_name": "DARK KYUBI",
		"weapon": "SHADOW BEASTS",
		"style": "Shadow beasts & Lisandro Legion",
		"reach": 156.0,
		"standing_height": 104,
		"has_bonk": true,
		"portrait_texture": KYUBI_PORTRAIT,
		"portrait_low": "res://hud/last_call/portraits/kyubi_portrait_low.png",   # LAST CALL worn-out (Kane), same size as portrait_region
		"portrait_region": Rect2(108, 72, 40, 40),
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
