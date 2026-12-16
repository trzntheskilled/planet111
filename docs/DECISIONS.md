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


# Milestone B1.1: synced with the ChatGPT design project (2026-12-10)

Source: the creator's ChatGPT project "KAIJU NOIDS | Game Development" (threads 01 Game Design Bible, 03 Claude Code Handoffs, 04 Art & UI, 06 Kaiju Bestiary, Planet 111 Canon) and `KAIJU_NOIDS_B1_Handoff.md` / `KAIJU_NOIDS_Four_Base_Kaiju_Factions_v0_1.md` saved in the creator's Documents folder. These are newer than the kit docs.

## Creator-approved (authoritative), now implemented
- Terrain costs: open ground/roads 1; forest, hills, rubble 2; mountains and intact building footprints block ground units. Flight costs 1 everywhere. Aquatic units move only on water (cost 1). Amphibious: land plus shallow water; deep water only with an explicit swim capability.
- One surface slot plus one air slot per hex. Ground, amphibious and aquatic units share the surface slot. Friendly units may be passed through but not ended on. Opposing units never end sharing a hex, even across layers. Flyers may cross over enemies.
- Flyers must land legally to capture. Flight alone never captures.
- No hard cap on ordinary army size (`deployment.support_cap` = 0). Commander DP stays separate. (Supersedes the provisional cap of 8 from Milestone A.)
- Recruitment only at owned nodes; HQ never recruits.

## Design-team proposals, implemented as provisional (data-driven)
- Four B1 supports with the handoff's experimental numbers: Skyscout (Kaiju Wind, air, 1 action, talons hit air only, lands to capture, 3 Biomass), Shoalfin (Kaiju Water, aquatic, 3 Biomass), A-7 Kestrel (Absalom Industries VTOL, 2 actions, range 1-2, 4 EP), P-4 Breakwater (Absalom patrol boat, 2 actions, anti-air, 4 EP). Manufacturer assignment is "proposed" in the handoff.
- Landing/take-off each cost 1 action and switch slots in the same hex. Take-off cancels a capture; damage does not.
- Retaliation: a surviving defender that can legally hit back (layer, range, visibility, line of sight) retaliates once per round with normal damage, no chains, costs no actions. Siege units (Heavy Artillery, Bombardment Beast) never retaliate. New recruits start with one reaction.
- Line of sight for direct fire: mountains and intact buildings strictly between attacker and target block it. Indirect weapons (the siege units) ignore it.
- Water nodes sit on land; boats launch at a designated dock hex in the water (exact location, no fallback). Per ChatGPT's follow-up, a dock is a production output only: a boat on a dock never captures the land node. Aquatic units capture only objectives that sit on water (none on the current maps).
- Twin Shores (12x8) is a selectable test map. The handoff gives axial (q,r); this engine stores offset (col,row) rows, so those numbers are used as (col,row).

## Kept as before (conflict flagged, awaiting the creator)
- Exact-node spawn with no adjacent fallback (master handoff lock). The B1 proposal to let the player pick an adjacent hex when the node is blocked is NOT implemented.
- Submerged layer: built in v0.2.0; the B1 handoff proposes deferring it. ChatGPT asked not to remove it silently, so it stays on (`layers.submerged_enabled`) until the creator chooses. Sea Serpent and Submarine are listed as extra Water units while it is on.
- Research tree from v0.2.0 stays. ChatGPT's Milestone B order is B1 air & sea, B2 research + TERA upgrades, B3 one Kaiju evolution line, B4 save & resume.

## Decided by the creator in ChatGPT, for upcoming slices
- Fire first: Ashwing Brood (phoenix line; one name, Ashwing, at every stage: Ashwing stage I / II / III. "Cinderling" retired by Andre 2026-12-11) and Absalom Industries' F-01 Kiln mech. Absalom Industries is the founding TERA TEK manufacturer.
- Knights' influence created the Hollow Earth species; Zamba later forced them into Kaiju war forms. Zamba never has a Kaiju form.

## B2 (v0.3.0): TERA upgrades, provisional values from the design team's acceptance checklist
- Source rules: GAME_DESIGN "TERA upgrades only at authorized hangar/base, spend EP, no evolution; up to three upgrade tiers"; IMPLEMENTATION "upgrades HQ restricted and paid". ChatGPT's B2 checklist asked for explicit prerequisites, atomic rejections, separate research and install costs, engine-validated location, timers tested in both seat orders, no same-turn completion, and stats applied once.
- Location: the mech must stand on its own home HQ, the HQ must be under its control, and no enemy may be in that hex (any layer).
- Costs (data, `evolution`): research Mk II Engineering 6 EP, Mk III Engineering 10 EP; install Mk II 10 EP, Mk III 16 EP. Charged once, at the start.
- Timer: `tera_install_turns` = 1 (a mechanical field, separate from Kaiju evolution). Example: start on own turn N (the mech's turn ends), it sits out own turn N+1, and it rolls out at the start of own turn N+2 and acts. That is one full owner turn of downtime. Opponent turns never advance it. The upgrade button spells out this sequence.
- Location note: ChatGPT had proposed a production node; the HQ is used because GAME_DESIGN/IMPLEMENTATION say "HQ restricted". Provisional for Andre. Installing at the HQ does not let the HQ recruit.
- While upgrading: no move, attack, land, retaliation or capture. Armor stays normal (only Kaiju cocoons will be vulnerable).
- Interruption: destroyed in the hangar = gone for good, no refund, its reserve slot is marked destroyed. Cancelling is not possible in B2 (`upgrade_cancel_refund` false). Losing the HQ ends the match anyway.
- Stats per tier (on top of chassis stats): Mk II +4 HP/+1 ATK/+1 ARM, Mk III +8/+2/+2 total. Max HP and current HP both rise by the difference: damage taken is preserved (remaining health does go up).
- Identity: same unit, pilot and reserve slot; DP unchanged. Only commanders can be upgraded; Kaiju are refused ("they evolve instead").
- Open: which roster mech is the Absalom F-01 Kiln, and whether its upgrades should have their own names or art per tier.

## Battle UI v1 (v0.3.1), from Andre's request and ChatGPT's KAIJU_NOIDS_Battle_UI_Handoff_v1.md
- Andre asked for a node recruit dropdown, a unit action popup and HP numbers with red/green floating numbers, with UniWar/XCOM as feel references only. Layout and art are original.
- Built per ChatGPT's spec: top 64px and bottom 72px bars replace the sidebar; popups 360px wide; touch targets at least 48px; pick-then-confirm for purchases and attacks; Wait and Info actions; HP number badges; floating numbers 1 s, rising 32 px, 180 ms stagger, up to 3 stacked.
- Deviations: colors follow Andre's locked style sheet instead of ChatGPT's blue-teal palette (HP green and damage red kept from the spec). Popups dock to the far edge of the battlefield instead of below the node, because a 520px popup rarely fits below a hex at 720p and would cover the move hexes. A hex with your unit and your node shows the unit actions and the recruit menu in one popup; shared air/surface hexes still cycle by clicking again (ChatGPT's layer chooser is not built yet). Move is not confirmed (one click on a blue hex), only attacks and purchases are.

## Pilot HUD v1 (v0.4.0), from Andre's "Tokyo Blockade: Human Oni Command" mockup
- Andre decided (2026-12-11): Crowns = number of nodes plus cities you hold (a counter, not money; EP and Biomass stay the currencies). Mechs show Mk I/II/III, never STAGE; Kaiju show STAGE. Each Mk tier should look more polished: Mk I prototype, Mk II upgraded, Mk III shiny and futuristic (art requested from the art thread; tint/glow stand-in for now).
- Not copied from the mockup: the "KAJINOID" mech label, the isometric city art (future art pass), the kanji callsigns (not invented). Pilot portraits are picked from the kit by roster id until the pilot creator exists.
- SKILL is locked; SUPPORT holds Land/Take off, Upgrade, Wait, Info; RADAR shows where visible enemies could hit next turn. Objectives other than HQ capture are informational.

## Open creator questions
- Stage III Ashwing title ("Pyre Crown" on the art sheet vs "Ashwing Ascendant" in the factions draft).
- Leslie/Lezly naming. (Spelling DECIDED 2026-12-11 by Andre: ABSALOM Industries.)
- Whether to allow the adjacent spawn fallback.
- Whether to defer submerged combat.
- Sprites for the four B1 units exist only in the ChatGPT library; until they are saved to `assets/units/b1/`, the game uses the old draft sprites as stand-ins.

## Lore calls from Andre (2026-12-11)
- Spelling is ABSALOM Industries (from the Biblical Absalom). All game text/data updated.
- The four Wyrm mech lines (basic droid A/B/C, Atlas D, lean biomech E, angular F) are unstable WARTIME PROTOTYPES of the Great Surface War: roughly 3x the size of earlier TERA tech (built to apprehend/destroy superpowered Oni), Oni-piloted, unproven in battle. Wyrm-as-heart stays Nadim's canon breakthrough; the lines are different experiments, so new mech designs can be added later as further prototypes.

## UI Component Kit v1 in the HUD (v0.5.0, 2026-12-11)
- Andre approved ChatGPT's Step 1 UI Component Kit ("Approve, add it to the game"). Master sheet kept at docs/art_reference/ui_component_kit_v1.png.
- Pieces are pixelized on cut (1/4 downscale, x2 nearest) to sit with the chunky locked sprite style; frames are nine-slice StyleBoxTextures (scripts/ui/ui_kit.gd holds margins).
- Dropped: the sheet's red Kaiju silhouette icon (too close to a famous film monster; original claw-slash icon used instead) and the unit card with a baked HP bar.
- Still default-styled (next pass): popup tab buttons, X close button, RECRUIT/DEPLOY button, handoff and menu screens; MK/STAGE badges on the map.

## Seamless terrain v2 (v0.6.0, 2026-12-11)
- Andre's direction (in ChatGPT, 2026-12-11): no one-hex mountains; mountains are giant 6-hex formations with a ghostly hex grid over them; cities will be 36-hex districts with room to manoeuvre; premium continuous look. Andre approved ChatGPT's seamless terrain sheet ("Approve, add it to the game").
- The sheet's footprint diagram showed 4 hexes for the mountain; the game uses 6 as Andre asked: a triangle of 1 / 2 / 3 hexes at offset (4,5) / (4,6),(5,6) / (3,7),(4,7),(5,7) on the standard map. Provisional placement chosen to avoid nodes, HQs and start cells.
- The mountain has no name yet (naming is a creative call for Andre). Map id: mountain_massif_1.
- Forest grove set piece is cut but not placed: no map has a 7-hex forest yet, and adding one changes movement balance.

## Front end: menu, Pilot Foundry, Map Builder (2026-12-11)
- The creative director asked for a game menu UI, "create your pilots" and a map builder UI. Pilot/mech customization was Milestone D and the map editor Milestone C in IMPLEMENTATION.md; built now on that direct request, kept small and data-driven.
- Oni classification is chosen per pilot but has no gameplay effect: CANON says class effects are proposals, not canon. `class_effects_enabled` is false in data/pilot_options.json.
- Pilot attribute (Mark of the Oni element, lore) and deployment node (gameplay affinity) are separate fields on purpose: CANON says not to equate pilot element with production node automatically.
- No mech part swapping in the Foundry. The 2026-12-11 decision says the battlefield uses one whole hand-quality sprite per mech, and 5-slot part swapping belongs to a later Hangar screen with parts drawn per size class at native size. The auto-cut layers_v0_1 mech parts are superseded and are not used. Chassis class alone sets stats and DP; the Foundry shows the battlefield TERA sprite.
- Only TERA gets a roster creator for now. Kaiju customization (choose lineage first, then mutations) needs its art and Andre's lineage decisions.
- Custom rosters and maps are ordinary saves, not Legacy archives: they carry no earned power.
- Custom maps use the standard battle's rules, rosters and stats and replace only the map. The checker places starting units automatically, adds water-node docks, and requires a land path from each HQ to a neutral node. Painted single mountain hexes get a note, following Andre's "no one-hex mountains" direction; the standard map's 6-hex massif stays when copied unless painted over.
## Cities and Devour (v0.7.0, 2026-12-11)
- Andre picked "Crown plus Kaiju Devour": a city center is captured like a node, worth one Crown and income; Kaiju can devour city blocks for Biomass, leaving ruins.
- Provisional choices: city is a radius-3 hex (37 hexes) because a hex grid has no 36-hex symmetric shape; city_income 4; devour gives 5 Biomass (existing devour_district_income), costs one action, Kaiju commanders only (existing devour_by), adjacent or same hex, once per block; devoured ground costs 2 to cross, gives no cover, does not block sight; no effect yet on the city's income when its blocks are eaten (GAME_DESIGN mentions destroying future district value; left for later).
- Node and HQ art: an unclaimed node shows a dimmed TERA facility (no neutral art on the sheet).

## Decaying remains (v0.8.0, 2026-12-11)
- Creator rule (Andre): destroyed units leave a body that decays every turn and can only be harvested from the 3rd turn; both sides can use it for biomass or research; Kaiju eat carcasses for health, mechs repair from scrap.
- Provisional interpretation: "turn" = a full round (both players), so a body is usable on the 3rd round after it fell. Extra round per Mk tier stands in for "depending on the level" until Kaiju stages exist.
- Provisional numbers (data/prototype_rules.json "remains"): commander bodies give 8 resource or heal 8, other units 3 / 4. Harvest gives the harvester's own resource (Biomass or EP); research is not a separate currency in baseline, so EP stands in for "research".
- Any unit, of either side, can harvest. Feeding is faction-locked: Kaiju from carcasses, TERA from wrecks. A TERA medic unit is a later addition.
- Waiting on creator confirmation of the numbers.

## City rebuild, upgrades and Hive (v0.8.1, 2026-12-11)
- Creator rule (Andre): units on intact city blocks earn currency; destroyed blocks earn nothing; TERA spend credits to rebuild and research to upgrade cities (walls, fortress, turrets); a fully devoured city becomes a Hive where monsters get buffs (+2 damage when fighting in it).
- This supersedes the B1 rule that intact buildings block ground units: blocks now cost 2 to enter and give urban cover.
- Provisional: "DP credits" read as EP, since DP is the roster deployment budget, not a spendable currency. Garrison income is TERA-only (Kaiju profit from Devour instead). Rebuild needs the city center held. "Fortress" not built yet; walls and turrets stand in. Numbers: block income 1, rebuild 6, walls 8 (+2 cover), turrets 10 (3 damage), research 5 / 8, Hive +2 attack.
- Update (v0.8.2): Andre chose DP for rebuilding. Rebuild costs 1 DP (prov.) from the DP not used by fielded commanders; spent DP stays spent for the battle and counts against deploying reserve commanders.
- Fortress (v0.8.3): built from ChatGPT's Bible proposal "Fortress Repair Network" (research 10 EP, build 12 EP, needs walls + turrets + 3 intact blocks, heals 2 HP to the owner's surface units on intact blocks at turn start, offline while lost/contested/Hive/under 3 blocks). Pending Andre's approval.
- ChatGPT flagged spec gaps (not bugs): can two actions be two attacks; when "once per round" retaliation resets; remains ripening count; what Devour does to an occupied block.

## Fortress, Kaiju city income, Ashwing name (v0.9.1, 2026-12-11)
- Andre: Fortress APPROVED, but a Fortress city pays no resources; it gives unit buffs instead (the repair network). After the first build (12 EP), the owner can tear it down into a paying city and turn it back into a Fortress, each for DP (1 DP, provisional).
- Andre: Kaiju earn from city blocks only by devouring them for Biomass, and gain buffs in Hives. No garrison income for Kaiju.
- Andre: the Ashwing keeps the name "Ashwing" through all of its evolution stages (no separate stage III title).
- Andre (v0.9.2): Hives heal Kaiju units inside them (2 HP per Kaiju turn, provisional) in addition to +2 damage; Fortress keeps repairing TERA units.
- Andre (2026-12-11): every Kaiju has ONE name at every evolution stage (shown as "<Name>, Stage I/II/III"). Stage forms never get separate names; "Cinderling" is retired.

## Fire Kaiju: Ashwing Brood (v0.10.0, 2026-12-11)
- Creator ask: "create the kaiju fire element and its units". Same day the creator set the Kaiju customization direction: 4 Kaiju rigs (bird, giant biped, serpent, insect), each in every element, parts swap within a rig, parts unlocked by beating monsters. Ashwing is the fire version of the bird rig. Line data lives in the scenario's `kaiju_lines` and the stage art per line, so other element birds can be added as data.
- Provisional (Claude's proposals for playtest, not creator-locked): Kaiju evolution at own HQ with no research (TERA needs research because engineering is a separate program); cocoon armor 0; Scorch 2 damage, lasts until the attacker's next turn, surface layer only; Ash Egg 10 HP, hatches at its side's 2nd turn after, once per battle, one stage lost, half HP.
- Proposed names awaiting the creator: Emberkin and Ashbellow (fire node units), Ash Egg. Open card: is "Ashwing" the whole bird rig or only the fire bird.
- Not built yet: element versions of the bird, Kaiju part swapping, campaign part unlocks, true stage III art.

## 2026-12-15 LOCKDOWN TEST (v0.14.17), provisional interpretations
Source: ONI's message (spec design_notes/LOCKDOWN_BATTLE_SPEC_v0_1.md) plus ChatGPT's stricter defaults, none approved yet. All in data/lockdown_test.json.
- Trigger: only attacks involving a commander. Ring radius 3 (on the 12x8 standard map this covers about 40% of the map), max 4 rounds, step 2 hexes, one move per unit per side-round.
- After a lockdown the attacking side's fighters have no actions left this turn.
- A lone unit cannot retreat; rearguard releases the others after surviving one enemy round.
- Gear moves are added on top of the 3/4/5 tier moves, so a fully geared Mk I has 7 moves.
- Kills by supports feed the nearest own Kaiju commander's Evolution Biomass. Kaiju may eat carcasses at full HP in the test.
- Support wrecks teach a basic rifle (rifle_assault) when salvaged.
- Node-cap units are counted by the node that recruited them; starting units count for no node.
- No private handoff during lockdown rounds in 2-player mode (both players watch the fight).
- Sword stats are placeholders.
- APPROVED by ONI 2026-12-15 (ChatGPT's answers to the six questions, no longer provisional): only commander attacks trigger a lockdown; ring radius 3, at most 4 rounds; a commander may be the rearguard; the Kaiju HQ building is the Brood Nest (Hive = devoured city); two Biomass pools (faction + per-commander Evolution Biomass); node upgrades cost 5/10/15. Still awaiting ONI's playtest: lone unit cannot retreat, gear moves stack on tier moves, fighters spent for the turn, all other numbers.

## 2026-12-15 (creator playtest, built in 0.14.26)
- Units face the enemy side: board_view.face(u) compares the two HQs' x positions.
- Only commanders (TERA mechs, Kaiju commanders) leave remains: prototype_rules remains.commanders_only = true. Eggs still leave their ash egg.
- A unit standing on its own node is selected on click; the node sheet opens from OPEN NODE or a double-click (450 ms).
- Reshaped Angular added as a commander design (assets/units/leads/angular_roster_*.png, borrows the pilot's line stats like Jackrabbit and Juggernaut). Stats and names of all designs remain the creator's call.
- 2026-12-16 creator: modular pilot mech parts mix only within the pilot's own class; all 4 series kept per class; cross-training removed (mech_rig.gd ROLES, valid() own class only, no CROSS bonus).
