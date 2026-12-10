extends RefCounted
## One side in the match.

var index: int = 0
var faction: String = "tera"
var label: String = "Player"
var resource: int = 0
var own_turns: int = 0
var income_paid_turn: int = -1
var is_ai: bool = false
var defeated: bool = false
var research: Array[String] = []
var preset_name: String = ""
## Reserve slots: { id, name, cls, dp, cost, affinity, state }
## state is "reserved", "active" or "destroyed".
var reserve: Array[Dictionary] = []


func slot(slot_id: String) -> Dictionary:
	for s in reserve:
		if s["id"] == slot_id:
			return s
	return {}


func committed_dp() -> int:
	var total: int = 0
	for s in reserve:
		total += int(s["dp"])
	return total
