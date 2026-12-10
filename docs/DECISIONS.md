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
