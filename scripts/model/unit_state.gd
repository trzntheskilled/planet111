extends RefCounted
## One unit on the battlefield (runtime state only).

var id: int = 0
var owner: int = 0
var kind: String = "support"      # "commander", "scout" or "support"
var def_id: String = ""           # catalog id, "scout", or "tera_medium" / "kaiju_commander"
var display_name: String = ""
var cell: Vector2i = Vector2i.ZERO
var hp: int = 1
var max_hp: int = 1
var attack: int = 1
var armor: int = 0
var move: int = 1
var attack_range: int = 1
var ap: int = 0
var moves_made: int = 0
var attacks_made: int = 0
var asset: String = ""
var reserve_slot_id: String = ""  # commanders only
var layer: String = "surface"


func is_commander() -> bool:
	return kind == "commander"
