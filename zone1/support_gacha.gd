extends RefCounted
# Support gacha: which support a drop gives.
#
# Each support has a rarity from the power ranking (dev tool support_power.gd:
# damage, kills, crowd control, boss damage and protection across a crowd, a
# normal wave and a boss fight). A drop first rolls a rarity, then picks evenly
# inside it. Pity makes bad luck end: an Epic or better is guaranteed within
# 10 drops, a Legendary within 40, and Legendary odds climb from drop 30.
# Mini-bosses always drop Epic or better.
#
# Rarity is for the design team only: nothing in the game shows a player a
# support's rarity (no stars, names or coloured glow on pickups).

const COMMON := 0
const RARE := 1
const EPIC := 2
const LEGENDARY := 3
const NAMES := ["COMMON", "RARE", "EPIC", "LEGENDARY"]
const STARS := ["★", "★★", "★★★", "★★★★"]
const COLORS := [Color("c9c3d6"), Color("5fb8ff"), Color("c06bff"), Color("ffc23d")]

# Drop odds per rarity (sum 1.0).
const RATES := [0.50, 0.32, 0.15, 0.03]
const EPIC_PITY := 10          # 10th drop without Epic+ is Epic+
const LEGEND_SOFT_PITY := 30   # from here Legendary odds rise each drop
const LEGEND_SOFT_STEP := 0.06
const LEGEND_PITY := 40        # 40th drop without a Legendary is Legendary

# Power ranking -> rarity. Jes (healing) and Shyver (protection) are utility
# picks the ranking can't score on damage, so they sit in Common for now.
const TIERS := {
	"mango": LEGENDARY, "cora": LEGENDARY,
	"rosa": EPIC, "jc": EPIC, "rayn": EPIC, "bones": EPIC, "tyrak": EPIC,
	"tulcavaryar": RARE, "saber": RARE, "exa": RARE, "lilreaper": RARE, "raelin": RARE, "nachtnova": RARE,
	"sylas": COMMON, "ember_shade": COMMON, "jes": COMMON, "shyver": COMMON,
	"nodoka": COMMON,
}

var since_epic := 0            # drops since the last Epic or Legendary
var since_legend := 0          # drops since the last Legendary
var history: Array = []        # [key, rarity] of every roll, newest last


static func rarity_of(key: String) -> int:
	return int(TIERS.get(key, COMMON))


func reset() -> void:
	since_epic = 0
	since_legend = 0
	history.clear()


# Odds of each rarity for the next drop, after pity.
func current_rates(min_rarity: int = COMMON) -> Array:
	var r: Array = RATES.duplicate()
	if since_legend + 1 >= LEGEND_SOFT_PITY:
		var extra := LEGEND_SOFT_STEP * float(since_legend + 2 - LEGEND_SOFT_PITY)
		r[LEGENDARY] = minf(1.0, float(r[LEGENDARY]) + extra)
	if since_legend + 1 >= LEGEND_PITY:
		r = [0.0, 0.0, 0.0, 1.0]
	elif since_epic + 1 >= EPIC_PITY:
		min_rarity = maxi(min_rarity, EPIC)
	for i in min_rarity:
		r[i] = 0.0
	var total := 0.0
	for v in r:
		total += float(v)
	if total <= 0.0:
		return [0.0, 0.0, 0.0, 1.0]
	for i in r.size():
		r[i] = float(r[i]) / total
	return r


# keys: the support keys still in the drop pool. Returns the key picked.
# A drop chosen by need rather than by the roll (demo.gacha_pick): it still
# counts towards both pity counters like any other drop of its rarity.
func record(key: String) -> void:
	var tier := rarity_of(key)
	since_epic = 0 if tier >= EPIC else since_epic + 1
	since_legend = 0 if tier == LEGENDARY else since_legend + 1
	history.append([key, tier])


func roll(rng: RandomNumberGenerator, keys: Array, min_rarity: int = COMMON) -> String:
	if keys.is_empty():
		return ""
	var by_rarity := [[], [], [], []]
	for k in keys:
		by_rarity[rarity_of(str(k))].append(str(k))
	var rates := current_rates(min_rarity)
	# Rarities with nobody left in the pool give their odds to the next one up (or down).
	for i in 4:
		if by_rarity[i].is_empty() and float(rates[i]) > 0.0:
			var moved := false
			for j in range(i + 1, 4):
				if not by_rarity[j].is_empty():
					rates[j] = float(rates[j]) + float(rates[i])
					moved = true
					break
			if not moved:
				for j in range(i - 1, -1, -1):
					if not by_rarity[j].is_empty():
						rates[j] = float(rates[j]) + float(rates[i])
						break
			rates[i] = 0.0
	var u := rng.randf()
	var tier := COMMON
	var acc := 0.0
	for i in 4:
		acc += float(rates[i])
		if u < acc and not by_rarity[i].is_empty():
			tier = i
			break
		tier = i if not by_rarity[i].is_empty() else tier
	var pick: Array = by_rarity[tier]
	var key: String = pick[rng.randi_range(0, pick.size() - 1)]
	since_epic = 0 if tier >= EPIC else since_epic + 1
	since_legend = 0 if tier == LEGENDARY else since_legend + 1
	history.append([key, tier])
	return key
