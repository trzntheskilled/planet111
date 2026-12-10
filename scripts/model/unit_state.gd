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
var layer: String = "surface"     # "surface", "air" or "submerged"
var domain: String = "land"       # movement domain: land, amphibious, naval, submarine, air
var targets: Array[String] = ["surface"]   # layers this unit's attacks can reach
var detect: int = 0               # detects enemy submerged units within this distance
var revealed_until: int = -1      # submerged units stay visible to enemies until this turn
var can_capture: bool = true


func is_commander() -> bool:
	return kind == "commander"
