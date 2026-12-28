class_name EnemyArchetypes
extends RefCounted
# Reusable multi-zone registry for core street enemy archetypes:
#   - "speed":    Cyan-mohawk rushdown flanker (fast 1.5x sprint, 2 HP, quick jab, light launch)
#   - "standard": Orange-mohawk balanced brawler (1.0x speed, 3 HP, classic Zone 1 baseline)
#   - "heavy":    Red-bandana heavyweight bruiser (0.72x march, 6 HP, heavy +1 dmg haymaker, poise)
#
# Full 7-sheet reaction parity per archetype:
#   res://enemies/<id>/walk.png       (448x208, 4x2, 112x104, offset (0,-50))
#   res://enemies/<id>/punch.png      (448x208, 4x2, 112x104, offset (0,-50))
#   res://enemies/<id>/hurt.png       (512x104, 4x1, 128x104, offset (0,-50))
#   res://enemies/<id>/lean.png       (256x128, 2x1, 128x128, offset (0,-64))
#   res://enemies/<id>/launch.png     (384x256, 3x2, 128x128, offset (0,-64))
#   res://enemies/<id>/reactions.png  (640x128, 4x1, 160x128, offset (0,-54))
#   res://enemies/<id>/rift_reach.png (384x288, 3x2, 128x144, offset (0,-72))
#
# Any sheet present on disk is loaded automatically; missing sheets cleanly fall back
# to the Standard Thug 7-sheet set with the archetype's palette shader so all reactions
# work identically in Zone 1 and every future zone.

const STANDARD_ID := "standard"
const SPEED_ID := "speed"
const HEAVY_ID := "heavy"

const ReactionProfileScript := preload("res://reactions/enemy_reaction_profile.gd")
const PALETTE_SHADER := preload("res://enemies/enemy_palette.gdshader")

const STD_WALK := preload("res://street/thug_walk.png")
const STD_PUNCH := preload("res://street/thug_punch.png")
const STD_HURT := preload("res://street/thug_hurt.png")
const STD_LEAN := preload("res://reactions/Thug-Lean.png")
const STD_LAUNCH := preload("res://reactions/Thug-Launch.png")
const STD_REACTIONS := preload("res://reactions/Thug-Reactions.png")
const STD_RIFT_REACH := preload("res://reactions/Thug-Rift-Reach.png")

# Sheet layouts. Classic thugs: 112x104 walk/punch cells (feet at y=102).
# Rivals (Rivals-Reactions kit): 160x128 walk (4x2) and attack (4x1) cells,
# foot pivot (80,125); hurt reuses their reactions strip (recoil, doubled
# over), foot pivot (80,118). Lean / launch / reactions / rift reach match.
const CLASSIC_LAYOUT := {
	"walk": [4, 2, Vector2(0, -50)], "punch": [4, 2, Vector2(0, -50)], "punch_frames": 8, "impact": 4,
	"hurt": [4, 1, Vector2(0, -50)], "base_offset": Vector2(0, -50),
}
const RIVAL_LAYOUT := {
	"walk": [4, 2, Vector2(0, -61)], "punch": [4, 1, Vector2(0, -61)], "punch_frames": 4, "impact": 2,
	"hurt": [4, 1, Vector2(0, -54)], "base_offset": Vector2(0, -61),
}
const RIVAL_IDS := ["knife", "blocker", "acrobat", "charger", "bottle",
	"red_snapper", "blue_shell", "sand_creeper", "coconut", "fiddler", "ghost",
	"lemon_head", "punk", "zester", "pucker", "rolling", "squeeze", "drop",
	"stick", "toast", "spreader", "whip", "belle", "bruiser", "croissant",
	"snap", "feedback", "dead_air", "big_rig", "cut",
	"pearl", "pip", "collector", "lockjaw", "brimstone", "overbaked"]
# Level 5 (Butter kit): seven dairy enemies, same 192 x 160 cells and layout
# as the citrus ones (tools/convert_kit_enemies.py). Attacks: enemies/rival.gd.
const BUTTER_IDS := ["stick", "toast", "spreader", "whip", "belle", "bruiser", "croissant"]
const TMN_IDS := ["snap", "feedback", "dead_air", "big_rig", "cut"]
const BONE_IDS := ["pearl", "pip", "collector", "lockjaw", "brimstone"]
const BOSS_ADD_IDS := ["overbaked"]
# Level 4 (Lemon kit): seven citrus enemies, 192 x 160 cells with the foot at
# (96,144); converted by tools/convert_kit_enemies.py, so they keep their
# width and use CITRUS_LAYOUT. Attacks: enemies/rival.gd.
const CITRUS_IDS := ["lemon_head", "punk", "zester", "pucker", "rolling", "squeeze", "drop"]
const CITRUS_LAYOUT := {
	"walk": [4, 2, Vector2(0, -64)], "punch": [4, 1, Vector2(0, -64)], "punch_frames": 4, "impact": 2,
	"hurt": [4, 1, Vector2(0, -54)], "base_offset": Vector2(0, -64),
}


# Enemies from the level kits (crabs, citrus): their own burn / Rosa fire /
# freeze strips instead of the human 24-frame burn.
static func is_kit_enemy(archetype_id: String) -> bool:
	var key := archetype_id.strip_edges().to_lower()
	return is_crab(key) or CITRUS_IDS.has(key) or BUTTER_IDS.has(key) or TMN_IDS.has(key) or BONE_IDS.has(key) or BOSS_ADD_IDS.has(key)
# Level 3 (Crimson Coast kit): six crabs. Their sheets are converted from the
# kit's 160x112 cells into this game's set (kit_scripts/convert_crabs.py), so
# they use RIVAL_LAYOUT like the other rivals. Attacks: enemies/rival.gd.
const CRAB_IDS := ["red_snapper", "blue_shell", "sand_creeper", "coconut", "fiddler", "ghost"]


static func is_crab(archetype_id: String) -> bool:
	return CRAB_IDS.has(archetype_id.strip_edges().to_lower())


static func _crab(id: String, name: String, hp: int, speed: float, tough: bool, shadow: Vector2, lay: Dictionary = RIVAL_LAYOUT) -> Dictionary:
	return {
		"id": id, "display_name": name, "rival": id, "base_hp": hp,
		"walk_speed": speed, "punch_frame": 0.075, "attack_period": 0.90,
		"reach": 60.0, "engage_dist": 52.0, "damage_bonus": 0,
		"knockback_mult": 0.8 if tough else 1.1, "visual_scale": Vector2(1.0, 1.0),
		"flank_aggression": false, "heavy_windup_flash": false, "heavy_armor_windup": false,
		"kick_reach": 0.0, "kick_engage_dist": 0.0, "kick_lunge": 0.0, "kick_push_player": 0.0,
		"punch_push_player": 0.0, "punch_shake": 0.0, "is_tough": tough, "palette_mode": 0,
		"launch_peak": 58.0 if tough else 76.0, "launch_distance": 80.0 if tough else 100.0,
		"launch_duration": 0.62, "lean_duration": 0.26, "shadow_radius": shadow,
		"layout": lay, "crab": true,
	}

const SPECS := {
	STANDARD_ID: {
		"id": STANDARD_ID,
		"display_name": "Standard Thug",
		"base_hp": 3,
		"walk_speed": 94.0,
		"punch_frame": 0.075,
		"attack_period": 0.90,
		"reach": 66.0,
		"engage_dist": 58.0,
		"damage_bonus": 0,
		"knockback_mult": 1.0,
		"visual_scale": Vector2(1.0, 1.0),
		"flank_aggression": false,
		"heavy_windup_flash": false,
		"heavy_armor_windup": false,
		"kick_reach": 0.0,
		"kick_engage_dist": 0.0,
		"kick_lunge": 0.0,
		"kick_push_player": 0.0,
		"punch_push_player": 0.0,
		"punch_shake": 0.0,
		"is_tough": false,
		"palette_mode": 0,
		"launch_peak": 85.0,
		"launch_distance": 104.0,
		"launch_duration": 0.68,
		"lean_duration": 0.30,
		"shadow_radius": Vector2(28.0, 5.0),
	},
	SPEED_ID: {
		"id": SPEED_ID,
		"display_name": "Speed Thug",
		"base_hp": 2,
		"walk_speed": 156.0,
		"punch_frame": 0.046,
		"attack_period": 0.45,
		"reach": 62.0,
		"engage_dist": 58.0,
		"damage_bonus": 0,
		"knockback_mult": 1.15,
		"visual_scale": Vector2(0.92, 0.94),
		"flank_aggression": true,
		"heavy_windup_flash": false,
		"heavy_armor_windup": false,
		"kick_reach": 78.0,
		"kick_engage_dist": 74.0,
		"kick_lunge": 14.0,
		"kick_push_player": 28.0,
		"punch_push_player": 0.0,
		"punch_shake": 0.0,
		"is_tough": false,
		"palette_mode": 1,
		"launch_peak": 96.0,
		"launch_distance": 122.0,
		"launch_duration": 0.72,
		"lean_duration": 0.28,
		"shadow_radius": Vector2(24.0, 4.5),
	},
	HEAVY_ID: {
		"id": HEAVY_ID,
		"display_name": "Heavy Thug",
		"base_hp": 6,
		"walk_speed": 82.0,
		"punch_frame": 0.092,
		"attack_period": 0.95,
		"reach": 82.0,
		"engage_dist": 74.0,
		"damage_bonus": 1,
		"knockback_mult": 0.50,
		"visual_scale": Vector2(1.22, 1.18),
		"flank_aggression": false,
		"heavy_windup_flash": true,
		"heavy_armor_windup": true,
		"kick_reach": 0.0,
		"kick_engage_dist": 0.0,
		"kick_lunge": 0.0,
		"kick_push_player": 0.0,
		"punch_push_player": 42.0,
		"punch_shake": 0.14,
		"is_tough": true,
		"palette_mode": 2,
		"launch_peak": 58.0,
		"launch_distance": 60.0,
		"launch_duration": 0.58,
		"lean_duration": 0.22,
		"shadow_radius": Vector2(36.0, 6.5),
	},
	"knife": {
		"id": "knife",
		"display_name": "Knife Thrower",
		"rival": "knife",
		"base_hp": 3,
		"walk_speed": 104.0,
		"punch_frame": 0.075,
		"attack_period": 0.90,
		"reach": 66.0,
		"engage_dist": 58.0,
		"damage_bonus": 0,
		"knockback_mult": 1.05,
		"visual_scale": Vector2(1.0, 1.0),
		"flank_aggression": false,
		"heavy_windup_flash": false,
		"heavy_armor_windup": false,
		"kick_reach": 0.0,
		"kick_engage_dist": 0.0,
		"kick_lunge": 0.0,
		"kick_push_player": 0.0,
		"punch_push_player": 0.0,
		"punch_shake": 0.0,
		"is_tough": false,
		"palette_mode": 0,
		"launch_peak": 90.0,
		"launch_distance": 110.0,
		"launch_duration": 0.68,
		"lean_duration": 0.3,
		"shadow_radius": Vector2(26.0, 5.0),
		"layout": RIVAL_LAYOUT,
	},
	"blocker": {
		"id": "blocker",
		"display_name": "Blocker",
		"rival": "blocker",
		"base_hp": 5,
		"walk_speed": 88.0,
		"punch_frame": 0.075,
		"attack_period": 0.90,
		"reach": 66.0,
		"engage_dist": 58.0,
		"damage_bonus": 0,
		"knockback_mult": 0.7,
		"visual_scale": Vector2(1.0, 1.0),
		"flank_aggression": false,
		"heavy_windup_flash": false,
		"heavy_armor_windup": false,
		"kick_reach": 0.0,
		"kick_engage_dist": 0.0,
		"kick_lunge": 0.0,
		"kick_push_player": 0.0,
		"punch_push_player": 0.0,
		"punch_shake": 0.0,
		"is_tough": true,
		"palette_mode": 0,
		"launch_peak": 70.0,
		"launch_distance": 80.0,
		"launch_duration": 0.68,
		"lean_duration": 0.24,
		"shadow_radius": Vector2(32.0, 6.0),
		"layout": RIVAL_LAYOUT,
	},
	"acrobat": {
		"id": "acrobat",
		"display_name": "Acrobat",
		"rival": "acrobat",
		"base_hp": 3,
		"walk_speed": 112.0,
		"punch_frame": 0.075,
		"attack_period": 0.90,
		"reach": 66.0,
		"engage_dist": 58.0,
		"damage_bonus": 0,
		"knockback_mult": 1.15,
		"visual_scale": Vector2(1.0, 1.0),
		"flank_aggression": false,
		"heavy_windup_flash": false,
		"heavy_armor_windup": false,
		"kick_reach": 0.0,
		"kick_engage_dist": 0.0,
		"kick_lunge": 0.0,
		"kick_push_player": 0.0,
		"punch_push_player": 0.0,
		"punch_shake": 0.0,
		"is_tough": false,
		"palette_mode": 0,
		"launch_peak": 98.0,
		"launch_distance": 124.0,
		"launch_duration": 0.68,
		"lean_duration": 0.28,
		"shadow_radius": Vector2(24.0, 4.5),
		"layout": RIVAL_LAYOUT,
	},
	"charger": {
		"id": "charger",
		"display_name": "Charger",
		"rival": "charger",
		"base_hp": 5,
		"walk_speed": 98.0,
		"punch_frame": 0.075,
		"attack_period": 0.90,
		"reach": 66.0,
		"engage_dist": 58.0,
		"damage_bonus": 0,
		"knockback_mult": 0.8,
		"visual_scale": Vector2(1.0, 1.0),
		"flank_aggression": false,
		"heavy_windup_flash": false,
		"heavy_armor_windup": false,
		"kick_reach": 0.0,
		"kick_engage_dist": 0.0,
		"kick_lunge": 0.0,
		"kick_push_player": 0.0,
		"punch_push_player": 0.0,
		"punch_shake": 0.0,
		"is_tough": true,
		"palette_mode": 0,
		"launch_peak": 72.0,
		"launch_distance": 86.0,
		"launch_duration": 0.68,
		"lean_duration": 0.26,
		"shadow_radius": Vector2(30.0, 5.5),
		"layout": RIVAL_LAYOUT,
	},
	"bottle": {
		"id": "bottle",
		"display_name": "Bottle Thrower",
		"rival": "bottle",
		"base_hp": 3,
		"walk_speed": 96.0,
		"punch_frame": 0.075,
		"attack_period": 0.90,
		"reach": 66.0,
		"engage_dist": 58.0,
		"damage_bonus": 0,
		"knockback_mult": 1.0,
		"visual_scale": Vector2(1.0, 1.0),
		"flank_aggression": false,
		"heavy_windup_flash": false,
		"heavy_armor_windup": false,
		"kick_reach": 0.0,
		"kick_engage_dist": 0.0,
		"kick_lunge": 0.0,
		"kick_push_player": 0.0,
		"punch_push_player": 0.0,
		"punch_shake": 0.0,
		"is_tough": false,
		"palette_mode": 0,
		"launch_peak": 88.0,
		"launch_distance": 104.0,
		"launch_duration": 0.68,
		"lean_duration": 0.3,
		"shadow_radius": Vector2(26.0, 5.0),
		"layout": RIVAL_LAYOUT,
	},
}

const CRAB_SPECS := {
	"red_snapper": ["Red Snapper", 2, 104.0, false, Vector2(26.0, 4.5)],
	"blue_shell": ["Blue Shell", 4, 54.0, true, Vector2(34.0, 5.5)],
	"sand_creeper": ["Sand Creeper", 3, 77.0, false, Vector2(28.0, 4.5)],
	"coconut": ["Coconut Crab", 6, 44.0, true, Vector2(40.0, 6.0)],
	"fiddler": ["Fiddler", 5, 69.0, true, Vector2(36.0, 5.5)],
	"ghost": ["Ghost Crab", 2, 95.0, false, Vector2(28.0, 4.5)],
}

const CITRUS_SPECS := {
	"lemon_head": ["Lemon Head", 2, 111.0, false, Vector2(30.0, 5.0)],
	"punk": ["Sour Punk", 3, 75.0, false, Vector2(28.0, 5.0)],
	"zester": ["The Zester", 4, 77.0, true, Vector2(32.0, 5.5)],
	"pucker": ["Pucker Up", 3, 72.0, false, Vector2(28.0, 5.0)],
	"rolling": ["Rolling Citrus", 5, 89.0, true, Vector2(32.0, 5.5)],
	"squeeze": ["Big Squeeze", 7, 54.0, true, Vector2(44.0, 7.0)],
	"drop": ["Lemon Drop", 2, 125.0, false, Vector2(22.0, 4.0)],
}

const BUTTER_SPECS := {
	"stick": ["Butter Stick", 2, 111.0, false, Vector2(30.0, 5.0)],
	"toast": ["Toast Punk", 3, 75.0, false, Vector2(28.0, 5.0)],
	"spreader": ["The Spreader", 4, 77.0, true, Vector2(32.0, 5.5)],
	"whip": ["Whipped Cream", 3, 72.0, false, Vector2(30.0, 5.0)],
	"belle": ["Hell Belle", 5, 89.0, true, Vector2(46.0, 7.0)],
	"bruiser": ["Churn Bruiser", 7, 54.0, true, Vector2(44.0, 7.0)],
	"croissant": ["Flying Croissant", 2, 125.0, false, Vector2(24.0, 4.0)],
}
# Level 7 (TMN kit): HP and walk speed from the prototype (tour.gd).
const TMN_SPECS := {
	"snap": ["Snap", 3, 107.0, false, Vector2(28.0, 5.0)],
	"feedback": ["Feedback", 4, 96.0, false, Vector2(32.0, 5.0)],
	"dead_air": ["Dead Air", 4, 119.0, false, Vector2(34.0, 5.5)],
	"big_rig": ["Big Rig", 6, 79.0, true, Vector2(46.0, 7.0)],
	"cut": ["Cut", 4, 123.0, false, Vector2(32.0, 5.5)],
}
# Level 6 Boneyard cast (Level 6 Combat kit): HP and walk speed from its tour.gd.
const BONE_SPECS := {
	"pearl": ["Pearl", 4, 132.0, false, Vector2(30.0, 5.0)],
	"pip": ["Pip", 3, 164.0, false, Vector2(24.0, 4.0)],
	"collector": ["The Collector", 4, 92.0, false, Vector2(30.0, 5.0)],
	"lockjaw": ["Lockjaw", 6, 80.0, true, Vector2(46.0, 7.0)],
	"brimstone": ["Brimstone", 5, 174.0, true, Vector2(70.0, 8.0)],
}
# Fox U's summons (Level 8 kit, redrawn in the Level 8 pixel-art pack): 2 HP,
# 192 x 160 cells (feet at y 144) like the citrus and butter casts.
const BOSS_ADD_SPECS := {
	"overbaked": ["Overbaked", 2, 112.0, false, Vector2(34.0, 5.0)],
}

const SHEET_KEYS := ["walk", "punch", "hurt", "lean", "launch", "reactions", "rift_reach"]


static func ids() -> Array[String]:
	return [SPEED_ID, STANDARD_ID, HEAVY_ID]


static func is_rival(archetype_id: String) -> bool:
	return RIVAL_IDS.has(role_of(archetype_id))


# Level 2 "House Staff" (Kane): each new enemy plays exactly as its Level 1
# role (stats, timing, AI), with its own art in res://enemies/<art id>/.
# Any sheet the art folder lacks falls back to the role's sheet.
const ART_ALIASES := {
	"l2_last_call": "bottle", "l2_house_edge": "knife", "l2_breakbeat": "speed",
	"l2_rope_line": "heavy", "l2_showstopper": "acrobat", "l2_pressure": "charger",
	"l2_gilded_guard": "blocker", "l2_house_regular": "standard",
}

static func role_of(archetype_id: String) -> String:
	var key := archetype_id.strip_edges().to_lower()
	return str(ART_ALIASES.get(key, key))


static func is_art_alias(archetype_id: String) -> bool:
	return ART_ALIASES.has(archetype_id.strip_edges().to_lower())


# The art file for one sheet: the alias folder first, then the role's folder.
static func art_path(art_id: String, role_id: String, key: String) -> String:
	if not art_id.is_empty():
		var own := "res://enemies/%s/%s.png" % [art_id, key]
		if ResourceLoader.exists(own):
			return own
	return "res://enemies/%s/%s.png" % [role_id, key]


static func layout(archetype_id: String) -> Dictionary:
	return get_spec(archetype_id).get("layout", CLASSIC_LAYOUT)


static func normalize_id(archetype_id: String) -> String:
	var key := archetype_id.strip_edges().to_lower()
	return key if (SPECS.has(key) or CRAB_SPECS.has(key) or CITRUS_SPECS.has(key) or BUTTER_SPECS.has(key) or TMN_SPECS.has(key) or BONE_SPECS.has(key) or BOSS_ADD_SPECS.has(key)) else STANDARD_ID


static func get_spec(archetype_id: String) -> Dictionary:
	var key := archetype_id.strip_edges().to_lower()
	if CRAB_SPECS.has(key):
		var c: Array = CRAB_SPECS[key]
		return _crab(key, c[0], c[1], c[2], c[3], c[4])
	if CITRUS_SPECS.has(key):
		var c2: Array = CITRUS_SPECS[key]
		return _crab(key, c2[0], c2[1], c2[2], c2[3], c2[4], CITRUS_LAYOUT)
	if BUTTER_SPECS.has(key):
		var c3: Array = BUTTER_SPECS[key]
		return _crab(key, c3[0], c3[1], c3[2], c3[3], c3[4], CITRUS_LAYOUT)
	if TMN_SPECS.has(key):
		var c4: Array = TMN_SPECS[key]
		return _crab(key, c4[0], c4[1], c4[2], c4[3], c4[4], CITRUS_LAYOUT)
	if BOSS_ADD_SPECS.has(key):
		var c6: Array = BOSS_ADD_SPECS[key]
		return _crab(key, c6[0], c6[1], c6[2], c6[3], c6[4], CITRUS_LAYOUT)
	if BONE_SPECS.has(key):
		var c5: Array = BONE_SPECS[key]
		return _crab(key, c5[0], c5[1], c5[2], c5[3], c5[4], CITRUS_LAYOUT)
	return SPECS[normalize_id(archetype_id)]


static func _default_sheet(sheet_key: String) -> Texture2D:
	match sheet_key:
		"walk": return STD_WALK
		"punch": return STD_PUNCH
		"hurt": return STD_HURT
		"lean": return STD_LEAN
		"launch": return STD_LAUNCH
		"reactions": return STD_REACTIONS
		"rift_reach": return STD_RIFT_REACH
	return STD_PUNCH


static func load_sheets(archetype_id: String, art_id: String = "") -> Dictionary:
	var id := normalize_id(archetype_id)
	var out := {}
	var custom_map := {}
	var custom_textures := {}
	var custom_count := 0
	for key in SHEET_KEYS:
		var custom_path := art_path(art_id, id, key)
		if (id != STANDARD_ID or not art_id.is_empty()) and ResourceLoader.exists(custom_path):
			var loaded: Texture2D = load(custom_path)
			if loaded != null:
				out[key] = loaded
				custom_map[key] = true
				custom_textures[loaded] = true
				custom_count += 1
				continue
		out[key] = _default_sheet(key)
		custom_map[key] = false
	out["kick"] = null
	custom_map["kick"] = false
	var kick_path := art_path(art_id, id, "kick")
	if (id != STANDARD_ID or not art_id.is_empty()) and ResourceLoader.exists(kick_path):
		var kick_tex: Texture2D = load(kick_path)
		if kick_tex != null:
			out["kick"] = kick_tex
			custom_map["kick"] = true
			custom_textures[kick_tex] = true
	out["custom_map"] = custom_map
	out["custom_textures"] = custom_textures
	out["uses_custom_sheets"] = (custom_count == SHEET_KEYS.size())
	return out


static func build_reaction_profile(archetype_id: String, sheets: Dictionary = {}) -> EnemyReactionProfile:
	var id := normalize_id(archetype_id)
	var spec: Dictionary = get_spec(id)
	var tex_map := sheets if not sheets.is_empty() else load_sheets(id)
	var p: EnemyReactionProfile = ReactionProfileScript.create_thug_default()
	p.lean_texture = tex_map["lean"]
	p.launch_texture = tex_map["launch"]
	p.ground_texture = tex_map["reactions"]
	p.fallback_hurt_texture = tex_map["hurt"]
	p.launch_peak = float(spec["launch_peak"])
	p.launch_distance = float(spec["launch_distance"])
	p.launch_duration = float(spec["launch_duration"])
	p.lean_default_duration = float(spec["lean_duration"])
	p.recovery_pause = 0.06
	p.shadow_radius = spec["shadow_radius"]
	p.base_offset = layout(id)["base_offset"]
	return p


static func create_fallback_material(archetype_id: String) -> ShaderMaterial:
	var spec: Dictionary = get_spec(archetype_id)
	var mode: int = int(spec["palette_mode"])
	if mode == 0:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = PALETTE_SHADER
	mat.set_shader_parameter("palette_mode", mode)
	return mat
