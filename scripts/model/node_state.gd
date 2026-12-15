extends RefCounted
## An elemental production node or a faction HQ.

var id: String = ""
var cell: Vector2i = Vector2i.ZERO
var element: String = "earth"   # "hq" for headquarters
var is_hq: bool = false
var home_player: int = -1      # HQs only: whose headquarters this is
var fixed: bool = true          # fixed elements stay fixed; adaptive nodes come in Milestone B
var owner: int = -1
var pending_player: int = -1    # side currently trying to capture it
var pending_unit: int = -1      # unit that must still be standing here at that side's next turn
var production_used_turn: int = -1
var dock: Vector2i = Vector2i(-999, -999)   # Water nodes: the water hex where boats launch
var adaptive: bool = false      # gray adaptive node (v0.14): its owner may attune it to an element
var converting_to: String = ""  # adaptive nodes: element being attuned ("" = none)
var convert_ready: int = -1     # adaptive nodes: attunement finishes at the start of the owner's turn with this own_turns number
var city_radius: int = 0        # Cities only: hexes from the center that belong to the district
var walls: bool = false         # Cities only: TERA city upgrade (Andre, 2026-12-11)
var turrets: bool = false       # Cities only: TERA city upgrade, needs walls
var fortress: bool = false      # Cities only: currently a Fortress (no income, buffs units)
var level: int = 0             # Lockdown test (v0.15-lab): node upgrades, each +1 unit cap
var fortress_built: bool = false   # Cities only: Fortress paid for once; later switches cost DP


func has_dock() -> bool:
	return dock.x > -999


func clear_pending() -> void:
	pending_player = -1
	pending_unit = -1
