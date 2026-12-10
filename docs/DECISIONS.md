# Provisional decisions and open questions (Milestone A)

These are interpretations made to get a playable build. Each one can be changed in data or flagged for the creative director. Nothing here is new canon.

## Rules interpretations
1. **Starting force.** One commander and one scout per side, as the handoff proposes. No free support units.
2. **TERA roster = "Four Horsemen".** 2 medium + 2 light mechs = 6 DP. The medium "Vanguard" starts active. The other three are in reserve.
3. **Kaiju roster = "Twin Brood".** 2 medium Kaiju = 6 DP. `prototype_rules.json` only defines one Kaiju commander stat block (`kaiju_commander`), so every Kaiju size uses it for now. Size-specific stats are needed before small/large/colossal Kaiju make sense.
4. **Reserve deployment.** Allowed at an owned Earth node or a node matching the commander's affinity (`reserve_spawn_elements`). It uses the node's one production for that turn. Commander affinities in the scenario file are placeholders.
5. **Support unit stats.** The kit gives names and costs but no stats for Armored Walker / Assault Tank / Armored Beast / Flame Beast. Provisional stats are in `data/milestone_a_scenario.json` under `support_stats`.
6. **HQ capture** uses the same "hold until your next turn" rule as nodes.
7. **Defeat rule.** A side loses when it has no commander on the map and either has no reserve left, or owns no eligible node *and* has no units left to capture one. Losing a commander alone is not defeat.
8. **No counter-attacks** in Milestone A. Combat is fully deterministic.
9. **All units block movement**, including your own. Movement costs 1 per hex. Mountains and ocean are impassable for surface units.
10. **Wind and Water nodes** can be captured and pay income, but their units are locked until the air and sea layers exist (Milestone B).
11. **Faction names** "TERA TEK Command" and "Kaiju Brood", pilot callsigns (Vanguard, Bastion, Lancer, Warden) and "Brood Titan A/B" are placeholders.

## Art mapping (draft art only)
- TERA commander: `atlas.png`. Same sprite for every chassis; mechs never get evolution stages.
- Kaiju commander: `ignarok_stage_1.png` (generic test Kaiju, not Zamba or Yahvey).
- Scouts: `hornet.png` (TERA), `stinger.png` (Kaiju).
- Supports: `sentinel.png` Armored Walker, `bulldog.png` Assault Tank, `crusher.png` Armored Beast, `crawler.png` Flame Beast.
- No pilot portraits are shown yet, so no horned portraits appear anywhere.
- `assets/concepts/*_human_oni.png` / `*_human_pilots.png` are the creator's updated concept images supplied with the handoff.

## Discrepancies noticed in the kit
- The Tokyo concept image shows a TERA mech labelled "Stage II" and uses Crowns. Both conflict with the locked rules (mechs upgrade, never evolve; EP is the currency). The concept is used for reference only, not in-game.


# Milestone B1 provisional decisions (2026-12-10)

All of these are interpretations to get layers and research playable. Each is data-driven or easy to change. Nothing here is new canon.

1. **Harbor terrain.** "The node is the spawn position" and "water units need a legal water/coastal production cell" are both kept by placing every Water node on a new coastal **harbor** hex. Land units may stand on it; ships and submarines may dock there. The Water node is therefore still capturable by land units.
2. **Layers.** Air, surface and submerged, one unit each per hex. Underground (dig) and void are later milestones; Burrower and Tunnel Vehicle are ordinary surface units for now and their text says so.
3. **Air units cannot capture or contest nodes** (they would have to land first; landing is not built yet). Ships (Warship) and submarines also cannot capture. The Amphibious Hunter can.
4. **Detection.** Only submerged units hide in B1 (no fog of war yet, so air units are always seen, which matches "radar reveals exact position"). Detect ranges: submarine/sea serpent/warship 2, Amphibious Hunter 1, Recon Drone/Aerial Scout 1.
5. **Submerged attackers** can only hit targets standing on water tiles (sea or harbor), and attacking reveals them until the end of the enemy's next turn. This stops invisible subs from shelling land armies.
6. **Who hits air:** commanders (mechs and Kaiju), fighters/fliers and the Warship. Scouts, Earth and Fire supports cannot.
7. **Research tree.** Per faction and element: a basic research (4) that gives +1 income per owned node of that element, and an advanced research (8, needs the basic one) that unlocks the second unit. Same rules for both factions, different names (mechanical vs biological). No research currency; no node needed to research; losing a node keeps research.
8. **Map change.** Row 0 is now open sea joining both sides, `water_northeast` (harbor, Kaiju side) and `wind_southwest` (TERA side) were added so both sides have air and sea access.
9. **Log privacy.** When a side builds a submerged unit, the other side's log only says that something left that harbor.
