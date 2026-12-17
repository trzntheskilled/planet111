# Changelog

## 0.14.38 • New Ashwing art

Folds in the Ashwing art thread's commit (992c9bf, applied as 0fce292): new fire Ashwing Stage I-III art with idle, fly and fire-breath strips (tools/bake_ashwing_nb.py, tools/pixelize.py, palette tools/kn_palette_v1.png), ashwing entry in data/milestone_a_scenario.json updated. No mech or weapon changes.

## 0.14.37 • Rifle holds solved per mech

Creator: the way the mech holds the guns needed work.
- Lancer and Warden arms are now solved for every design with two-bone IK at bake time (tools/bake_rig_poses.py solve2): the upper arm and forearm turn separately about the real elbow (found from the arm art, not a straight line), so the grip hand lands exactly on a fixed aim line at chest height and the lead hand lands 16-44 px farther along it. In game, each rifle picks the lead reach that matches its foregrip; the grip hand sits on the pistol grip and the stock rests at the shoulder.
- Fixes the forearm that floated away from the elbow on shoulder-pad arms (Warden design 3).
- The earlier guessed "aim" pose sets were removed (smaller build).

## 0.14.36 • Gun art and holds, second pass

Creator: "still can use better work".
- The six Lancer / Warden guns redrawn again, about 25% bigger: shaped (angled stocks, chamfered brakes, curved mag), every part shaded like a lit cylinder in 5 tones, panel seams, rivets, scope glints, gold trim plates and fixed battle-wear scuffs.
- Holds: more bent-elbow grip poses (the grip hand can reach farther forward), and a long rifle's stock now ends just behind the near shoulder instead of poking out behind the back.

## 0.14.35 • Better guns and shouldered holds for Lancer and Warden

Creator ask: better guns for the sniper and assault rigs, and better holds.
- Six guns redrawn as hand-placed pixel art in the arsenal palette (tools/draw_class_guns.py): Lancer Longshot (scope, cyan-vented shroud, muzzle brake, folded bipod), Anti-Materiel (slab body, hazard chevrons, huge brake), Rail Sniper (twin rails with a cyan charge); Warden Assault Rifle (sight rail, curved mag, foregrip), Shotgun (ribbed pump), Plasma Rifle (cyan coils). Grip / fore / muzzle points in data.
- Arms now bend at the elbow for rifles: new baked "aim" poses (upper arm and forearm turned separately, offline, whole pixels). The rifle sits level at chest height with the stock at the shoulder, the grip hand on the pistol grip and the lead hand on the foregrip. Any leftover gap is split between the two hands.

## 0.14.34 • Each class fights its own way

Creator ask: heavy only punches and fires missiles from back launchers; the assault class uses assault weapons and sword attacks; snipers kneel to shoot; melee gets the most animated slices and martial arts.
- Bastion (Heavy): no hand weapon. Next to its target it throws a heavy jab and a haymaker; at range its back launcher (Missile Rack, always fitted) fires a four-missile volley that climbs, arcs forward and trails smoke. The Hangar's "Test attack" alternates the two.
- Lancer (Sniper): drops into a low kneel, holds the aim, fires with a big kick, then rises. The kneel is made by taking whole rows out of the existing leg art at the knees (no stretching); a real drawn one-knee pose needs new leg art.
- Warden (Assault): assault rifle / shotgun / plasma bursts, or the sword raise-and-cut (unchanged).
- Vanguard (Melee): with a blade, an 8-frame combo: overhead cut with a blade trail, shield bash, spin, lunging thrust, hopping rising slash. Unarmed: jab, cross, spinning back-fist, hopping uppercut. Every hit flashes and shakes.
- Gatling and Rocket Launcher hand weapons are no longer offered (kept in data for old saves; a Bastion carrying one drops it).
Read "vanguard can use assault weapons" as the assault class (Warden), since the same message lists melee separately.

## 0.14.33 • Weapons locked to each pilot class

Creator ask: weapons only for certain builds. Each pilot class now has its own weapon list (data/prototype_rules.json arsenal.class_items, defaults in arsenal.class_default):
- Bastion (Heavy): Gatling Cannon or Rocket Launcher, both two-handed. Firing shakes the screen harder with a bigger tracer.
- Lancer (Sniper): Longshot Rifle, Anti-Materiel Rifle (both oversized, nearly as long as the mech) or the Rail Sniper.
- Warden (Assault): any sword, or the Assault Rifle, Shotgun or Plasma Rifle. No shield.
- Vanguard (Melee): any sword plus any shield.
The Hangar only lists the pilot's class weapons and refuses others ("<Class> pilots can't use that."). A kept loadout applied to a pilot of another class swaps in that class's default weapon and keeps the paint. Battle commanders get the same check, so an old save with a wrong weapon falls back to the class default.
The four new weapons are placeholder art spliced from existing v2.1 pieces (tools/make_class_weapons.py); the art thread can redraw them under the same file names.

## 0.14.32 • Weapons in the modular mechs' hands

Creator ask: put the weapons in the mech hands, and rifles must be held with two hands. Modular (Vanguard, Bastion, Lancer, Warden) mechs now carry their Hangar loadout on the battlefield and in the Hangar preview:
- Rifles (Assault, Rail Sniper, Shotgun, Plasma) are held in BOTH hands: the grip hand on the stock, the lead hand closed over the barrel. Every design picks, from a set of drawn hold poses, the pair whose fists meet the rifle best. Firing kicks the rifle and arms back with a muzzle flash and tracer (Plasma burns cyan).
- Swords are held in the lead hand: raised overhead, then brought down in a cut with a spark at the tip. A sword can carry a shield on the other arm.
- Backpacks sit behind the torso and shoulder weapons on the lead shoulder.
The hand closes over the grip (the fist is drawn over the weapon), and the whole mech, weapon included, still gets one outer outline. Rifles and shields still can't be equipped together.

## 0.14.31 • Living monsters

Creator ask: better monster animation, with flames that move, birds that fly, a serpent water dragon that twirls, and more. Every baked Kaiju flipbook now has a 6-frame idle and its own motion recipe:
- Fire and lava flow: the flame colours ripple upward and the flame tips lick up and pull back (Inferno, Solar Lion's mane, every Fire brood).
- The Water, Wind and Earth birds fly for real when they move: a 6-frame wing flap built from their own wing layers, with a body bob, lifted off the ground over a shadow.
- Serpents twirl: Leviathan and the serpent broods sway their whole body in a slow S-wave rising from the coil.
- Tentacles writhe (Tentacle lead, the jellyfish and void broods), and feathers, fins and plumes ripple.
- Glowing cracks, eyes and runes pulse with a travelling glint; Energy and Wind creatures crackle with sparks.
Still whole pixels only: colours cycle within each creature's own palette, and rows move whole. Nothing is rotated or blurred.

## 0.14.30 • Kaiju and monsters animate

The Kaiju side gets the same treatment as the mechs: a drawn idle (4 frames, a breath) and a drawn attack (4 frames: wind-up, lunge, impact hold, recover), made ahead of time, whole pixels only, nothing rotated or blurred. Covered: all 36 brood creatures (Fire, Water, Earth, Wind, Energy, Void), the Water, Wind and Earth birds at all three stages (the Fire Ashwing keeps its own hand-made animation), and all six Kaiju lead designs (Stone Titan, Storm Beast, Inferno, Tentacle, Leviathan, Solar Lion) at all three stages. The lead designs used to be shrunk on the fly from big pictures, which made them shimmer; they are now baked to their board size as true pixels. Brood recolours carry over to the animation. The element attack effects still fire on impact.

How the frames are made: Kaiju art is one whole picture, so instead of moving parts the baker moves whole rows of pixels. The breath closes up the most uniform belly rows so no detail is lost; the lunge slides the upper body toward the enemy while the feet stay planted.

## 0.14.29 • Every modular mech class animates

Creator approved the Vanguard test, so Bastion, Lancer and Warden now use the same drawn idle (4 frames) and attack (4 frames), for all four part sets and Mk I-III. Each class has its own attack. Vanguard throws a lead punch. Bastion raises both fists and slams the ground, with a ground burst and a 2 px shake. Lancer raises its arm and fires a cyan energy shot. Warden jabs, then follows with a cross. Raised arms now sit on a dark shoulder socket, so no gap opens at the joint. Walk (6 frames), hit (1 frame) and per-move animations come later.

## 0.14.28 • Vanguard animation test

Test before animating every modular mech. Vanguard (Melee) mechs now play a drawn idle (4 frames, a slow breathing bob) and a drawn attack (4 frames: wind-up, swing, impact, settle) on the battlefield and in the Hangar ("Test attack" button). Works for all four Vanguard part sets (Core, Crest, Relay, Forge), any mix of them, at Mk I, II and III.

How it avoids the cheap, overlapped look: no part is rotated while the game runs. Each arm pose is made once, ahead of time, at the big source size and then reduced to whole game pixels in one shared palette. The game stacks the pieces with whole-pixel nudges and draws ONE dark outline round the whole finished mech, so the seams between parts sit inside the silhouette. The attack is sold with an impact flash at the fist, dust kicked from the feet and a 1 px shake. Bastion, Lancer and Warden keep the old part renderer until this test is approved. Walk (6 frames) and hit (1 frame) come later.

## 0.14.27 • Modular mechs stay in their class

Creator call: modular mech parts mix only within the pilot's own class. All four part sets (Core, Crest, Relay, Forge) stay in every class (Vanguard, Bastion, Lancer, Warden), so each class has 1,024 combinations. Cross-training is gone: the Hangar offers Stock or the pilot's own class frame only, and the cross-class stat bonuses were removed. A pilot saved with another class's frame goes back to the stock mech.

## 0.14.26 • Playtest fixes, Angular design, facing

Units face the enemy side on every map (TERA starting on the right now faces left). Only commanders leave remains: a dead mech leaves a wreck and a dead Kaiju commander leaves a carcass; support units and scouts leave nothing. Clicking your own unit that stands on your node now selects the unit instead of opening the recruit sheet; open the node with the small OPEN NODE button (bottom right, under Grid) or double-click the node. NEW BATTLE character screen: the reshaped Angular joins Jackrabbit and Juggernaut as a mech design. The Oni power line now sits on the PILOT line of the unit card, so the action buttons stay on screen at 1280x720.

## 0.14.24 • Faction realms and pilot classes

New Battle now includes Leviathan and Tidewing in Water. Tentacle leads Void. Open Portal / Broods to see all stages of each commander, click portraits for stats, then Use Brood. Water, Earth, Wind and Void join Fire with illustrated environments. Leviathan shares Tidewing's Water rules. Tentacle uses standard commander stats without Water bonuses. Earlier saves keep their recorded scenarios.

Create Pilots offers Vanguard (Melee), Bastion (Heavy), Lancer (Sniper) and Warden (Assault). The default lineup uses one of each. Custom callsigns, saved looks and mech stats are unchanged. Class choices control portrait style.

## 0.14.23 • Clickable faction stats

Open NEW BATTLE and choose PORTAL / BROODS. Click a support card to see HP, attack, armor, movement, range and actions. Click a node tier to compare cost, movement type, research and stats. Each commander has three stage portraits. Picking a stage previews its base stats and selects that commander. Matches start at Stage I. Void retains your existing commander. USE BROOD confirms your choices. Cancel leaves them unchanged.

## 0.14.22 • Fire realm and five support broods

Choose NEW BATTLE, select Ashwing or Inferno, then open FIRE PORTAL / BROODS. Choose a commander, select any of the six creatures and click the color swatch. Original resets that creature. USE BROOD saves the palette and applies the selected brood. Cancel discards unsaved edits. Start a new Standard or Lockdown battle. Choosing a different commander card switches its brood too.

Water, Earth, Wind and Void have roster previews. Void keeps your current commander. Color choices apply to new battles and are stored in each match. Existing saves keep their previous art and rules. New support art is static. Biographies and additional illustrated realms remain pending.

Recruit at the matching node. Energy shares the basic Fire profile and Void shares the basic Earth profile because neither has an active production node. Advanced profiles retain research requirements. Fire retains Ashbellow as its original advanced Fire recruit and also shows its approved design at Wind nodes. No new combat statistics.

## 0.14.21 • Pilot classes

Open NEW BATTLE, choose CREATE PILOTS, then select Assault, Heavy, Sniper or Melee. Pick a face and customize the hair, skin, background and extras. Random look stays within the selected class. SAVE ROSTER keeps your choices, including the last look for each class. Existing saved pilots keep their portraits. Classes affect appearance only.

## 0.14.20 local playtest • Character selection

Open NEW BATTLE. Click a Kaiju card or choose a pilot and then a compatible mech. A gold outline marks each choice. Changing the pilot resets the mech to that pilot's usual frame. You can choose both sides before starting. Pick a side under Standard or Lockdown, or play together on one PC.

CREATE PILOTS edits your saved roster. Choices on the character screen apply to the battle without rewriting that roster. Jackrabbit and Juggernaut use the selected pilot's underlying frame. The four new Kaiju use their corresponding elemental brood rules.

## 0.14.19 local playtest • Commander designs

Choose NEW BATTLE. Click Mech to cycle Original, Jackrabbit and Juggernaut. Click Beast to cycle Original, Stone Titan (Earth), Storm Beast (Wind), Inferno (Fire) and Tentacle (Water). The Kaiju button returns to original broods. Pick a mode under LOCKDOWN BATTLE for the drop ring. Attack with or against a commander to trigger it.

These are visual variants of starting commanders. Your existing pilot or elemental brood supplies the stats and moves. The three static forms follow Mk or evolution stage on the board and cards. Custom paint, equipment and mutation layers are visible on original designs only. Selection is stored per match. Start a new match to see different designs.

## 0.14.18, 2026-12-15: rifles take both hands

- Creator: rifles are two-handed (arsenal items two_handed). Rules.fit_hands drops the shield from any loadout with a rifle (engine spawn, Hangar, saved rosters); default loadouts carry a rifle and no shield. Hangar: picking a rifle takes the shield off, picking a shield takes the rifle off; swords and shields go together. Until the art thread's two-handed stance sprites arrive, rifles keep the one-hand placement.
- Tests: hangar 72, art 447. All 17 suites pass.

## 0.14.17, 2026-12-15: LOCKDOWN TEST + arsenal v2.1

- LOCKDOWN TEST (NEW BATTLE page: TERA vs AI / Kaiju vs AI / 2 Players), from design_notes/LOCKDOWN_BATTLE_SPEC_v0_1.md and ChatGPT's stricter defaults. All rules and numbers in data/lockdown_test.json, PROVISIONAL. scripts/lab/lockdown.gd + main.gd _ld_* + board_view ring/pylons.
  - An attack with or against a commander drops Containment Pylons (placeholder name): radius 3 around the defender, outside darkened, camera fits the ring. Every unit inside is locked in. Sides alternate rounds (max 4); each unit may step up to 2 hexes inside the ring and use one move at range 1-3. Grunt vs grunt stays normal map combat. One lockdown at a time; a unit that fought in one this turn is not pulled into another.
  - Move lists: commanders 3 / 4 / 5 by Stage or Mk (per line), grunts 2; TERA gear adds moves (rifle Precision Shot, sword Blade Rush, shield Guard, backpack Boost Jump, shoulder Barrage); Kaiju chamber mutations add moves (horns Gore, spikes Spine Volley, scars Scarred Rage).
  - RETREAT: pick a rearguard (a commander may volunteer); the others get out once it survives one enemy round. A lone unit cannot retreat.
  - Economy (engine, game.v2): node unit cap 3 (+1 per upgrade, 3 upgrades, max 6, costs 5/10/15) with pips on the map; commanders deploy only from the HQ (Barracks / Brood Nest); Kaiju evolution paid from each commander's own Evolution Biomass (kill unit +3, kill commander +8, eat carcass +3/+8, devour own unit +2; a body never pays twice; Stage II 20, Stage III 40); TERA salvage ripe wrecks (instead of EP harvest) to unlock gear research (6 EP, at the Barracks), researched gear gives its move to every TERA commander.
  - Computer plays its lockdown rounds (steps, best move, retreats when badly behind) and its main turns in the test.
- Arsenal v2.1 (creator approved "Perfect"): assets/arsenal_v21 drawn 1:1 on the v2.1 mechs (arsenal.v21.enabled true), fist redrawn over the grip; 4 swords (Cleaver, Katana, Chain, Plasma) in the hand slot with PLACEHOLDER stats. Hangar weapon rows wrap.
- Tests: run_lockdown_tests (64), run_lockdown_ui_tests (24), art 447. All 17 suites pass.

## 0.14.16, 2026-12-15: v2.1 recut (black outlines back)

- Creator spotted the v2.1 units had lost their black: the art thread's cutter keyed every near-black pixel as background. Recut with edge-connected background only: all units_v21, mechs_v21 (+ mounts_v21.json, arsenal.v21.mounts regenerated) and units_anim_v21 strips recopied; muzzle points and frame times updated from units_anim.json.
- Tests: all 15 suites pass.

## 0.14.15, 2026-12-15: v2.1 TERA support

- Creator approved the v2.1 TERA support redraws: Sentinel (tera_earth_1/2), Bulldog (tera_fire_1/2), Hornet (tera_wind_2) and Neptune Sub (tera_water_2) now use assets/units/units_v21 + units_anim_v21 strips (96 cell, feet 48,93, 1:1, muzzle points from units_anim.json). Old values kept as asset_v1 / *_v1.
- Tests: all 15 suites pass.

## 0.14.14, 2026-12-15: v2.1 unit animations

- The art thread rebuilt idle / walk / attack strips from the approved v2.1 art (assets/units/units_anim_v21, 96 cell, feet 48,93, 1:1, droid muzzle points in 96 space): droids A/B/C, Crusher, Stinger and Tide Serpent animate again. Strip anchors now come from each unit's sprite feet (was fixed at 32,61).
- v2.1 mech bodies are in (assets/units/mechs_v21, arsenal.v21 with per-Mk mounts from mounts_v21.json, scripts/ui/mech_draw.gd _draw_v21, cards too) but switched OFF (arsenal.v21.enabled false): with the old 64-scale weapons at 2x the slimmer v2.1 bodies looked overloaded and shoulder items floated. Turns on when the v2.1 arsenal redraws arrive.
- Tests: art 439. All 15 suites pass.

## 0.14.13, 2026-12-15: v2.1 redraws (droids and Kaiju support)

- Creator loved the art thread's Art Standard v2.1 redraws of current units ("I love it"). Wired, same unit ids: droids A/B/C (tera_droid_a/b/c), Crusher (kaiju_earth_1/2), Stinger (kaiju_wind_2), Tide Serpent (kaiju_water_2) now use assets/units/units_v21/*.png, 96 cell, feet 93, drawn 1:1 (double the old pixel detail). Their old animation strips were made from the old art, so they are paused (kept as sprite.anims_v1 / muzzle_v1) until the art thread rebuilds them from v2.1; the units slide between hexes meanwhile.
- Held: v2.1 mechs (need new weapon mount points for the 128 cell bodies), TERA support redraws (creator hasn't seen them), and the new v2.1 roster units (Juggernaut, Jackrabbit, Angular roster, Stone Titan, Storm Beast, Inferno, tentacle beast: ids, stats and names are the creator's call). Crawler copied but unused.

## 0.14.12, 2026-12-15: main menu v1

- Creator approved the art thread's new main menu ("Yes"; spec docs/art_reference/menu_v1_README.md, mock menu_v1_menu_mock_1280.png). Key art (assets/ui/menu_v1/menu_bg_640x360.png, whole pixels at 2x) with a dark gradient, the KAIJU NOIDS logo, and one column of 9-slice buttons: CONTINUE, NEW BATTLE (gold), LOAD GAME, HANGAR & PILOTS, HOLLOW EARTH, MAP BUILDER, HOW TO PLAY, QUIT.
- NEW BATTLE opens a setup page with today's choices: Pass & Play / vs computer, map, Kaiju brood, CREATE PILOTS, roster and map preview, Back.
- HOW TO PLAY now scrolls and has SETTINGS: hex grid mode, and the developer toggle for the COMBAT LAB buttons (hidden by default; also F9 or double-click the version line).
- Tests: front-end UI 36, lab 48. All 15 suites pass.

## 0.14.11, 2026-12-14: COMBAT LAB (experiment)

- Creator picked "Readability fix, then test all 3" (after asking for Pokemon-style move battles on contact, Age of Wonders-style allies joining). Main menu > LAB A / LAB B / LAB C (+ "You: TERA / Kaiju") plays the same small fight on data/combat_lab_scenario.json (11x7: a small city, a forest, a Fire production node): Ashwing Stage III + Emberkin + Ashbellow vs Atlas Mk III + Assault Tank + Droid B. Normal battles are unchanged; the lab lives in scripts/lab/ and data/combat_lab.json, and never auto-saves.
  - A: today's combat (the control).
  - B: map moves. A commander picks 1 of 4 moves in a panel (Ashwing: Talon Strike r1 +2, Inferno Breath r1-2 + Scorch, Phoenix Dive r2-3 dash +1 cd 2, Solar Eruption hits every enemy around cd 3; Atlas: Piston Fist r1 +2, Rail Rifle r1-3, Shield Charge r2-3 dash +1 cd 2, Missile Salvo r2-3 + splash -2 cd 3). Camera zooms on the clash with a "X used Y!" banner. Allies next to the target add +1 each (max +2). Supports keep their basic attack. Moves per Stage / Mk: 2 / 3 / 4.
  - C: encounter screen. Any attack opens a turn-based screen: attacker and defender plus allies next to each (up to 3 a side) alternate picking moves for 3 rounds or until a side falls; HP, fallen units (remains / Ash Egg) and Scorch go back to the map.
  - The computer uses moves (B) and starts encounters (C) too. ALL moves and numbers PROVISIONAL.
- Tests: new tests/run_lab_tests.gd (46). All 15 suites pass.

## 0.14.10, 2026-12-14: battlefield readability

- Creator playtest: "the hexes are way better but on screen they are very bright and when a certain amount of hexes are displayed they kind of blend together". Values from the ChatGPT review, all PROVISIONAL (ui.grid in prototype_rules.json):
  - Ground tiles 17% darker, 13% less saturated, bevel 60% weaker, baked rim softened (tools/soften_terrain_v3.py, sources kept in docs/art_reference/terrain_v3_tiles_src). Buildings, nodes, set pieces and units keep full contrast.
  - Grid lines are dark and faint (16%); Normal hides them at the 0.5x overview. New GRID setting under the legend (Immersive / Normal / Full, key G), saved in user://settings.json.
  - Move range = soft fill plus one outline around its edge; attack range = subtle red with a clear edge; the selected hex has a strong double outline; stronger unit contact shadows.
- Tests: run_camera_ui_tests 22 (grid setting). All 14 suites pass.

## 0.14.9, 2026-12-14: Kaiju mutations, map tiles v3

- Creator on mutations: "The pieces should be better fitted ... we can change the color of them correct?" Ritual chamber MUTATIONS: horns, spikes, scars (Off / 1 / 2 / 3), art thread's refitted overlays (assets/units/kaiju_v2/mutations/{kind}_s{stage}_{n}.png, full cell, draw order body, scars, wings, spikes, horns; horns grow from the head crest, spikes run down the neck). Each kind has its own colour (horns_color / spikes_color / scars_color) via a 3-stop luminance ramp (KaijuLook.ramp_recolour), saved with the look and drawn in battle. Mutation colour list PROVISIONAL (chamber.colors.mutation, chamber.mutations in prototype_rules.json).
- Creator approved the redrawn map art ("the maps look way better"; remains keep their dirt patch). Wired the art thread's tiles_v3_clean: city blocks + city centre (assets/city), nodes + HQs (assets/structures), remains (assets/remains, wreck_2 now 150 wide), mountain + forest set pieces (assets/terrain/v2). All whole-pixel art drawn 1:1, nearest, anchored bottom-centre so buildings and peaks rise above the hex. Owner-coloured node pads stay under nodes.
- Tests: run_chamber_tests 56. All 14 suites pass.

## 0.14.8, 2026-12-14: Hollow Earth ritual chamber

- Creator: "a hollow earth ritual chamber cave like place where we can customize the kaiju". New main-menu screen HOLLOW EARTH (scripts/front_end/ritual_chamber.gd) on the art thread's ritual chamber backdrop (assets/ui/chamber, 640x360 at 2x): pick a brood and stage, grow another element's wings on it (the bird rig's swappable module, from the approved body / wings layers in assets/units/kaiju_v2/layers), and recolour HIDE, GLOW (flames, lava, water light) and WINGS. BIND THE RITUAL saves one look per Kaiju line (user://chamber/kaiju_looks.json, scripts/ui/kaiju_look.gd), used at every stage in battle and on the unit cards. Looks only, no stats. Colour-only looks keep the animations; new or separately coloured wings draw the standing pose until per-wing animations exist. Colour lists PROVISIONAL (chamber in prototype_rules.json). Horns, spikes and scars wait for mutation overlay art.
- Tests: new tests/run_chamber_tests.gd (26 UI checks). All 14 suites pass.

## 0.14.7, 2026-12-14: Kaiju element effects

- Creator: "we need the different element effects from the different kaiju". Every Kaiju attack now fires its element: a fire, water, wind or earth stream flies from the attacker to the unit it hit, then bursts on impact (art thread fx_v1, 5-frame strips at 2x; data fx in prototype_rules.json). Element = the commander line's element (Ashwing fire, Tidewing water, Galewing wind, Stonewing earth) or the element of a support unit (kaiju_water_2 -> water). Streams mirror for left-facing shots. TERA guns keep their muzzle flashes. Energy and void effects come when those Kaiju exist.
- Tests: run_anim_ui_tests 18 (stream aimed at the target, effect ends, elements per unit).

## 0.14.6, 2026-12-14: Hangar colour schemes

- Creator: "build the hangar and colour schemes for units". Colour schemes recolour the art itself (scripts/ui/paint_swap.gd): ARMOUR replaces the gunmetal grey, STRIPES the hazard gold, LIGHTS the cyan lamps, keeping all shading; "x" keeps the drawn colour. 8 PROVISIONAL presets (TERA Standard, Crimson Guard, Arctic, Jungle, Night Ops, Desert Storm, Royal, Oni White) plus free picks per part (hangar.schemes / scheme_colors in prototype_rules.json).
- Hangar PILOT MECHS tab: a scheme on each pilot's mech and arsenal (stored in the pilot's paint as primary / accent / lights; per-piece tint still works on top).
- Hangar UNIT COLOURS tab: an army scheme per TERA unit type (droids A/B/C, Armored Walker, Assault Tank, Kestrel, Breakwater, Fighter, Warship...; tiers that share art share a scheme), "Use on every unit type", saved to user://hangar/unit_schemes.json and drawn in every battle (board_view.unit_schemes).
- Tests: run_hangar_tests 62, run_hangar_ui_tests 9. All 13 suites pass.

## 0.14.5, 2026-12-14: pilot kit v2, terrain v3

- Pilot kit v2 (creator-approved): 8 hand-made pilot heads with hair and skin recolour ramps, 5 backgrounds and 4 extras (earpiece, scar, bandage, warpaint) in the Pilot Foundry and on every pilot portrait (battle cards, roster, menu). scripts/ui/pilot_kit.gd composes and caches each portrait (mask + percentile luminance ramp, as in the kit's recolor.py). data/pilot_kit_v2.json, assets/pilots_v2. Pilots saved with the old v1 layers get one fixed v2 look from their old values. Known v1 limits: braided looks 3 and 6 recolour only the hair highlights; extras are simple drawings.
- Terrain v3 (creator-approved): the 9 ground tiles are the art thread's clean pixel redraw (64x74 logical at exact 2x, rim and bevel baked in), drawn nearest 1:1. tools/cut_terrain_v3.py, source docs/art_reference/terrain_v3_sheet.png. The mountain and forest set pieces keep the HD v2 art for now.

## 0.14.4, 2026-12-13: speckle-free HD terrain, UniWar-style nodes

- Creator: remove the speckle, look like the original UI mockup. Terrain (9 ground tiles + mountain and forest set pieces) recut with tools/cut_terrain_hd.py: full-resolution cut, 3x3 median, Lanczos to 128x148, light unsharp, anti-aliased hex alpha, thin dark rim (replaces the 2x2 pixelize + hex_rim chain). Node/HQ buildings recut the same way (tools/cut_structures_hd.py). Terrain, set pieces and buildings draw with linear filtering + mipmaps (board_view.tex_smooth); unit sprites stay nearest.
- Creator: nodes need better design, like UniWar. Each node now sits on a hex platform with a thick owner-coloured rim (grey when unclaimed), the building is drawn bigger (smooth scale), and the element letter is replaced by an emblem shield with an element icon (flame, droplet, wind, mountain, bolt, void ring) in an owner-coloured border.

## 0.14.3, 2026-12-13: clean hex edges

- Creator asked for UniWar-level hex polish (option "B now"): the 9 ground tiles in assets/terrain/v2 now take their alpha from a pointy-hex mask (no colour-key speckle holes), with a dark 2 px rim and a 2 px inner bevel lit from the upper left. tools/hex_rim.py runs at the end of tools/cut_terrain_v2.py, so a recut keeps the edges. Set pieces unchanged. Phase 2 (cleaner terrain redraw) is with the art thread.

## 0.14.2, 2026-12-13: unit animations

- All four mech lines (droid, biomech, angular, Atlas) now have Mk I-III idle, walk and attack strips, with mounted items moving with the upper body and a muzzle flash (art thread mechs_v1/anim, awaiting creator OK). Data: arsenal.line_anims.
- Droids A/B/C and the support units (Sentinel, Bulldog, Crusher, Stinger, Hornet, Tide Serpent, Neptune Sub) idle, move and attack from the art thread's units_anim_v1 strips; gun units fire a small muzzle flash. Data: support_stats.<id>.sprite.anims / muzzle.
- Tests: run_art_tests checks every new strip (428 checks). All 13 suites pass.

## 0.14.1, 2026-12-13: evolution cocoon, Atlas animations

- Evolution cocoon (creator ask): while a Kaiju evolves on its nest it is drawn as an egg cocoon for its element instead of its sprite. The egg pulses with element glow, and when the new stage emerges the shell bursts (ring of light plus shards). Data: kaiju_lines.<line>.cocoon_assets, evolution.cocoon in prototype_rules.json.
- PLACEHOLDER cocoon art: 8 pixel eggs (fire, water, wind, earth for Stage II and III) from tools/gen_cocoons_v0.py in assets/units/kaiju_v2/cocoon. Final art to come from the art thread with the same names, cells and feet.
- Atlas Mk I-III idle, walk and attack animations with muzzle flash (art thread, awaiting creator OK), via arsenal.line_anims.
- Tests: cocoon and hatch checks in run_anim_ui_tests, Atlas anim checks in run_art_tests. All 13 suites pass.

## 0.14.0, 2026-12-13: water, wind and earth birds, gray adaptive nodes

- Roadmap v0.14.0 (approved by the creator 2026-12-13).
- **Bird commanders** (scenario kaiju_lines, art = approved kaiju_v2 birds at 96/128/160 px, 3 stages each). Names and powers PROVISIONAL, creator to decide: **Tidewing** (water: amphibious incl. deep water, heals 2 HP per own turn on/next to water), **Galewing** (wind: +1 move, every crossable hex costs 1), **Stonewing** (earth: +2 armor). Data: kaiju_lines.<id>.powers (domain, swim_deep, flat_move, move, armor, hp, tide_regen).
- **Kaiju brood pick** on the main menu (scripts/front_end/brood_pick.gd, remembered in user://settings.json): the chosen bird leads the Kaiju formation with its element as deploy affinity; Ashwing keeps the scenario's own formation.
- **Support units**: the art thread's native redraws (support_v1: crusher, stinger, tide serpent, sentinel, bulldog, hornet, neptune sub, plus crawler) replace the old 256 px drafts and the missing B1 stand-ins, at 2x like mechs and droids. Art awaiting creator OK.
- **Gray adaptive nodes** (PROVISIONAL rules from GAME_DESIGN.md): pay income but produce nothing until attuned; owner attunes to Earth/Fire/Wind/Water for economy.adaptive_conversion_cost (5) and it is ready after adaptive_conversion_turns (1) own turn, no income meanwhile; can be re-attuned for the same price; a capture cancels an attunement in progress; Water needs a shoreline dock. GameEngine.attune_error / cmd_attune, node popup ATTUNE buttons, grey facility + "> ELEMENT" tag on the board, AI attunes to Earth, Map Builder "Gray node" tool, new map **Gray Frontier** (data/gray_frontier_scenario.json).
- **Ashwing animated at all stages**: the art thread's v3 sheets (idle / fly / open-beak blast for Stages I-III) folded in from the v0.10.9 branch (57fff43), in this build's stage_anims schema.
- Tests: tests/run_elements_tests.gd (90: lines, art, 3-stage evolution, each power, brood pick, gray node rules, atomic refusals, AI soaks for every bird on two maps); save round trips now include Gray Frontier.

## 0.13.0, 2026-12-13: TERA TEK Hangar

- Roadmap v0.13.0 (approved by the creator 2026-12-13). New main-menu screen **TERA TEK HANGAR** (scripts/front_end/hangar.gd): pilot list, big empty-hand mech preview at 5x with its arsenal and paint, Mk I-III finish preview, mech line choice within the chassis' weight class, 4 arsenal slots (16 items + None), per-piece paint (mech, backpack, shoulder, shield, rifle; 12 colours), named saved loadouts (Keep / Apply / Delete, up to 8, user://hangar/loadouts.json). SAVE HANGAR writes the pilot roster, so every new battle uses it; Pilot Foundry and Hangar edit the same roster.
- **Stats (PROVISIONAL, creator to decide)**: each item has stats in prototype_rules.json arsenal.items.*.stats. A mech's stats change by its loadout minus its line's standard loadout, so the standard loadouts play exactly like v0.12. Floors: HP 1, ATK 1, ARM 0, MOV 1, RNG 1. Item list: assault rifle +1 ATK; rail sniper +1 RNG; shotgun +2 ATK -2 HP; plasma rifle +2 ATK -1 ARM; buckler +1 ARM; tower shield +2 ARM -1 MOV; spiked ram +1 ARM +1 ATK -2 HP; deploy wall +3 ARM -1 MOV -1 ATK; jump jet +1 MOV; missile rack +1 ATK; power drum +4 HP; shield generator +1 ARM; rocket pod +1 ATK; minigun +1 ATK -2 HP; radar dish detects submerged units 2 hexes; mortar +1 RNG -1 ARM.
- **Unlocks (PROVISIONAL)**: every item and paint colour is available from the start.
- Lines per chassis (data hangar.frames_by_chassis): light = droid, medium = biomech or angular, heavy = atlas. Roster validation rejects a line that does not fit, an item in the wrong slot, or a bad colour.
- Engine: reserve slots carry loadout + paint (build_reserve), commanders get them on deploy (_apply_loadout_stats). Saves keep both. Battlefield draws paint (scripts/ui/mech_draw.gd, shared with the Hangar).
- Tests: tests/run_hangar_tests.gd (50), tests/run_hangar_ui_tests.gd (6 real clicks).

## 0.12.0, 2026-12-13: art wiring and first animations

- Roadmap v0.12.0 (approved by the creator 2026-12-13). Wires the art thread's waiting art.
- **Basic droids A/B/C**: foundry_kit/droids_v1 sprites (assets/units/droids_v1), 64 cell, feet y61, drawn at 2x like the mechs (they were a 1x stand-in of the droid mech line).
- **Emberkin / Ashbellow** (names approved): own 96 px art 1:1 plus idle / walk / attack sheets (assets/units/fire_support_v1, 4 frames each, art thread timings). Data: support_stats.<id>.sprite {cell, feet, scale, anims}.
- **Mech arsenal**: empty-hand mechs (mechs_v1/empty_hands) with arsenal_v1 items at the art thread's mount points; draw order backpack, mech, shoulder, shield, rifle. Each TERA commander gets a loadout (UnitState.loadout). Default loadouts = the art thread's preview loadouts, PROVISIONAL (droid: jump jet, rocket pod, buckler, assault rifle; biomech: power drum, radar, tower shield, rail sniper; angular: shield generator, minigun, spiked ram, plasma rifle; atlas: missile rack, mortar, deploy wall, shotgun). Visual only in this build. Data: prototype_rules.json "arsenal".
- **Ashwing Stage III (fire)**: the art thread's v2 (3-plume tail, open beak while blasting). Moving plays the hover flap lifted 16 px over a shadow; attacking plays the 10-frame fire blast. Data: kaiju_lines.ashwing.stage_anims.
- **Movement**: every visible unit slides from its old hex (0.16 s per hex, at least 0.35 s); attacks play the attacker's attack strip once. Pass & Play never replays the other side's moves (same rule as the floating numbers).
- Tests: tests/run_art_tests.gd (131: every sprite, sheet and item exists at its stated size, loadouts fit their slots), tests/run_anim_ui_tests.gd (6).

## 0.11.0, 2026-12-13: save and resume

- Roadmap v0.11.0 (approved by the creator 2026-12-13). **Auto-save** at the start of every human turn (and after the computer's turn), into its own slot. **Manual saves**: Save button in the top bar, 5 slots, each with SAVE HERE and LOAD. Main menu: **CONTINUE** (newest unfinished save) and **Load game**. A finished battle clears the auto-save.
- What a save holds: terrain (devoured blocks included), nodes and captures in progress, city walls/turrets/Fortress, every unit (HP, Mk tier, Kaiju stage and line, cocoons, Ash Eggs, flight layer, actions used), remains and burning hexes, resources, research, DP reserves and DP spent, the turn and the log. The scenario is saved inside the file, so a custom map edited later still resumes as it was. Balance always comes from the current game files.
- Pass & Play saves load behind the hand-off screen. The computer sides follow the saved mode.
- Code: GameEngine.save_state() / load_state(), scripts/core/save_game.gd (user://saves/*.json, header + base64 state), scripts/ui/save_panel.gd. Version shown on the main menu (project setting application/config/version).
- Tests: tests/run_save_tests.gd (453 checks: round trip of every scenario mid-battle, a resumed battle plays out move-for-move like the original, slot files, damaged and future saves), tests/run_save_ui_tests.gd (14 real-click checks). UI test suites now save into test folders.

## 0.10.8, 2026-12-11: pilot UI

- Creator: better UI design for the pilots.
- **Battle pilot card** is now a dossier: role, callsign, one identity line (affinity, chassis, Mk tier), a segmented HP bar (green / amber / red) with numbers, and stat chips (ATK, ARM, MOV, ACT). Nothing is cut off any more.
- **Pilot Foundry** is an XCOM-style dresser: the portrait is twice as big (128 px kit layers at exactly 2x), the mech shows at exactly 2x, and every look part (background, clothing, face, eyes, brows, hair) is a row of clickable thumbnails showing your pilot with that option, the current one framed in gold. The starting pilot is marked with a play arrow and roster names trim cleanly.

## 0.10.7, 2026-12-11: research skill tree

- Creator: the research tab looked too simple and needed a real skill tree. Research now opens a full skill tree over the battlefield: one column per branch (Earth, Fire, Wind, Water, plus Engineering and City for TERA), tiers top to bottom, circuit lines from each tech to what it unlocks (gold once the parent is researched). Each tech card shows its state: RESEARCHED (gold), READY (cyan), too costly (cost in red) or LOCKED (grey). Click a card to read it in the detail panel (cost, needs, leads to, reason it is blocked), then press RESEARCH. Close with X or the Research button. Rules are unchanged (scripts/ui/research_tree.gd is view only).

## 0.10.6, 2026-12-11: recruit drawer and cleaner squad cards

- Creator: the node drop-down got in the way of the field. The node and unit command panel is now a drawer docked to the right edge. While it is open the battlefield narrows to the space left of it, so the panel never covers a hex, and the clicked hex is scrolled into view.
- Creator: the unit profiles at the bottom were off. Squad roster cards were rebuilt: all four fit, names and status trim cleanly instead of being cut, and each card has an HP bar (green, amber under half, red under a quarter). The pilot card hides its empty portrait frames when nothing is selected. Portraits draw Kaiju art at crisp whole or half scales.

## 0.10.5, 2026-12-11: crisp pixels

- Creator: hexes and units looked blurry. Cause: the camera zoomed by fractions (2.4x) and the window stretched by fractions, so every pixel was smeared across 2 or 3 screen pixels unevenly.
- **Whole-pixel drawing everywhere.** Hexes are now exactly the size of the 128x148 terrain tiles (HEX_SIZE 73.9), so terrain draws 1:1. Camera zoom steps only through whole levels (data: ui.zoom_levels 0.5 / 1 / 2, default 1). The window stretches by whole multiples (stretch scale_mode integer). Board position and unit feet snap to whole pixels. Structures, remains, city blocks and set pieces snap to whole or half sizes.
- **Unit sizes.** Mechs draw at 2x (128 px cell). Basic droids now draw at 1x, so they are smaller than the bigger mechs (stopgap until the art thread draws dedicated droid sprites). Ashwing Stage I / II / III draw 1:1 at 96 / 128 / 160 px, the approved sizes.
- Mouse wheel zooms one level at a time; Home shows the whole map (0.5x).

## 0.10.4, 2026-12-11: bigger hexes for the bigger birds

- Creator: with the new bird sizes the hexes must be bigger. Hexes are now 56 px (were 37), about 1.5x bigger next to the units. The default camera zoom rose to 2.4 (max 4) so units keep their size on screen. A Stage I bird or a mech now fills about one hex, and Stage III spans about one and a half. Scroll or zoom out (mouse wheel, Home) to see more of the map.
- Stage III birds replaced with the art thread's final redraw (full tail fan).

## 0.10.3, 2026-12-11: approved fire bird, Stages II and III

- Ashwing's Stage II and III now use the approved bird rig bases (kaiju_v2: 128 px and 160 px true-pixel cells, feet at y=125 / 157), drawn 1:1 like Stage I so all three stages share one pixel density: 96, 128 and 160 px tall against a 128 px mech. Stage III is a placeholder until the art thread's redraw (the tail fan is cut at the left edge). All four elements are imported for all three stages (scenario kaiju_lines.ashwing.element_variants).

## 0.10.2, 2026-12-11: approved fire bird, Stage I

- Ashwing Stage I now uses the approved bird rig base from the art thread (assets/units/kaiju_v2/ashwing_s1_fire.png, 96x96 true pixels, feet y=93), drawn at whole-pixel scale like the mechs. The water, wind and earth Stage I bases are imported too, ready to become element variants once they are named. Stages II and III keep their placeholders until their bases are drawn.

## 0.10.1, 2026-12-11: bigger hexes and bigger Kaiju

- Creator: bigger hexes so the map detail pops, and Kaiju that grow past the mechs.
- **Battlefield camera.** Battles open zoomed in (hexes 1.6x the whole-map size, data: ui.board_zoom). Mouse wheel or + / - zooms (1.0x to 2.6x), left-drag or middle-drag scrolls, WASD / arrows scroll, Home shows the whole map. A click is a press and release without a drag. The map never scrolls past its edges. Your commander is brought into view at the start of your turn, and roster cards and the minimap scroll to what you pick.
- **Ashwing sizes per stage** (scenario kaiju_lines.ashwing.stage_draw_px = 104 / 150 / 200): Stage I keeps the 0.10.0 on-map size, Stage II is bigger, Stage III towers over a mech. Placeholder art was recut so each stage fills its canvas.
- New test suite tests/run_camera_ui_tests.gd (real mouse wheel, drag and clicks).

## 0.10.0, 2026-12-11: Fire Kaiju, the Ashwing Brood

- **Ashwing** is now the Kaiju's fire commander (it replaces "Brood Titan A"). It is the fire version of the bird rig. Placeholder battle sprites come from the Foundry kit Ashwing sheet (tools/cut_ashwing_v0.py) until the art thread draws stage I-III battle art.
- **Kaiju evolution** (Stage I -> II -> III): a Kaiju commander on its own HQ nest pays 10 then 16 Biomass (no research) and becomes a cocoon for one of its turns: it cannot move, attack or retaliate, and its armor drops to 0. It bursts out at the start of the turn after, with +16 HP / +2 ATK / +1 ARM (Stage II) or +32 / +4 / +2 (Stage III) over Stage I. Same name at every stage. Sprite grows with the stage. The button is under SUPPORT, like the mech hangar.
- **Scorch:** Ashwing and the fire units set the hex they attack burning until their side's next turn. An enemy surface unit that is not fireproof takes 2 burn damage when it starts its turn there or walks in. Fire units are fireproof.
- **Rise from ash:** the first time Ashwing dies it collapses into an Ash Egg (10 HP, armor 0, cannot act or capture) on the same hex. If the egg survives to the start of its side's 2nd turn after, Ashwing hatches there one stage lower (never below Stage I) at half health and can act. Smash the egg and Ashwing is gone for good (big carcass). Once per battle.
- Fire node units renamed (proposed names, pending the creator): **Emberkin** (range-2 sap spitter, was "Flame Beast") and **Ashbellow** (indirect siege, range 2-3, was "Bombardment Beast"). Both scorch and are fireproof. Stats unchanged; sprites are still the draft crawler.
- The computer Kaiju now also walks its commander home to evolve when it has the Biomass.
- New test suite tests/run_fire_tests.gd.

## 0.9.2, 2026-12-11: Hives heal Kaiju

- Andre: Hives now heal too. At the start of the Kaiju turn, every Kaiju unit inside a Hive regains 2 HP (up to full), on top of the +2 damage when fighting there. The Fortress keeps repairing TERA units. Kaiju profit from cities by devouring blocks.

## 0.9.1, 2026-12-11: Fortress approved, with DP switching

- Andre approved the Fortress with one change: a Fortress city pays no resources at all (no city income, no income for units standing on its blocks). In exchange it buffs units: it repairs your units on its intact blocks by 2 HP each turn.
- Once a Fortress has been built, you can tear it down back into a paying city for 1 DP, and turn it back into a Fortress for 1 DP (no EP), as often as you like. Buttons are on the city center popup.
- Kaiju still earn from cities only by Devour, and get their buffs in Hives (unchanged).
- The computer opponent builds walls and turrets but leaves Fortress decisions to players.

## 0.9.0, 2026-12-11: approved mech battle sprites

- Andre approved the art thread's 12 battle sprites (assets/units/mechs_v1): droid (light), biomech and angular (medium), Atlas (heavy), each in Mk I, Mk II and Mk III finish. 64x64, drawn at exact x2 zoom with nearest filtering, feet on the hex.
- TERA commanders use their roster slot's line (Vanguard biomech, Bastion angular, light pilots droid; otherwise light = droid, medium = biomech, heavy = Atlas). Finishing a Mk upgrade in the hangar swaps to the next Mk sprite, replacing the old brightness glow.
- Basic Droids A/B/C use the droid Mk I sprite. Roster cards and the Pilot Foundry show the same art.

## 0.8.4, 2026-12-11: attack twice

- Andre's call: a unit spends its 2 actions as move + attack, or attack twice (max_attacks_per_turn 2). Still one move per turn; retaliation is still once per round.

## 0.8.3, 2026-12-11: Fortress Repair Network

- City Fortress, as proposed by ChatGPT's Game Design Bible (pending Andre's approval): research Fortress Engineering (10 EP, after City Defense Grid), then build it at your city center for 12 EP. It needs Walls, Turrets and at least 3 intact blocks, and can't be built on a Hive.
- At the start of your turn, after the turrets fire, it repairs each of your units standing on an intact block of that city by 2 HP, up to full health.
- It goes offline while the center is lost or contested, the city is a Hive, or fewer than 3 intact blocks remain. Rebuilding blocks brings it back without paying again. A green cross by the city center shows it (grey when offline).
- The Game Design Bible in ChatGPT is now updated to v0.8.2 with every mechanic so far.

## 0.8.2, 2026-12-11: rebuilding costs DP

- Andre's call: rebuilding a devoured city block costs Deployment Points, not EP (1 DP per block, provisional). Spent DP is gone for the battle, so each rebuild leaves less room to deploy reserve commanders. The top bar's Deployment counter includes DP spent on rebuilding.

## 0.8.1, 2026-12-11: city rebuild, walls, turrets and the Kaiju Hive

### Added (Andre's city mechanic, provisional numbers)
- Units can now stand on intact city blocks (move cost 2, urban cover, still block line of sight). A TERA unit standing on an intact block earns +1 EP a turn. Devoured blocks earn nothing.
- Rebuild: a TERA unit next to a devoured block of a city TERA holds can rebuild it from SUPPORT for 6 EP and one action.
- City upgrades (TERA, Polytopia-style): research Urban Fortification (5 EP), then click your city center to build City Walls (8 EP: TERA units inside the city get +2 cover, gold wall line on the map). Research City Defense Grid (8 EP) to build Defense Turrets (10 EP, needs walls): at the start of your turn they hit every enemy inside the city for 3.
- Kaiju Hive: devour every block of a city and it becomes a Hive (red tint). Kaiju attacking from inside a Hive deal +2 damage, TERA earn nothing from it and cannot fortify it until they rebuild a block.
- The AI rebuilds and fortifies cities it holds.

## Front end 1, 2026-12-11: new main menu, Pilot Foundry, Map Builder

Built on top of 0.8.0. Version number to be set when merged with the Milestone B line.

### Added
- **New main menu** (scripts/front_end/menu_screen.gd): kit-styled Pass & Play and vs-computer buttons, map picker (built-in maps plus your saved maps), a live preview of the chosen map, your TERA roster with portraits, How to Play, and the ways into the two new tools.
- **Pilot Foundry** (CREATE PILOTS): build a TERA roster of up to 6 human Oni pilots. Each has a callsign, an Oni classification from CANON (Young Soul, XP, Archer, Broken M, Full Oni; lore only, no stat effect yet), a Mark of the Oni attribute, a portrait from the Foundry kit layers (background, clothing, face, eyes, brows, hair), a chassis class (sets DP, stats and deploy cost) and a deployment node type. Exactly one pilot starts on the field; the roster must fit the 6 DP cap (checked by the battle engine's own formation rule). Saved rosters replace the Four Horsemen in every new battle and the battle HUD shows each pilot's chosen face.
- **Map Builder** (MAP BUILDER): paint 12 terrain types (drag to paint), place Earth/Fire/Wind/Water nodes with an owner, place both HQs, erase with right click, undo with Ctrl+Z, sizes 12x8, 16x10 and 20x12, start blank or from the standard map. A live checker explains what to fix, places each side's starting commander and scout next to its HQ, gives every Water node a dock, and makes sure each side can walk to a neutral node. Save, load, delete (two clicks) and play your maps straight from the builder or from the main menu.
- Mechs in the Foundry show the battlefield TERA sprite. Part swapping waits for the Hangar screen, per the 2026-12-11 decision (one whole sprite per mech on the battlefield; parts drawn per size class at native size).
- data/pilot_options.json: classifications, attributes, portrait and mech choices, editable.
- Saves go to Godot's per-user folder (user://pilots, user://maps), written to a temp file first and renamed into place.

### Tests
- New tests/run_front_end_tests.gd (headless): 100 checks for rosters, map checks, saving and playing custom maps.
- New tests/run_front_end_ui_tests.gd (real clicks in a window): 33 checks covering the menu, Pilot Foundry and Map Builder end to end, including starting a battle with the saved roster and on a built map.
- Existing suites still pass: 4,150 rules checks and 40 UI checks.
## 0.8.0, 2026-12-11: decaying remains

### Added
- Andre's decaying remains (2026-12-11): a destroyed unit no longer vanishes. A Kaiju leaves a carcass, a TERA unit leaves a wreck, on the hex where it fell. Each round it decays a stage (fresh, rotting, then skeleton or stripped frame) and a tag on the map counts down the rounds.
- It can only be used from the 3rd round after death (provisional: 3 rounds, +1 per Mk tier). Either side can use it, so a body becomes a contested objective.
- From SUPPORT, a unit next to or on a ripe body can Harvest it (Kaiju side gets Biomass, TERA side gets EP; commander bodies 8, other units 3) or feed on it: Kaiju heal from carcasses, TERA units repair from wreck scrap (commander bodies heal 8, others 4). Each costs one action and uses up the body.
- Click an empty body hex to see what it is and how many rounds are left. The AI uses bodies too (heals when below half health, otherwise harvests).
- Remains art cut from ChatGPT's Combat FX & Remains kit (tools/cut_remains_v1.py into assets/remains).
- Not yet: a dedicated TERA medic unit. For now any TERA unit can repair from scrap.

### Tests
- New rules tests: decay stages, no use before ripe (failed commands change nothing), harvest income for either side, Kaiju feed / TERA repair. Real-click UI test: 40 of 40.

## 0.7.1, 2026-12-11: Basic Droids

### Added
- Basic Droid line (Andre, 2026-12-11): common pilotless TERA grunts, buildable at every node except Water, alongside the Armored Walker. Scout Droid (A) HP 10 ATK 3 ARM 0 MOV 4 RNG 1, 3 EP; Line Droid (B) HP 14 ATK 4 ARM 1 MOV 3 RNG 1-2, 4 EP; Bulwark Droid (C) HP 20 ATK 5 ARM 3 MOV 2 RNG 1, 6 EP. 2 actions, capture nodes, hit ground units. Names are placeholders. Sprites are the assembled Frame A/B/C art until the art thread's battle sprites arrive.
- Not yet: Frame A's "sees submarines 2 hexes away" head perk.

### Tests
- 54 rules tests pass (new: droid rosters per node, recruit and stats). Real-click UI test: 40 of 40.

## 0.7.0, 2026-12-11: cities, Crowns and Kaiju Devour

### Added
- City Siege test map (pick it with the map button on the main menu): an 18x11 battlefield with a 37-hex city in the middle (radius-3 hex, the closest hex shape to Andre's 36), streets you can move through and intact blocks that block movement and sight.
- City center: captured like a node (stand on it until your next turn). Worth one Crown, pays city_income (4, provisional), produces no units. Crowns now count nodes plus cities as Andre defined.
- Kaiju Devour (Andre's pick, 2026-12-11): a Kaiju commander next to an intact block can devour it from SUPPORT for +5 Biomass (devour_district_income) and one action. The block becomes devoured ground (crystal growth over rubble: passable, slow, no cover) for the rest of the battle. The AI Kaiju does it too.
- City art from ChatGPT's City & Infrastructure kit and the Crown city node (tools/cut_city_v1.py into assets/city): four block styles, each with intact, ruined and devoured looks.

### Fixed
- Twin Shores no longer inherits the standard map's mountain art.

### Tests
- 53 rules tests pass (new: city capture, Crown and income; devour rules and atomic failures; AI soak on the city map). Real-click UI test: 40 of 40.

## 0.6.1, 2026-12-11: node buildings and HQs

### Added
- Node and HQ buildings from ChatGPT's "Production Nodes, HQ, Hives, Portals" sheet (docs/art_reference/structures_v1.png, cut by tools/cut_structures_v1.py into assets/structures): a TERA facility and a Kaiju growth for each of the six elements, the TERA HQ citadel and the Kaiju hive. A node shows its owner's version; an unclaimed node shows a dimmed TERA facility. Element badge and owner ring stay on top.
- ChatGPT's other world sheets (environment, city districts, city infrastructure, combat FX and remains) saved under docs/art_reference/world_kit for the next steps.

### Tests
- 50 rules tests and 40 UI checks pass.

## 0.6.0, 2026-12-11: seamless terrain v2 and the giant mountain

### Added
- Andre-approved seamless terrain (ChatGPT sheet at docs/art_reference/terrain_v2_seamless.png, cut by tools/cut_terrain_v2.py into assets/terrain/v2): plains, forest floor, hills, desert, shallow water, ocean, volcanic, hive, urban ground. No tile borders; hexes are drawn slightly oversize so neighbours blend.
- Ghost hex grid drawn over the whole map, including over set pieces.
- Multi-hex set pieces (map "set_pieces" in scenario data): one painting stretched over its hex footprint. The standard map now has one 6-hex mountain massif (bottom middle) in place of three lone one-hex mountains; the other two lone mountains became hills. Forest grove art (7 hexes) is cut and ready for maps that have a grove.

### Changed
- Standard map terrain: see above. Line-of-sight test now uses the massif.

### Tests
- 50 rules tests pass (new: set pieces only cover their terrain, every mountain hex belongs to a massif, no node on the mountain). Real-click UI test: 40 of 40.

## 0.5.0, 2026-12-11: approved UI Component Kit v1 in the HUD

### Added
- ChatGPT's UI Component Kit v1 (approved by Andre 2026-12-11) cut into 39 pixelized pieces in assets/ui/kit_v1 (master sheet: docs/art_reference/ui_component_kit_v1.png, cutter: tools/cut_ui_kit.py).
- Command bar uses the kit's cyan/gold frame with the gold wing emblem, cyan plates for Turn, Crowns, Research, Log, Menu, a gear plate for EP (TERA) or hex-cluster plate for Biomass (Kaiju), and the gold END TURN button with a glow on hover.
- Action bar uses the kit icon tiles (move, attack, skill, radar, support): normal, glowing when hovered or switched on, grey when locked. Names stay under the tiles; tooltips explain each.
- Gold-trim panels for the pilot card, objectives, log and every popup; kit rows (glowing when picked) for recruit rows and roster cards; minimap frame with compass; tick/cross tiles for CONFIRM/CANCEL; crown, node and player icons in the legend and Crowns counter.
- All text, numbers and HP stay live; nothing is baked into the art.

### Not used from the sheet
- The red Kaiju silhouette icon (too close to a famous film monster); replaced by an original three-claw-slash icon.
- The unit card with a baked HP bar (HP must stay live numbers).

### Tests
- 49 rules tests pass. Real-click UI test: 40 of 40 (kit pieces check added).

## 0.4.0, 2026-12-11: pilot HUD (toward Andre's "Tokyo Blockade" mockup)

### Added
- Pilot card (bottom left): human Oni pilot portrait built from the Foundry pilot kit layers, name, affinity, chassis, Mk tier badge, mech picture, HP and stats as numbers. Kaiju commanders show their sprite and a STAGE badge; other units show their sprite.
- Action bar: MOVE, ATTACK, SKILL (locked until skills exist), RADAR (toggles the enemy threat zone), SUPPORT (Land/Take off, Upgrade, Wait, Info).
- Squad roster strip: one card per commander with portrait, mech, HP or reserve cost or LOST; click a card to select that commander.
- Command bar: logo, battle name and player, Turn box, resource, Crowns (nodes plus cities held; no map has cities yet), Deployment DP, Research, Log, Menu and a gold END TURN.
- Objectives panel (top left), ticked live: capture the enemy HQ, secure half the nodes, keep all commanders operational.
- Legend and a clickable minimap (bottom right).
- Map: MK / STAGE badges over commanders, dotted path preview to the hovered blue hex, RADAR threat outlines.
- Mk II mechs draw brighter and Mk III with a gold glow until per-tier armor art exists.
- Pilot portrait and mech part layers (Foundry kit v0.1) added under assets/pilots and assets/mechs.

### Tests
- 49 rules tests pass. Real-click UI test: 39 of 39 (pilot card, action bar, SUPPORT menu, roster, Crowns, RADAR on/off added).


## 0.3.1, 2026-12-10: new battle UI (popups instead of the side panel)

### Changed
- The right-hand side panel is gone. A slim top bar shows the player, turn, resources, Research, Restart and Menu. A slim bottom bar has Log & Roster, hints and messages, CONFIRM/CANCEL while attacking, and END TURN.
- Clicking your unit opens an action popup at the far edge of the map: Move, Attack (with damage and hit-back preview), Land/Take off, Upgrade, Wait, Info. Unavailable actions stay visible and say why.
- Clicking your node opens a recruit popup with Units and Commanders tabs. Picking a row only highlights it; the RECRUIT / DEPLOY button buys.
- Attacks need CONFIRM, so a stray click never starts a fight.
- Health bars are replaced by HP numbers. Damage floats up as a red "-N", healing and upgrade gains as a green "+N HP".
- Close a popup with X, Esc or right-click. Popups, previews and numbers are cleared before the Pass & Play handoff.
- Colors follow the official style sheet Andre locked (docs/art_reference/official_style_sheet_v1.png): near-black panels, hazard gold for TERA, crimson for Kaiju, cyan for information.
- Upgrade button now spells out the timing (this turn ends, next turn in the hangar, back the turn after) and shows before/after stats. The install timer field is now `tera_install_turns`.

### Added
- "Wait" command (gives up the unit's remaining actions).

### Tests
- 49 rules tests pass (4,308 checks). Real-click UI test: 35 of 35, now covering the unit popup, the recruit popup (pick then RECRUIT), closing by X and right-click, and attack preview then CONFIRM with a floating damage number.


## 0.3.0 (Milestone B2), 2026-12-10: TERA mech upgrades in the HQ hangar

### Added
- Engineering tiers for TERA commander mechs: Mk I -> Mk II -> Mk III. Mechs are upgraded, never evolved.
- Two new TERA research items, "Mk II Engineering" (6 EP) and "Mk III Engineering" (10 EP, needs Mk II). Research unlocks the tier for your whole army but upgrades nothing by itself.
- "Upgrade to Mk II/III" button on a selected TERA commander. It only works on your own HQ, with an action left, the research done and enough EP (10 for Mk II, 16 for Mk III). Disabled buttons say why.
- The hangar: the mech pays once, its turn ends, it sits out its next own turn (cannot move, attack, retaliate), and rolls out at the start of the turn after with +4 HP / +1 attack / +1 armor per tier. Max HP and current HP rise by the same amount, so damage taken is kept.
- Board tags: "HANGAR n" under a mech being upgraded, "MKII"/"MKIII" next to an upgraded mech.
- The computer TERA buys engineering research after its opening and upgrades a mech that is home with spare EP.

### Tests
- 48 rules tests pass (4,302 checks with Godot 4.7.2; the count varies with the AI soak length). New: upgrade rejections are atomic, timer and stat changes in both seat orders, destruction in the hangar, canon and AI checks, plus the design team's two B1 regressions (retaliation refresh in both seat orders and recruits; Twin Shores map conventions).
- Real-click UI test: 25 of 25 pass, now including clicking "Upgrade to Mk II" on the HQ.


## 0.2.1 (Milestone B1.1), 2026-12-10: matched to the design team's B1 handoff

### Changed
- Movement now uses the creator-approved B1 rules: terrain costs (forest/hills/rubble 2, mountains and buildings block), friendly pass-through, no enemy units sharing a hex on any layer, flyers cross anything.
- No hard cap on support units.
- Basic Wind/Water units are now the handoff's Skyscout, Shoalfin, A-7 Kestrel and P-4 Breakwater with their experimental stats and costs. Units have their own action counts (Kestrel and Breakwater 2, Skyscout and Shoalfin 1).
- Water nodes are back on land and launch boats at a dock hex in the water (anchor marker). The harbor terrain is gone.
- Combat: weapon layer permissions, minimum range, line of sight (mountains and buildings block direct fire), and one retaliation per round with no chains. Siege units never retaliate.

### Added
- Landing and take-off for the Skyscout (1 action each); landing on a node starts a capture, taking off cancels it.
- New terrain: shallow water, hills, rubble, intact building.
- Twin Shores test map, picked with the new "Map:" button on the title screen.
- Scenario files can build on a base scenario (`"base"` key).
- `docs/DECISIONS.md` lists what came from the ChatGPT design project and what still needs the creator.

### Tests
- 41 rules tests pass (2,076 checks with Godot 4.7.2; the count varies with how long the AI soak match runs).
- Real-click UI test: 20 of 20 pass, now including the Map button and landing a Skyscout by clicking "Land here".


## 0.2.0 (Milestone B1), 2026-12-10: air, sea and research

### Added
- Movement layers: air, surface and submerged. One unit per layer per hex. Movement domains (land, amphibious, naval, submarine, air) decide which terrain a unit may enter. Rules live in `data/prototype_rules.json` under `layers`.
- Wind production: Fighter / Recon Drone (TERA) and Flying Predator / Aerial Scout (Kaiju) launch into the air layer at an owned Wind node.
- Water production: Submarine / Warship (TERA) and Sea Serpent / Amphibious Hunter (Kaiju) launch at an owned Water node, which now sits on a new **harbor** terrain on the coast.
- Detection and targeting: submerged units are hidden unless an enemy detector is within range, are revealed for a turn after attacking, and can only strike targets on water tiles. Each unit lists the layers it can hit; attacks on other layers are rejected by the engine.
- Research tree (`research.techs` in `data/prototype_rules.json`): basic research per element (+1 income per node of that element), advanced research unlocks the second unit. Paid with EP/Biomass. Kept when nodes are lost.
- Stats for all eight air/sea units and the four advanced Earth/Fire units in `data/milestone_a_scenario.json`.
- Map: the north edge is now open sea linking both sides, a second harbor (Kaiju side) and a second Wind node (TERA side).
- UI: Research panel, richer node recruit menu (stats, role, layer), attack buttons for every valid target, click again to cycle units on a shared hex, air/sub drawing, harbor marker.
- The battle log hides hidden units from the other side (private log lines).
- The computer opponent researches, builds air and sea units, and hunts with units that cannot capture.

### Tests
- 7 new rules tests (harbors, air production, sea production and movement, layer targeting, hidden submarines and detection, fliers do not capture, research). 29 tests pass with Godot 4.7.2.
- The real-click UI test now also opens Research, buys research, builds a flier at a Wind node and cycles units on one hex: 16 of 16 checks pass.


## 0.1.2, 2026-12-10: map clicks fixed

### Fixed
- Units, nodes and hexes on the map could not be clicked (buttons still worked). The full-screen root Control was catching every mouse click before the map saw it. The map area is now a Control that receives clicks directly, and the root screen ignores the mouse.

### Added
- `tests/run_ui_tests.gd`: sends real mouse clicks through the window (menu, handoff, select, move, inspect enemy, open node recruit list, End Turn). It failed on the old build and passes now. Checked at 1280x720, 1600x900, 1024x768 and 1920x1080 windows with Godot 4.7.2: 9 of 9 checks pass at each size.

## 0.1.1, 2026-12-10: moved to Godot 4.7

### Changed
- Project now targets Godot 4.7 (`config/features` 4.7), re-imported with Godot 4.7.2 stable.
- Asset `.import` files regenerated by 4.7.2, and the per-script `.gd.uid` files that Godot 4.4+ creates are now committed.
- README and RUN_GAME.md now give Godot 4.7.2 as the tested version.

### Checked with Godot 4.7.2
- No code changes were needed. The headless test suite passed: 22 tests, 1,683 checks, 0 failed.
- The rendered UI smoke test (random clicks in all three modes) ran with no script errors.

## Milestone A (0.1.0), 2026-12-10

First playable build of KAIJU NOIDS: THE GREAT SURFACE WAR in Godot 4 with typed GDScript.

### Added
- Godot 4 project (`project.godot`, `scenes/main.tscn`), 1280x720 landscape, pixel-art friendly filtering.
- Fixed 12x8 hex battlefield built from `data/milestone_a_scenario.json` using the kit's draft terrain and unit art.
- Rules engine (`scripts/core/game_engine.gd`) kept separate from the screens. Every action is validated before anything changes.
- Two HQs, one owned starter Earth node per side, and neutral Fire, Earth, Wind and Water nodes.
- Node capture: hold a node until your next turn. Leaving or dying cancels the capture. Enemy units contest a node, which stops its income and production.
- Income once per own turn from owned, uncontested nodes (EP for TERA, Biomass for Kaiju). No income on each side's first turn.
- Recruitment only at an owned, compatible, vacant, uncontested node. One unit per node per turn, support cap, and no HQ spawning. New units cannot act until their next turn.
- Earth and Fire basic support units per faction. Wind/Water units are shown locked (Milestone B). Advanced units are shown as requiring research.
- DP commander rosters. TERA "Four Horsemen" (2 medium + 2 light, 6 DP), Kaiju "Twin Brood" (2 medium, 6 DP). One commander and one scout start on the map. The rest wait in reserve and are paid for at an Earth or matching-affinity node.
- Combat: 2 AP (one move, one attack), damage = attack - armor - cover (forest/urban), minimum 1, range checks, no friendly fire.
- Win by holding the enemy HQ for a turn, or when the enemy has no commander and no way to deploy one.
- Pass & Play with a private handoff screen that hides the board, panel and log between turns.
- Simple computer opponent that uses the same commands as a human.
- Restart and main menu buttons.
- Headless test suite (`tests/run_tests.gd`) covering the Milestone A acceptance list.
- Kit documents in `docs/`, kit art in `assets/`, provisional decisions in `docs/DECISIONS.md`.
