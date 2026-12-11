# KAIJU NOIDS — agent instructions

## Goal
Build a genuinely playable, original 2D turn-based tactical strategy game in Godot 4.x, desktop/Steam first, landscape touch-friendly UI. Owner is a first-time developer. Favor small working builds over a vast speculative architecture. Read `docs/GAME_DESIGN.md`, `docs/CANON.md`, `docs/IMPLEMENTATION.md`, `docs/ART_DIRECTION.md` and `data/prototype_rules.json`.

## Authority
Latest creator corrections in this handoff supersede older browser prototypes, starter-kit mechanics and conflicting old Saga Bible text. CANON.md governs story/visual identity. GAME_DESIGN.md distinguishes creator decisions, proposed tuning and open questions. JSON is provisional tuning only; edit data rather than hardcode. If documents disagree, prefer locked creator rules and log the discrepancy. Do not invent canon. Do not silently expand scope.

## Non-negotiables
- Node ownership is the recruitment and recurring-income backbone. Every purchased support unit is produced ONLY on an owned, compatible, vacant production node. HQ alone cannot spawn arbitrary units. Starting units are scenario grants, not recruitment.
- Each node has a small elemental roster; any faction can conquer any node and access its corresponding roster. Fixed elements stay fixed, gray adaptive nodes may be converted. No flying/underwater support without Wind/Water node respectively; inherent commander powers are independent.
- DP budgets reserve commander roster, not instant deployment. Only one TERA mech initially active; other preassigned pilot/mech pairs require resources and an eligible node to enter. No army of free initial support units. Initial scout/Kaiju grant is a documented provisional interpretation.
- Primary resources: Biomass for biological faction, Engineering Points (EP) for TERA; Crowns historical term/funding flavor for now. Node income occurs once at turn start; no separate research currency in baseline. No negative balances or duplicated purchases.
- Kaiju have three normal evolution stages; stage, size and legacy rank are separate. TERA machines have chassis classes and engineering upgrades; NEVER biological evolution. True four-phase bio-organic Kaijunoids are a story exception, not a normal roster. Human Oni are not Japanese demons.
- Every permanent Legacy perk has a mandatory, visible drawback. Legacy-only permanent character archiving after successful full campaign. Ordinary mode cannot commit earned character power.
- Pass & Play local and single player; no networking in first release. Private handoff screen, no hidden-information leaks. Original IP; do not copy commercial game assets.
- Zamba is never a Kaiju; his forced Hollow Earth transformations cause war. Yahvey is never defeated by military during Forty Days of Ruin; finale is survival, not killing him.

## Workflow
Use typed GDScript and a deterministic authoritative rules engine separate from view. Implement milestones in order, preserve stable IDs and data-driven rules. Add tests for every critical rule. Run Godot headless tests when engine available; record actual commands/results. Maintain a changelog and novice run instructions. Never claim completed runtime tests if unavailable. Do not auto-install, publish, buy assets, send external data, or change unrelated files. Make local checkpoints if authorized. Begin with milestone A and get a playable build before attempting future features.


---

# Game Design Bible | v0.4

## Identity and experience
KAIJU NOIDS: THE GREAT SURFACE WAR, Planet 111 Studio. Original tactical strategy set before Paradise Found. Inspiration: UniWar readability/hex combat, Polytopia territory and research, XCOM roster and global map, Age of Wonders 4 persistent legends, roguelite choices, Digimon/Coromon evolution/pixel art, colossal monster cinema. Borrow design principles, not protected assets or characters. Player fantasy: coordinate multiple specialized TERA pilots to stop one giant, or become the giant. Fast readable turns, meaningful map control, spectacle without tedious micromanagement. No online multiplayer planned for initial release.

## 1. Core match loop (creator rules)
Scout -> occupy contested production node -> survive until next own turn -> capture -> generate recurring faction resources -> research when required -> produce at compatible owned node -> move newly produced units away -> expand, evolve or deploy reserves -> win. Capture is faction-agnostic. A node can change hands; original fixed element remains. No rewards merely for walking across a site. Select node itself to show recruit menu. The node is the spawn position, not an arbitrary map tile or generic HQ. A vacant matching layer is required; if blocked, reject purchase with explanation. Newly produced units cannot act until their next own turn (proposed pacing); limit one production per node per own turn (proposed anti-spam rule). Enemy occupation contests production immediately; ownership changes on next qualifying turn. Income credited after resolving captures once each turn. Nodes under enemy occupation cannot produce or pay income. A faction with zero nodes can still move existing units and capture a new one; no spontaneous recruits. Protect core starting positions and keep an achievable capture path.

## 2. Resource economy and deployment
**Biomass** for Kaiju, **Engineering Points (EP)** for TERA; same economic role. Crowns are earlier terminology; use EP for this implementation, not a second currency. Owner explicitly says nodes produce resources. Earlier no-node-income rule is obsolete. City development/income remains a planned supplement; test node-only baseline first to avoid obscuring the core loop. Research, recruit, reserve deployment, conversion, evolution/upgrades all spend primary currency. Kaiju can manually devour urban districts once for immediate Biomass, destroying future district value; infestation is an alternative sustainable strategy later. No free recruitment by buttons anywhere on the map.

Initial force: one active commander and one scout each, provisional reading of 'one unit, one scout' and 'only one mech'. Initial grants are not purchased. Titan may brood and only scout is active until awakening. Each side starts with one owned production node (proposed to prevent deadlock) plus HQ for upgrade/barracks. HQ not a production node unless explicitly flagged as one, and never unrestricted. Kaiju receive slightly more Biomass than TERA EP (test values). Preselect pilot/mech pairs and Kaiju commanders using DP; reserve entries are not units on board. Spend currency at owned, appropriate node to deploy a reserved pair/Kaiju; require vacant legal tile, valid reserve slot and no previous deployment of same unique commander. Reserve cost based on size/chassis, no new pilots from thin air. Cloning commander-tier Kaiju later requires unlocked trait, Biomass and remaining DP; ordinary biological units are not commanders. DP remains committed to roster during match, so deaths do not create unlimited clone loops. Proposed starter DP=6; TERA Light 1, Medium 2, Heavy 3; Kaiju Small 2, Medium 3, Large 4, Colossal 6. Examples: four pilots (two light, two medium), three medium, two heavy, or 1/2/3; three small Kaiju, two medium, large+small, or one colossal. Configurable battle scales later. Ordinary support cap independently configurable; no implicit army doubling until tested. Reserve access shouldn't let unfielded units prevent a match ending forever: defeat when HQ lost or no active/eligible pending commander and no legal route to deploy a reserve. Exact reserve defeat policy is a testable provisional rule.

## 3. Node roster
Keep roster simple: two support types per element per side for full initial content (12 per side), not dozens of redundant units. Implement Fire, Wind, Water and one land-capable starter node first; add Earth/Energy/Void in subsequent milestone. All factions may capture all nodes. Node production roster depends on ownership, not original manufacturer. Fixed colored nodes keep element. Gray adaptive nodes can be assigned an element after capture by spending resources; reconfiguration later with cost/delay; no income during conversion (proposed). Permanent megacity nodes may eventually have elite exclusives, not baseline. Owner's phrase 'any unit can be produced by any node' is interpreted as any faction can use any captured node and eligible compatible units appear there, NOT arbitrary cross-element production; flag for Andre if different. Reserve commander eligibility is a provisional neutral rule: compatible terrain and element affinity or Earth/neutral logistics node; never bypass required nodes.

| Element | Kaiju draft unit names | TERA draft unit names | Role |
|---|---|---|---|
| Fire | Flame Beast, Bombardment Beast | Assault Tank, Heavy Artillery | Siege/ranged assault |
| Water | Sea Serpent, Amphibious Hunter | Submarine, Warship | Naval/submerged, sonar |
| Wind | Flying Predator, Aerial Scout | Fighter, Recon Drone | Air/radar |
| Earth | Armored Beast, Burrower | Armored Walker, Tunnel Vehicle | Defense/dig/seismic |
| Void | Phantom Beast, Void Walker | Stealth Interceptor, Dimensional Detector | Concealment/void |
| Energy | Regenerator, Energy Absorber | Repair Vehicle, Energy Artillery | Sustain/energy |

Names are placeholder gameplay roles, not canon species. Research should unlock advanced second unit; basic first unit available upon capture, no extra tech gate for the simplest scout loop. Water-only units require a legal water/coastal production cell; use compatible node terrain and layer validation rather than spawning remotely. Air units may spawn directly in air at their Wind node once layer mechanics are implemented.

## 4. Tactical map and combat
Continuous-looking 2D pixel art, hidden pointy-top axial hex grid, XCOM-style selection/path overlay. Independent movement range, attack range, elevation/cover and occupancy. Two AP per unit per turn, one move and one attack by default (proposed; ability exceptions data-driven). Deterministic combat initially: damage max(1, attack - armor - cover + applicable flank bonus). No RNG criticals initially. Valid path through passable unoccupied cells on same layer. Preview range/path, no double click double spending. Multi-direction attack bonuses and Titan sweep/area attacks address asymmetric action economy. Camera pan/zoom, grid toggle, strategic/tactical/cinematic zoom. Start fixed 12x8 or 16x10 test map; larger 24x24+ maps only once loop works. Generated maps use seed; biome (coast/alpine/desert/islands), water, mountains, forest, cities, rivers, urban density, reachable nodes, mirrored opportunity not necessarily identical terrain. Manual paint and scenario builder later. Same seed/config generates identical terrain and sites.

City size targets: settlement 3, town 5, city 9, metropolis 19, megacity 37, special megacity 61 hexes (not final). Urban districts independently standable, buildings/streets/towers/factories/labs/power/radar, intact/damaged/rubble, rooftop/elevation where supported. City center ownership separate from other districts. Mega urban area at least 2x occupied colossal footprint, preferably 37+ for a 7-hex Titan. Visual scale is separate from footprint and influence. Prototype uses oversized art with 1-hex collision; later test small/medium=1, large=3, colossal=7 (center+six neighbors rather than awkward 8). True multi-hex movement must check every occupied offset and swept path, footprint rotation if asymmetric, edge clearance, range from closest occupied tile, hit once per attack, camera/readability and AI. Large creatures can crush structures, have limited concealment and mobility. Do not silently promote test footprints to final.

Layers: surface, high air, submerged, underground, void; rooftop/elevation is terrain state, not a separate full dimension. Same axial tile may hold different physical layers. Camo (Kaiju) and cloak (TERA) separate concealment flags. Dive water, Fly air, Dig suitable land, Void Walk dimension. Detect with sonar/radar/seismic/dimensional/thermal/electronic sensors as appropriate. Visibility and targeting permissions separate, no global reveal, no ordinary attacks across incompatible layers, no capture from hidden layer, hidden blockers must not leak identity. Flying giants cast a multi-hex shadow; radar reveals exact position, anti-air disruption can force landing. Use upkeep/cooldown to avoid unlimited stealth. Implement layers after stable core battle; before that label unsupported unit movement honestly. Local handoff hides previous player's view, unit paths, private research, minimap and battle log; AI uses its own legal visibility once fog implemented.

## 5. Commander evolution, customization and ranks
Natural/forced biological Kaiju: stage I/II/III, baseline long-term target HP 100/150/200 with variation; 1/2/3 equipped abilities. Actual prototype lower stats for fast tests. Unlock ability pools by research, compatibility and rewards. Return to hive/catalyst, spend Biomass, cocoon for turns, vulnerable while evolving. TERA upgrades only at authorized hangar/base, spend EP, no evolution; up to three upgrade tiers as engineering levels if useful. Five interchangeable components: head, torso, left arm, right arm, legs. Corporate manufacturers/sponsors (not sovereign rulers in this era); cross-manufacturer parts if weight/compatibility allows. Pilot independent from machine; human Oni portraits, palm classification, elemental attribute, chassis proficiency. Pilot names/callsigns, facial features, hair, skin, uniforms, medals, scars; unit cosmetics names, army colors, eyes/visor, emblems, gear names, horns/tails/wings for Kaiju only if compatible. Cosmetic changes must not alter stats unless separately equipped functional mutation or module. Permanent size separate from evolutionary stage; Kaiju ranks Mythic, Legendary, Godly; military Champion, Gladiator, Warlord. Record individual kills, wins, losses, scars, medals, histories. Scars are earned and cosmetic unless specifically designed otherwise. Pilot and machine records independently save/reassign compatible pairs.

## 6. Tech and upgrades
Polytopia-like compact tech tree accessed from commander/menu; spend primary resources. Basic economy development and infrastructure (farms, piers, navigation, mining, construction) plus elemental branches for research/biological adaptation and support unlocks. Node owned + required research + cost + compatible spawn cell for advanced production. Losing node does not erase tech or existing units, only access to its production/income. Keep mechanical and biological flavor different, rules equivalent where useful. No additional skill-point currency. Deploying reserved commander does not automatically unlock all its corporate supports.

## 7. Legacy, Eternal Archives and Equilibrium (future)
Only Legacy Mode can permanently archive pilots, TERA mechs and Kaiju progression. Global campaign map, selectable regions (Tokyo/New York etc), local maps, difficulty, increasing counter tactics, victory when planet saved/subjugated per scenario. Temporary campaign records distinct from committed archive. Unarchived deployed character lost permanently if player loses regional battle; reserve not deployed remains safe (proposed). Battlefield death can allow rebirth/reconstruction if legal, retains permanent campaign stats/perks but resets Kaiju to stage I unless specific perk. Restore prior entry stage on successful campaign; precise regional-vs-full restoration to confirm (latest owner wording campaign completion; do NOT automatically restore stage after every region as previous prototype did). New campaign entry stage I unless explicit earned perk. Previously archived characters survive failed campaigns as last committed versions; new uncommitted gains lost (proposed). Successful full Legacy campaign on any difficulty creates/updates permanent record; no archive for unearned character. Save ordinary in-progress matches separately; no ordinary mode permanent power progression. Backups/versioned JSON and atomic writes; no reload farming. Hall of Fallen optional.

After eligible city/region/campaign victory, show a small choice of rewards (proposed three choose one); once per milestone, no farming. Each has inseparable positive and negative, including stat boosts. Rewards include HP/attack/defense/movement, size tier, regeneration, elemental affinity, stage privileges. Ranks represent history, not exact threat. Threat class optional to help matchmaking and adaptive AI. Example Blessings/Burdens: King of Monsters = deploy highest earned stage, longer opening brooding and longer rebirth (illustrative turn 5 vs turn 1, six vs two); Immortal Titan = high-stage rebirth, extra cost/time; Colossal Bloodline = size/HP/siege up, movement/visibility worse; Eternal Carapace = armor up, movement down; Berserker = attack up, defense down; Abyssal Sovereign = aquatic strength, land penalty; Apex Machine = fully augmented deployment, longer assembly; Eternal Steel = restored upgrades, longer reconstruction; Advanced Reactor = more energy, EMP vulnerability; Corporate Favorite = extra EP, upkeep penalty. Ensure no penalty stacking exploits or infinite scaling. Stage III starter is unavailable during brooding but scout/army act. No arbitrary perks from paid content.

Archive cards: front artwork, name, rank, size/chassis, stats, frame, ID; click to flip, back perks with both sides, stage/entry/rebirth, history, kills, medals/scars, campaigns, titles. Unlock frames/colors via gameplay, select cosmetics. Separate pilot/machine cards. Saved formation presets, archived roster selectable for Legacy; optional casual sandbox use as read-only copies (no committing power), normalized or threat-capped local matches; rules optional only in unrestricted sandbox. Account-local save initially, Steam Cloud/export later. No loot boxes.

## 8. Modes and live content (future)
Single player AI, local Pass & Play, skirmish, procedural sandbox (same-side rosters or explicit unrestricted creative mixed rules), Total War planetary conquest, Legacy version of campaign, story campaign, Chronicles, Foundry, World Builder, Eternal Archives. No online feature in initial launch. Allow team battles and AI participants later. Free seasonal story/scenario updates (Chronicles), previous scenarios stay accessible, no paid battle pass, no paid gameplay advantages. Earn frames, colors, uniforms, skins, markings and other cosmetics by completing challenges. Optional inexpensive direct cosmetic purchases post-launch only, no paid random loot boxes; prices not final. Internal Chronicle Editor data-driven: seed/custom map, army/reserves, objectives, special rules, turn limits, events, difficulty, rewards, validation. Event examples: defend, evacuate, survive, capture, escort, boss, waves, no resource limit only in sandbox. Public editor/Workshop later. Story canon is distinct from hypothetical sandbox and Legacy outcomes.


---

# Planet 111 | Game continuity
**Current creator corrections through 2026-12-10.** This is a game-facing continuity supplement, not an edited replacement for the original Master Canon Bible v9. Relevant source: Saga IX p34, Saga X p35, Saga XI and XII, modern Mark classification pp45–46. Latest spoken creator corrections supersede conflicts. No generic demon or monster lore.

## Human Oni
Human carriers of inherited dormant ancient or engineered genetic codes; extraordinary abilities, not Japanese horned demons. Use ordinary human facial anatomy by default. Unusual mutations require canon basis. Palm mark is an inherited identity code, not military rank. Established categories: Young Souls (latent/subtle), XP (strong bursts, possible instability), Archers (consistent), Broken M/Magicians (individualized powerful abilities needing training), Full Oni (rare great output and recharge costs), Devourers (corrupted expression, not a default species). Fire, Earth, Wind, Water attributes in Mark of the Oni; do not equate pilot element to production node automatically. Exact markings, genetics and abilities require owner-approved references. Pilot class effects are gameplay proposals, not new canon. Use human portraits in all UI; old demon-horn concepts must be corrected before release.

## War setting
Saga IX Mark of the Oni awakens inherited powers; Saga X Project OZ tracks, contains and weaponizes extraordinary beings; Saga XI Absalom develops Wyrm/TERA technology; Great Surface War leads into Saga XII Paradise Found. Government-controlled TERA TEK mechs operated by Oni, manufactured by corporate suppliers. Not yet the sovereign corporate city-state age. No generic Japanese demons, no licensed Godzilla/Evangelion/Gundam designs. All biological roster families need eventual creator approval. Existing art and names Ignarok, Atlas, Goreth, Leviathan, Kaze, Akari, Raizen, Reika etc are prototype placeholders, not saga characters or approved final names. Canon bloodlines may inspire roster designs but do not automatically assert named Zodiac Knights fought in this war.

## Zamba and the Great Surface War (creator locked)
Zamba is an ancient king. **Zamba NEVER has a Kaiju form.** His hatred of the surface world stems from Genesis history and Hollow Earth. Captivity in Project OZ and liberation from nanonite technology lead to an acquired/absorbed control ability. He forces his own followers and people of Hollow Earth into horrific monstrous transformations, controlling them as biological armies against the surface. These are tragic victims, not generic invading animal species. Zamba dies in the war (exact circumstances open). Government studies his Wyrm-infused heart and its biology, attempting to create a Wyrm Engine in an unfinished TERA TEK machine. Most human contact subjects die.

## Yahvey and the Forty Days of Ruin (creator locked)
Yahvey (preferred spelling for game; earlier Bible variants Yahvay) is son of the general leading the war. Human Oni with mastery of any martial art, super strength and durability. He wanders into the experimental facility, hears the heart whisper; Wyrm lashes out and absorbs him. His father believes him dead. Colossal beast resembles hypothetical Kaiju Zamba (not actual Zamba); government misidentifies it. Military tries everything, including nuclear weapons, and **cannot defeat it**. It ravages the globe for forty days and forty nights. It stops on its own, sleeps, crystallizes/cocoons, sheds its gigantic organic mass. Yahvey emerges alive. No successful military extraction or final kill in his case. Government falsely presents him as savior who defeated the creature, concealing that he was the host and that their military failed. His golden living mech later helps turn war in humanity's favor, leading to Paradise Found. The mech rests in a mountain; it exists independently of his body, psychically and biologically linked. Approximate 30–60 feet (size not yet final); buster sword, solar beams from chest/hands/eyes, no conventional guns. When called, Wyrm tendrils draw him into its tissue rather than a normal cockpit.

## True Kaijunoid: four biological phases
Ordinary biological Kaiju have three game stages, manufactured TERA mechs have mechanical upgrades, true Kaijunoids have four distinct phases. Do not conflate.
1. Wyrm Heart consumes organic flesh. Worthy/compatible Oni survives in catalyst cocoon in pineal gland/head of uncontrolled raging giant beast. Transition may follow military defeat preserving human catalyst OR natural settling as consciousness takes control. Yahvey is natural transition only.
2. Human emerges linked to separate giant living organic mech, symbiote/TERA-derived. Organic tendrils take human into tissue. Controlled by pilot.
3. Distress triggers safety transformation back into beast; unlike first phase, pilot retains control.
4. Hyper-evolution: human absorbs beast and becomes human-sized celestial living armor, flight and godly giant-scale power. Connects thematically to Genesis Prime Knight compression, but don't invent biological identity equivalence.

Fallen terrestrial Kaiju bodies remain around world; people consume flesh, new host phenomena occur worldwide. Continental governments/corporations harvest hearts, experiment with TERA to reproduce Yahvey, creating Wyrm Engine programs and corporate wars of Paradise Found. Humanity commercializes the consequences of its own disaster.

## Story campaign and exceptions
Normal roster only forced/natural biological Kaiju vs manufactured government TERA mechs. No ordinary playable Yahvey, no four-phase units in standard competitive balance. Story act proposals: King's Vengeance, Great Surface War, Fall of the King, Wyrm Engine incident, Forty Days of Ruin. Historical finale win condition preserve civilians/infrastructure, evacuate, delay/survive until natural metamorphosis; never allow killing Yahvey as canonical victory. Forty turns or interconnected missions is proposal, not locked. Post-campaign special scenarios can allow uncontrolled Yahvey or golden Phase II as intentionally asymmetric content; Phase IV reserved for Paradise Found expansion/sequel unless owner explicitly changes. Sandbox/Legacy hypothetical results never rewrite saga. Exact Zamba death, general identity, other hosts, official phase names, corporation names and canonical monster roster still open. Do not invent those to fill production data.


---

# Technical plan and acceptance gates

## Build targets
Godot 4.x standard, typed GDScript, 2D, desktop landscape first, scalable input for touch. No online backend, account system, monetization SDK, external AI dependency at runtime, or external network required. Use built-in Godot facilities. Engine version pin in README once installed. Source control locally. Keep playable branch clean. Store settings and saves under user://, not project assets. Headless tests via a SceneTree runner and exit code; no paid dependencies.

## Architecture
Suggested structure: project.godot; scenes/menu, battle, UI; scripts/core (hex_math, pathfinding, turn_engine, commands, economy, combat); scripts/model (tile, unit, player, node, reserve, match state); scripts/ai; scripts/ui; data; assets; tests. Prefer clear small modules over overengineered framework. Rules engine is authoritative and independent from scene rendering. Commands validate all constraints before mutation; return success/error plus structured game events. No UI-only restrictions. Use stable IDs, deterministic iteration, seeded RNG, versioned schemas. Save atomic temp-file rename after validation, no archive updates from ordinary match. Keep UI view snapshots per faction once fog implemented. AI submits same commands as human. Prevent stale UI from buying twice. Asset paths refer to manifest, not character lore names.

## State model
Tile: axial q,r, terrain, elevation, structure_hp, city_id, node_id. Node: id, cell, element, fixed/adaptive, owner, contested, production_used_turn, conversion status. Player: id, faction, resource, turn, DP cap, roster reserve IDs, research IDs, support count. Commander profile: persistent ID, type, stage (Kaiju only), engineering_tier (TERA only), size/chassis, affinities, pilot ID if applicable, cosmetics, legacy data. Reserve slot: roster ID, DP cost, resource cost, state (reserved/active/destroyed/rebirthing). Unit runtime: unique ID, definition ID, faction, q,r, layer, HP, movement/AP, status, abilities, cooldowns, commander ref. City: district IDs, center, owner. Match: seed, map, player order, active player, turn index, phase, win state, event log. Future archive: profile ID, last committed snapshot, campaign history, version, no active-match pointers. A separate campaign working copy updates provisional rewards.

## Turn sequence and production transaction
1. Start active turn: validate match not over; resolve nodes continuously occupied since previous own turn (initial grant nodes already owned). Record contest when moved on; clear if occupant leaves/dies before capture. Resolve win conditions if HQ captured. 2. Pay each eligible owned uncontested node once; no initial income tick if starting balance already granted (proposed). 3. Reset node production counters and unit actions; advance awakening/upgrade timers. 4. Accept validated commands. 5. On end turn switch active player, hide map for hotseat, or run AI. Never reveal private information during pass screen. Capture needs compatible surface unit; scouts can capture; flying/hidden units land/emerge first.

Production command includes node_id, unit_definition or reserve_slot_id. Verify node exists, owner=active player, not contested, correct element/terrain/layer, technology, reserve state, DP roster, support cap, vacant production cell, per-turn limit, sufficient resources. Then deduct once and create one exhausted unit at exact node coordinate; mark reserve deployed/production used. If any validation fails, no mutation. Production cannot use a generic headquarters spawn fallback. Enemy can seize a production node and use corresponding faction catalog; ownership changes must immediately change available roster and income, not remove existing units. Reserve deployment may use eligible Earth/logistics node per provisional rule; no arbitrary support deployment.

## Milestones
A (start here): fixed 12x8 map; two faction HQs plus owned starter Earth nodes and neutral Fire/Wind/Water/Earth nodes. One commander and scout each, reserve selection via simple preset DP roster. Axial movement, 2AP, capture, economy, attack, exact-node recruitment, reserve deployment, win/lose, turn pass screen, restart. Implement basic land supports first (Earth armored + Fire artillery); display unsupported air/water actions locked rather than pretending they work. Make playable human hotseat, then simple AI after A rules tests pass. One commander kill is not automatic defeat if valid reserves exist. Read provisional rules JSON and record balancing changes. No need procedural generation in A. Give owner actual project to play.

B: complete elemental production for Wind/Water with real movement layers and appropriate detection/target rules; Earth dig later if needed. Research basic/advanced unlocks; neutral adaptive conversion; node-based menu, city district damage/Devour, upgrades/evolution at HQ and timers. Add delayed King of Monsters scenario, reserve cost. AI captures nodes before recruiting; plan paths, budget reserves and counters. Add saved in-progress match and settings. Use existing drafts. Check every purchase and handoff.

C: deterministic world generator (seed, 12x8/16x10/20x12 and later bigger), reachable nodes and viable starts, manual terrain editor, cities 3–61 hexes, camera, grid toggle, path preview. Preserve generated map and manual edits in saves. Add remaining Void/Energy, concealment/counters, fog, no UI leaks. Test 7-hex footprint in isolated scene before enabling in normal matches; fallback remains single hex + large sprite. Improve AI action economy and varied objectives.

D: pilot/Kaiju customization, five TERA parts, independent pilot/mech IDs, palette masks/scars/medals, Foundry UI. Permanent Legacy data model, region reward with paired drawbacks, card flip and archive persistence, full campaign success commit, defeat rollback. Global map and campaign scaling. Never conflate normal save and earned immortal archive. Pass & Play reads archived copies only unless a validated Legacy campaign.

E: story campaign, evacuation/survival finale, special Yahvey scenario, Chronicle Editor, free scenario packs, polish, accessibility, tutorial, QA. Steam packaging only after player-tested build. Optional cosmetics later; no online in scope. Before sale, owner checks IP/AI art rights and current Steam requirements. Do not build marketplace or store hooks prematurely.

## Acceptance tests (minimum A)
- Seed fixture and hex math: six neighbors, correct distance, bounds, mountain/water blocking, occupied path blocked, action restrictions, no movement after AP exhausted.
- Initial grant: exactly one commander and scout per side unless explicit scenario brooding; Four Horsemen DP=6 with only one active mech and three reserved; no initial free tanks/artillery; overbudget formation rejected.
- Occupy neutral node, don't capture immediately; leave before next turn -> no capture; hold -> capture at next own turn; enemy contests owned node -> no income/production. Income once per own turn; repeat render/end-turn command can't double-credit.
- Fire node cannot produce Wind fighter or Water submarine; enemy faction capture gives corresponding catalog; unowned node, generic HQ, blocked production tile, insufficient EP/Biomass, missing tech, cap, repeated production all reject atomically. Confirm exact spawn tile, no adjacent fallback, no AP until next own turn.
- Reserve: valid node and paid release creates exactly one assigned pilot/mech; invalid node/cost fails; duplicate ID not deployed twice; DP doesn't count support; active + pending rules prevent premature loss but no infinite deadlock. Use clear UI to select reserve at node.
- Damage armor/cover; no attack outside range; no attack ally; death clears occupancy. Win on HQ capture; defeat when no commander/deployable reserve under tested rules. Restart resets state. AI uses same purchase/capture/action rules.
- Pass & Play: previous map/UI/log hidden during handoff, controls disabled, active side only commands. Actual headless test reports included. Test both factions manually from start to end before declaring milestone playable.

## Acceptance tests later
- Evolution exactly 3 natural stages, identity retained; cannot evolve TERA; upgrades HQ restricted and paid. Brooding delayed and initial scout active. Perk burdens cannot be removed or bypassed by stacking.
- Map same seed identical; all starts can reach at least one neutral node without swimming; no impossible water spawn; manual edits preserved; no overlapping city center; multi-hex footprint full path validated and hits once.
- Hidden unit detected only by appropriate sensor; invalid layer target cannot attack; no leak in UI/AI logs/minimap/handoff. Air/sea supports correctly produced at Wind/Water.
- Archive: no save until full Legacy victory; unarchived defeat loses deployed record; archived failure restores last committed data; no ordinary mode commit; rewards one-time; rebirth resets stage unless perk; save/load across app restart; cards reflect exact profile; pilot/mech independently assigned. No canon victory over Yahvey.

## Claude's delivery report after each milestone
List exact changed files, implementation summary, tests executed with actual results, manual test steps, known bugs/limitations, provisional decisions, next smallest milestone. Include screenshot if possible but never substitute it for a runnable game. Stop after first milestone for Andre to playtest. If engine unavailable, supply project and test instructions, distinguish static checks from runtime checks.


---

# Art direction and asset handoff
Target: crisp detailed 2D pixel art, futuristic ruined cities, continuous natural landscape, selective hex overlay, strong silhouettes, dramatic golden/cyan/purple accents. Camera strategic -> tactical -> cinematic. UI resembles tactical military command interface but remains legible at mobile scale. Nearest-neighbor texture filtering, integer scaling when feasible, sprite bottom anchors and y-sort. Use small vehicles/scouts and tall towers to communicate Kaiju scale. Avoid implying physical collision from sprite bounds; overlay footprint when selected.

## Concept references
- `assets/concepts/battlefield_tokyo.png`: latest detailed city-scale battlefield with pilot bar, nodes, mini-map. Primary visual target. Not a finished screenshot; don't reproduce illegible generated text or UI clutter. Humanize any horned pilot portraits.
- `assets/concepts/battlefield_ui.png`: previous game interface mockup, useful for layout and faction differentiation; earlier mechanics in image not authoritative.
- `assets/concepts/eternal_archives.png`: collectible card gallery and archive identity. Future front/back card interface, no paid loot boxes.
- `assets/original_sprite_atlas.png` and `assets/asset_preview.png`: original draft unit art and extracted sheet preview.

## Usable draft assets
12 transparent 256x256 unit images (single facing), eight 128x148 terrain images. See `data/asset_manifest.json`. Use for prototype only. Names are old placeholder filenames, not canonical unit names. Existing shadows baked into cutouts, edges automatically extracted; inspect artifacts. No animation, recolor masks, modular part layers or final unit production catalog. Some sprites may be visually inconsistent with lore. No need to wait on final art for rules. Do not claim production-quality art or rights review is complete.

Mapping proposal: ignarok_stage_1–3 = generic forced Kaiju test commander (not Zamba or Yahvey); atlas = ordinary TERA test mech; crawler/stinger/crusher/tide_serpent = biological support; sentinel/bulldog/hornet/neptune_sub = military support. Match element to ability; other roles use clearly labeled placeholder icons. Use the same sprite for upgrade tiers of ordinary mechs, no fake evolutionary stages. No horns on human pilot portraits. Use neutral silhouettes until creator-approved portraits.

## Next production art passes
First terrain palette and consistent node icons (6 colors + neutral gray; separate owner border). Faction-specific portal/facility silhouettes. Buildings intact/damaged/rubble, docks, hangars and HQ. Unit idle/move/attack/hit/death animations in consistent pixel grid with anchors, independent shadows; evolution cocoon and emergence cinematic. Later directional variants, attack effects, Dive/Fly/Dig/Void, detection overlays, separate tint masks and scars/emblems, modular five-part mech layers, human portrait generator. Collectible frames and earned medal icons. Final art to be approved by Andre and checked for commercial usage rights. Canon-specific Zamba/Yahvey designs only with owner references, not invented from existing generic sprite atlas.


---

# Copy this into Claude Code

You are the lead Godot developer for Planet 111 Studio's KAIJU NOIDS: THE GREAT SURFACE WAR. I am a first-time game developer and the creative director. Read CLAUDE.md and the four docs in docs/ plus data/prototype_rules.json before coding. Inspect the assets directory. These documents override any old browser prototypes and earlier starter-kit rules.

Build the project directly in this folder using Godot 4.x and typed GDScript. Do not just describe how to build it. Start with the milestone A fixed-map playable battle and proceed through B only after A passes its checks. The essential game loop is scout -> occupy a node for a turn -> capture -> receive Biomass/Engineering Points -> purchase units ONLY at an owned compatible production node -> conquer. One active commander and one scout per side at the start (an explicitly provisional interpretation); remaining selected TERA mechs are in barracks reserve and cost resources to deploy at captured compatible nodes. Do not spawn all commanders or support forces at turn one. Do not implement generic HQ spawning. No online multiplayer. Ordinary TERA mechs upgrade, never evolve. Use human Oni, never default demon horns. Keep all lore names provisional unless explicitly locked in CANON.md.

Create project.godot, playable main scene, data-driven rules, map, battle UI, local hotseat, a simple AI after the core tests pass, and automated headless tests. Use the provided draft art, no need to wait on final art. Keep the first build small and runnable. Use Git checkpoints (local commits only if permitted), maintain CHANGELOG.md and a beginner-friendly RUN_GAME.md. If Godot is not installed, explain the exact blocker and still build what you can; do not claim tests ran when they did not. Do not install software or spend money without my permission. Do not implement future features before the first combat loop works. Report the files changed, actual test results, assumptions and the next action for me in plain English. When finished with the first playable milestone, stop and let me playtest.


## Prototype configuration

```json
{
  "schema_version": 1,
  "status": "PROVISIONAL_PLAYTEST_VALUES",
  "starting": {
    "biomass": 10,
    "engineering_points": 8,
    "commanders_per_side": 1,
    "scouts_per_side": 1,
    "owned_nodes_per_side": 1,
    "income_on_first_turn": false
  },
  "deployment": {
    "cap_dp": 6,
    "kaiju_dp": {
      "small": 2,
      "medium": 3,
      "large": 4,
      "colossal": 6
    },
    "tera_dp": {
      "light": 1,
      "medium": 2,
      "heavy": 3
    },
    "reserve_cost": {
      "small": 8,
      "medium": 12,
      "large": 16,
      "colossal": 24,
      "light": 8,
      "medium_tera": 12,
      "heavy": 16
    },
    "reserve_spawn_elements": [
      "earth",
      "matching_affinity"
    ],
    "support_cap": 8
  },
  "economy": {
    "node_income": 3,
    "city_income_enabled_in_milestone_a": false,
    "hq_income": 0,
    "generic_hq_recruitment": false,
    "production_per_node_per_turn": 1,
    "new_unit_ap": 0,
    "capture_hold_until_next_own_turn": true,
    "contested_node_income": false,
    "adaptive_conversion_cost": 5,
    "adaptive_conversion_turns": 1,
    "devour_district_income": 5
  },
  "combat": {
    "ap": 2,
    "max_moves_per_turn": 1,
    "max_attacks_per_turn": 1,
    "minimum_damage": 1,
    "forest_cover": 1,
    "urban_cover": 1,
    "prototype_footprint_hexes": 1
  },
  "map": {
    "width": 12,
    "height": 8,
    "seed": 111,
    "elements": [
      "earth",
      "fire",
      "wind",
      "water",
      "energy",
      "void"
    ],
    "milestone_a_enabled_production": [
      "earth",
      "fire"
    ],
    "milestone_b_enabled_production": [
      "wind",
      "water"
    ]
  },
  "evolution": {
    "natural_kaiju_stages": 3,
    "tera_evolves": false,
    "kaiju_costs": [
      10,
      16
    ],
    "tera_upgrade_costs": [
      10,
      16
    ],
    "at_hq_only": true,
    "evolution_turns": 1,
    "titan_awakens_on_own_turn": 5,
    "normal_rebirth_turns": 2,
    "king_of_monsters_rebirth_turns": 6
  },
  "definitions": {
    "kaiju_commander": {
      "hp": 32,
      "attack": 7,
      "armor": 2,
      "move": 2,
      "range": 1,
      "asset": "assets/units/ignarok_stage_1.png"
    },
    "tera_light": {
      "hp": 15,
      "attack": 4,
      "armor": 1,
      "move": 3,
      "range": 2,
      "asset": "assets/units/atlas.png"
    },
    "tera_medium": {
      "hp": 22,
      "attack": 5,
      "armor": 2,
      "move": 2,
      "range": 2,
      "asset": "assets/units/atlas.png"
    },
    "tera_heavy": {
      "hp": 30,
      "attack": 7,
      "armor": 3,
      "move": 1,
      "range": 2,
      "asset": "assets/units/atlas.png"
    },
    "scout": {
      "hp": 8,
      "attack": 2,
      "armor": 0,
      "move": 3,
      "range": 1
    }
  },
  "catalog": {
    "earth": {
      "kaiju": [
        {
          "id": "kaiju_earth_1",
          "name": "Armored Beast",
          "cost": 5,
          "requires_research": null,
          "layer": "surface"
        },
        {
          "id": "kaiju_earth_2",
          "name": "Burrower",
          "cost": 8,
          "requires_research": "kaiju_earth_advanced",
          "layer": "surface"
        }
      ],
      "tera": [
        {
          "id": "tera_earth_1",
          "name": "Armored Walker",
          "cost": 5,
          "requires_research": null,
          "layer": "surface"
        },
        {
          "id": "tera_earth_2",
          "name": "Tunnel Vehicle",
          "cost": 8,
          "requires_research": "tera_earth_advanced",
          "layer": "surface"
        }
      ]
    },
    "fire": {
      "kaiju": [
        {
          "id": "kaiju_fire_1",
          "name": "Flame Beast",
          "cost": 5,
          "requires_research": null,
          "layer": "surface"
        },
        {
          "id": "kaiju_fire_2",
          "name": "Bombardment Beast",
          "cost": 8,
          "requires_research": "kaiju_fire_advanced",
          "layer": "surface"
        }
      ],
      "tera": [
        {
          "id": "tera_fire_1",
          "name": "Assault Tank",
          "cost": 5,
          "requires_research": null,
          "layer": "surface"
        },
        {
          "id": "tera_fire_2",
          "name": "Heavy Artillery",
          "cost": 8,
          "requires_research": "tera_fire_advanced",
          "layer": "surface"
        }
      ]
    },
    "wind": {
      "kaiju": [
        {
          "id": "kaiju_wind_1",
          "name": "Flying Predator",
          "cost": 5,
          "requires_research": null,
          "layer": "air"
        },
        {
          "id": "kaiju_wind_2",
          "name": "Aerial Scout",
          "cost": 8,
          "requires_research": "kaiju_wind_advanced",
          "layer": "air"
        }
      ],
      "tera": [
        {
          "id": "tera_wind_1",
          "name": "Fighter",
          "cost": 5,
          "requires_research": null,
          "layer": "air"
        },
        {
          "id": "tera_wind_2",
          "name": "Recon Drone",
          "cost": 8,
          "requires_research": "tera_wind_advanced",
          "layer": "air"
        }
      ]
    },
    "water": {
      "kaiju": [
        {
          "id": "kaiju_water_1",
          "name": "Sea Serpent",
          "cost": 5,
          "requires_research": null,
          "layer": "submerged"
        },
        {
          "id": "kaiju_water_2",
          "name": "Amphibious Hunter",
          "cost": 8,
          "requires_research": "kaiju_water_advanced",
          "layer": "surface"
        }
      ],
      "tera": [
        {
          "id": "tera_water_1",
          "name": "Submarine",
          "cost": 5,
          "requires_research": null,
          "layer": "submerged"
        },
        {
          "id": "tera_water_2",
          "name": "Warship",
          "cost": 8,
          "requires_research": "tera_water_advanced",
          "layer": "surface"
        }
      ]
    },
    "energy": {
      "kaiju": [
        {
          "id": "kaiju_energy_1",
          "name": "Regenerator",
          "cost": 5,
          "requires_research": null,
          "layer": "surface"
        },
        {
          "id": "kaiju_energy_2",
          "name": "Energy Absorber",
          "cost": 8,
          "requires_research": "kaiju_energy_advanced",
          "layer": "surface"
        }
      ],
      "tera": [
        {
          "id": "tera_energy_1",
          "name": "Repair Vehicle",
          "cost": 5,
          "requires_research": null,
          "layer": "surface"
        },
        {
          "id": "tera_energy_2",
          "name": "Energy Artillery",
          "cost": 8,
          "requires_research": "tera_energy_advanced",
          "layer": "surface"
        }
      ]
    },
    "void": {
      "kaiju": [
        {
          "id": "kaiju_void_1",
          "name": "Phantom Beast",
          "cost": 5,
          "requires_research": null,
          "layer": "surface"
        },
        {
          "id": "kaiju_void_2",
          "name": "Void Walker",
          "cost": 8,
          "requires_research": "kaiju_void_advanced",
          "layer": "surface"
        }
      ],
      "tera": [
        {
          "id": "tera_void_1",
          "name": "Stealth Interceptor",
          "cost": 5,
          "requires_research": null,
          "layer": "surface"
        },
        {
          "id": "tera_void_2",
          "name": "Dimensional Detector",
          "cost": 8,
          "requires_research": "tera_void_advanced",
          "layer": "surface"
        }
      ]
    }
  }
}
```
