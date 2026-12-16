extends RefCounted
## A visual choice on the active reserve slot. The existing line owns stats and combat.
const MECHS := ["", "jackrabbit", "juggernaut", "angular_roster"]
const BEASTS := ["", "stone_titan", "storm_beast", "inferno", "tentacle", "leviathan", "solar_lion"]
const LINES := {"stone_titan": "stonewing", "storm_beast": "galewing", "inferno": "ashwing", "tentacle": "tentacle", "leviathan": "tidewing", "solar_lion":"solar_lion"}


static func title(id: String) -> String:
	return "Original" if id.is_empty() else id.capitalize()


static func apply(presets: Dictionary, rules: RefCounted, mech: String, beast: String) -> void:
	for faction in ["tera", "kaiju"]:
		var id: String = mech if faction == "tera" else beast
		if id.is_empty():
			continue
		var base: Dictionary = presets.get(faction, rules.scenario.get("presets", {}).get(faction, {}))
		var formation: Dictionary = base.duplicate(true)
		for slot in formation.get("slots", []):
			if slot["id"] == formation["active_slot"]:
				slot["lead_design"] = id
				if faction == "kaiju":
					slot["name"] = title(id)
				else:
					slot["pilot"] = str(slot.get("pilot", slot.get("name", slot["id"]))) + " / " + title(id)
				presets[faction] = formation
				break


static func sprite(game: RefCounted, u: RefCounted) -> String:
	if not u.is_commander() or u.reserve_slot_id == "":
		return ""
	var id: String = str(game.players[u.owner].slot(u.reserve_slot_id).get("lead_design", ""))
	if id.is_empty() or (not id in MECHS and not id in BEASTS):
		return ""
	return "assets/units/leads/%s_%d.png" % [id, clampi(u.tier, 0, 2)]
