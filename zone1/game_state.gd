extends RefCounted
# Carries choices from the menus into the game scene.
static var chosen_hero := ""
# Arcade attract loop (intro -> title -> demo -> intro): the demo is a bot
# playing the real game; it never saves anything.
static var attract := false
static var intro_seen := false
static var hero_before_demo := ""
