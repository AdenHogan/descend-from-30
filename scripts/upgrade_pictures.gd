class_name UpgradePictures
extends RefCounted

## Which picture each upgrade has (round 93; the owner: "recognisable visual design that is not confusing for a player to look at"). One picture a THING IT DOES, so the same one always means the same:
## lungs are stamina, the target is aim, the spanner is a weapon that lasts. Drawn by tools/art/upgrade_pictures.py (ORDER is its order: the gate checks it); a number is an item's own picture.

const SHEET := preload("res://assets/ui/upgrade_pictures.png")
const CELL := 32
const ORDER := ["lungs", "breath", "clock", "fast", "lightfoot", "quiet", "swing", "rage", "shove", "target", "mag", "listen", "eye", "glass", "clover", "landing", "feather", "flame", "drops", "stars", "arcs", "spanner",
	"tape", "door", "skull", "edge", "weight", "reach", "speed", "oil", "luck", "mute", "pierce", "blast"]
const OF := {
	# what the merchant offers
	"U_stam_s": "lungs", "U_stam_m": "lungs", "U_stam_l": "lungs", "B_lungs": "lungs", "U_regen_s": "clock", "U_regen_m": "clock", "B_second_wind": "clock", "U_reserve_s": "breath", "U_reserve_m": "breath",
	"B_gasp": "breath", "U_db_regenslow": "breath", "U_sprint_s": "lightfoot", "U_sprint_m": "lightfoot", "U_walk": "lightfoot", "B_light": "lightfoot", "U_speed_s": "fast", "U_speed_m": "fast", "B_adrenaline": "fast",
	"U_db_speedquiet": "fast", "U_brace": "shove", "U_push": "shove", "B_brawler": "shove", "U_cold": "011", "U_slot": "pack", "U_db_slotstam": "pack", "U_melee_s": "swing", "U_melee_m": "swing", "U_db_glass": "rage",
	"B_rage": "rage", "U_head_s": "target", "U_head_m": "target", "U_acc": "target", "U_db_headslow": "target", "B_steady": "target", "U_mag_s": "mag", "U_mag_m": "mag", "U_db_magstam": "mag", "U_listen": "listen",
	"B_senses": "listen", "U_heal": "007", "U_soft": "landing", "U_scav_s": "glass", "U_scav_m": "glass", "U_db_scavloud": "glass", "B_eye": "glass", "U_quiet_s": "quiet", "U_quiet_m": "quiet", "B_breath": "quiet",
	"U_db_quietweak": "quiet", "U_tinker": "037", "U_nightvision": "eye", "U_fortune": "clover",
	# what the workbench gives a weapon
	"step": "spanner", "R_melee": "spanner", "R_gun": "spanner", "G_aim": "target", "G_durable": "oil", "G_silencer": "mute", "G_pierce": "pierce", "G_lucky": "luck", "G_bang": "blast", "H_heavy": "weight",
	"H_reinforced": "tape", "H_doorbreaker": "door", "H_sweep": "arcs", "H_skull": "skull", "H_feather": "feather", "X_fire": "flame", "X_incendiary": "flame", "X_serrated": "drops", "X_bell": "stars", "X_stopping": "stars",
	"X_homerun": "shove", "X_wind": "lungs", "X_mend": "tape", "X_cleave": "arcs", "X_quick": "speed", "T_weight": "weight", "T_edge": "edge", "T_reach": "reach", "T_handling": "speed", "T_balance": "feather",
	"T_temper": "tape", "T_sights": "target", "T_drum": "mag", "T_oiled": "oil", "T_handload": "luck",
}

const PACK := preload("res://assets/ui/backpack_open.png")
const PACK_CELL := Vector2i(16, 26)

static var _made: Dictionary = {}


static func picture(perk_id: String) -> Texture2D:
	var what: String = OF.get(perk_id, "")
	if what == "pack":                                      # the screen's own bag, packed full: the last drawing of its strip (the strip itself stood in the tile once: fourteen bags)
		if not _made.has(what):
			var strip := PACK.get_image()
			_made[what] = ImageTexture.create_from_image(strip.get_region(Rect2i(strip.get_width() - PACK_CELL.x, strip.get_height() - PACK_CELL.y, PACK_CELL.x, PACK_CELL.y)))
		return _made[what]
	var i := ORDER.find(what)
	if i < 0:
		return ItemData.get_texture(what)
	if not _made.has(what):
		_made[what] = ImageTexture.create_from_image(SHEET.get_image().get_region(Rect2i(i * CELL, 0, CELL, CELL)))
	return _made[what]
