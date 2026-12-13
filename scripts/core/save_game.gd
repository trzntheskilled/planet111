extends RefCounted
## Save & Resume (v0.11.0). Manual save slots plus one auto-save that is rewritten every turn.
## Files live in user://saves/ (Godot's per-user folder; on Windows %APPDATA%\Godot\app_userdata\...).
## Each file is JSON: a readable header (map, mode, turn, time) plus the match state written with
## Godot binary encoding (base64), which keeps hex coordinates, typed lists and key order exactly.

const Storage = preload("res://scripts/front_end/storage.gd")
const Rules = preload("res://scripts/core/rules.gd")
const GameEngine = preload("res://scripts/core/game_engine.gd")

const DIR: String = "saves"
const AUTO: String = "auto"
const MANUAL_SLOTS: int = 5


static func slot_ids() -> Array[String]:
	var out: Array[String] = [AUTO]
	for i in MANUAL_SLOTS:
		out.append("slot_%d" % (i + 1))
	return out


static func slot_name(slot: String) -> String:
	if slot == AUTO:
		return "Auto-save"
	return "Slot " + slot.trim_prefix("slot_")


static func _rel(slot: String) -> String:
	return DIR.path_join(slot + ".json")


## Writes the match into a slot. mode is the menu mode (hotseat / ai_kaiju / ai_tera).
static func save(game: GameEngine, slot: String, scenario_id: String, mode: String) -> bool:
	if game == null or not (slot in slot_ids()):
		return false
	var p = game.players[game.active]
	var head: Dictionary = {
		"game_version": str(ProjectSettings.get_setting("application/config/version", "")),
		"slot": slot,
		"scenario_id": scenario_id,
		"map_name": str(game.rules.scenario.get("title", game.rules.scenario.get("name", scenario_id))),
		"mode": mode,
		"turn": game.turn,
		"round": int((game.turn + 1) / 2),
		"active_label": str(p.label),
		"over": game.is_over(),
		"saved_at": Time.get_datetime_string_from_system(false, true),
		"saved_unix": Time.get_unix_time_from_system(),
		"state": Marshalls.variant_to_base64(game.save_state()),
	}
	return Storage.save_json(_rel(slot), head)


## The header of a slot without the match itself, or {} when the slot is empty or unreadable.
static func info(slot: String) -> Dictionary:
	var d: Dictionary = Storage.load_json(_rel(slot))
	if d.is_empty() or not d.has("state"):
		return {}
	d.erase("state")
	return d


static func has_save(slot: String) -> bool:
	return not info(slot).is_empty()


## Loads a slot. Returns { ok, error, game, scenario_id, mode }.
static func load_slot(slot: String) -> Dictionary:
	var d: Dictionary = Storage.load_json(_rel(slot))
	if d.is_empty() or not d.has("state"):
		return {"ok": false, "error": "That save slot is empty."}
	var state: Variant = Marshalls.base64_to_variant(str(d["state"]))
	if typeof(state) != TYPE_DICTIONARY:
		return {"ok": false, "error": "That save file is damaged."}
	var mode: String = str(d.get("mode", "hotseat"))
	var ai_players: Array = []
	if mode == "ai_kaiju":
		ai_players = [1]
	elif mode == "ai_tera":
		ai_players = [0]
	var game := GameEngine.new()
	var r: Dictionary = game.load_state(Rules.load_default(), state, ai_players)
	if not r["ok"]:
		return {"ok": false, "error": r["error"]}
	return {"ok": true, "error": "", "game": game, "scenario_id": str(d.get("scenario_id", "standard")), "mode": mode}


static func remove(slot: String) -> void:
	Storage.remove(_rel(slot))


## The newest save of any slot (for CONTINUE), or "" when there is none.
static func latest_slot() -> String:
	var best: String = ""
	var best_t: float = -1.0
	for s in slot_ids():
		var h: Dictionary = info(s)
		if h.is_empty() or bool(h.get("over", false)):
			continue
		var t: float = float(h.get("saved_unix", 0.0))
		if t > best_t:
			best_t = t
			best = s
	return best
