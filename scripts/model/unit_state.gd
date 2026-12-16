extends RefCounted
## One unit on the battlefield (runtime state only).

var rig: Dictionary = {}
var oni: Dictionary = {}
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
var swim_deep: bool = false       # amphibious units only: may enter deep water
var actions: int = 2              # action points refreshed each own turn
var max_moves: int = 1
var max_attacks: int = 1
var range_min: int = 1
var indirect: bool = false        # indirect fire ignores line of sight
var retaliates: bool = true
var reactions: int = 1            # retaliations left until this unit's next own turn
var can_land: bool = false        # flyers that may land (switch to the surface slot)
var air_move: int = 0             # movement while flying (set for units that can land)
var landed_move: int = 0          # movement while landed
var tier: int = 0                 # TERA engineering tier: 0 = Mk I, 1 = Mk II, 2 = Mk III (never evolution)
var status: String = ""           # "" or "upgrading" (out of action in the HQ hangar)
var status_target: int = -1       # tier being installed
var status_ready: int = -1        # completes at the start of the owner's turn with this own_turns number
var line: String = ""             # Kaiju commander line id (e.g. "ashwing"); "" for generic units
var fireproof: bool = false       # Fire Kaiju: unharmed by scorched hexes
var scorch: bool = false          # attacks set the target hex burning
var saved_armor: int = 0          # Kaiju cocoon: armor to restore when evolution finishes
var flat_move: bool = false       # wind bird (v0.14): every passable hex costs 1 move
var tide_regen: int = 0           # water bird (v0.14): HP healed each own turn on or next to water
var loadout: Dictionary = {}     # TERA mechs (v0.12): arsenal item id per slot (backpack, shoulder, shield, rifle); "" = empty
var paint: Dictionary = {}       # Hangar paint (v0.13): piece ("body", "rifle", ...) -> colour hex
var home_node: String = ""        # Lockdown test (v0.15-lab): node that produced this unit (node unit cap)
var evo_bio: int = 0              # Lockdown test: a Kaiju commander's own Evolution Biomass (kills, eating, sacrifice)
var lockdown_turn: int = -1       # Lockdown test: game turn in which it last fought in a lockdown
var hatch_turn: int = -1          # Ash Egg: hatches at the start of the owner's turn with this own_turns number


func is_commander() -> bool:
	return kind == "commander"


## An Ash Egg: a fallen phoenix-line commander waiting to hatch. Holds the commander's slot.
func is_egg() -> bool:
	return kind == "egg"
