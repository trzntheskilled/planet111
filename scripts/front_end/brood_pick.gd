extends RefCounted
## Kaiju brood choice (v0.14.0): which bird line leads the Kaiju side. Fire (Ashwing) keeps the
## scenario's own formation; another choice swaps the starting commander's line, name and
## affinity. The choice is remembered in user://settings.json.

const Storage = preload("res://scripts/front_end/storage.gd")
const Rules = preload("res://scripts/core/rules.gd")

const FILE: String = "settings.json"
const ORDER: Array[String] = ["ashwing", "tidewing", "galewing", "stonewing"]


static func lines(rules: Rules) -> Array[String]:
	var out: Array[String] = []
	for id in ORDER:
		if not rules.kaiju_line(id).is_empty():
			out.append(id)
	return out


static func current() -> String:
	var id: String = str(Storage.load_json(FILE).get("kaiju_line", "ashwing"))
	return id if id in ORDER else "ashwing"


static func set_current(id: String) -> void:
	var d: Dictionary = Storage.load_json(FILE)
	d["kaiju_line"] = id
	Storage.save_json(FILE, d)


static func cycle(rules: Rules) -> String:
	var ls: Array[String] = lines(rules)
	var i: int = ls.find(current())
	var nxt: String = ls[(i + 1) % ls.size()]
	set_current(nxt)
	return nxt


static func label(rules: Rules, id: String) -> String:
	var ld: Dictionary = rules.kaiju_line(id)
	return "%s (%s)" % [str(ld.get("name", id)), str(ld.get("element", ""))]


## The Kaiju formation for a battle, or {} to keep the scenario's own (Ashwing).
static func preset(rules: Rules, id: String) -> Dictionary:
	var base: Dictionary = rules.scenario.get("presets", {}).get("kaiju", {})
	var ld: Dictionary = rules.kaiju_line(id)
	if id == "ashwing" or ld.is_empty() or base.is_empty():
		return {}
	var p: Dictionary = base.duplicate(true)
	for s in p.get("slots", []):
		if str(s.get("id", "")) == str(p.get("active_slot", "")):
			s["line"] = id
			s["name"] = str(ld.get("name", id))
			s["affinity"] = str(ld.get("element", "earth"))
	p["name"] = str(ld.get("faction_name", p.get("name", "")))
	return p
