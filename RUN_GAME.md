# How to open and play KAIJU NOIDS (Milestone B2, v0.3.1)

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

You do not need to know how to code for any of this.

## 1. Install Godot (free, one time)

1. Go to https://godotengine.org/download/ and download **Godot 4** (the standard edition, *not* the ".NET" one).
   The project uses **Godot 4.7** and was tested with **Godot 4.7.2**. Use 4.7.2 or a newer 4.7.x. Older versions such as 4.3 may refuse to open it or show errors.
2. Godot does not need an installer. Unzip the download and keep the Godot program somewhere easy, for example your Desktop.

## 2. Get the game files

Download this repository from GitHub (green **Code** button, then **Download ZIP**), and unzip it.
Or, if you use Git: `git clone https://github.com/trzntheskilled/planet111.git`

## 3. Open the project

1. Start Godot. The **Project Manager** window appears.
2. Click **Import** (top left), browse to the unzipped folder, and choose the file `project.godot`.
3. Click **Import & Edit**. The first time, Godot spends a few seconds importing the pictures. That is normal.

## 4. Play

Press **F5** (or the ▶ "Run Project" button in the top right). The title screen opens.

Pick a mode:

- **Pass & Play**: two people share one computer. When a turn ends, a dark "pass the device" screen hides the board until the next player clicks the button.
- **Play TERA vs computer Kaiju** or **Play Kaiju vs computer TERA**: play alone against a simple computer opponent.

## 5. How a turn works

- **Click one of your units.** Blue hexes show where it can move. Red hexes show enemies it can hit, with the damage it would do.
- **Click a blue hex to move, or a red hex to attack.** Each unit gets 2 actions per turn: move and attack (either order), or attack twice. A unit moves at most once.
- **Capture nodes.** The coloured circles on the map are elemental nodes (E = Earth, F = Fire, Wi = Wind, Wa = Water). Move any unit onto one and keep it there until your next turn. A little flag shows a capture in progress. If the unit leaves or dies first, the capture is cancelled.
- **Income.** At the start of your turn every node you own (and no enemy is standing on) pays 3 resources: **EP** for TERA, **Biomass** for Kaiju. You get no income on your very first turn.
- **Recruit.** Click a node you own. The right-hand panel lists what that node can build. New units appear *on that node* and can act on your next turn. Each node can produce one unit per turn. The HQ cannot recruit.
- **Reserve commanders.** You start with only one commander on the map. The rest of your roster (TERA: the "Four Horsemen" pilots) waits in reserve. Click an owned Earth node, or a node that matches a pilot's element, and pay to deploy one.
- **End Turn** when you are done.

### How to win

- Capture the enemy **HQ** (stand on it and survive until your next turn), or
- Destroy the enemy's commanders when they have no way to bring another one back.

Losing one commander does **not** lose the game if you still have reserves you can deploy.

### New: main menu, Pilot Foundry and Map Builder

- **CREATE PILOTS** opens the Pilot Foundry. Pick a pilot on the left, change their look with the arrows in the middle, and set callsign, Oni class, chassis and deployment node on the right. The DP counter at the top must stay at 6 or less. Choose which pilot starts on the field, then press **SAVE ROSTER**. Every new battle now uses your pilots, and the battle screen shows their faces.
- **MAP BUILDER** lets you make your own battlefield. Pick a tool on the right (terrain, a node, an HQ or the eraser), then click or drag on the map. Right click removes a node or HQ, Ctrl+Z undoes. The line under the map tells you what is missing. When it says "Map is ready to play", press **SAVE MAP**, then **Play it**. Saved maps also appear when you click the **Map** button in the main menu.
- Your rosters and maps are saved on your computer in Godot's user folder (on Windows: `%APPDATA%\Godot\app_userdata\KAIJU NOIDS...`), not in the game folder, so updating the game keeps them.
### New in v0.8.0: decaying remains
Destroyed units now leave a carcass (Kaiju) or wreck (TERA) that rots a little each round. The tag on it counts the rounds left; at READY (3rd round) any unit next to it can open SUPPORT and Harvest it for Biomass or EP, or feed on it: Kaiju heal on carcasses, mechs repair from scrap. Either side can take it, so fight over the bodies.

### New in v0.7.0: cities
On the main menu, click the map button until it says City Siege. Capture the city center (stand on it until your next turn) for a Crown and +4 a turn. Playing Kaiju, move your commander next to a city block, open SUPPORT and pick Devour for +5 Biomass.

### New in v0.6.0: seamless terrain
The battlefield is one continuous landscape now, with a faint hex grid over it, and the standard map has a giant 6-hex snow mountain in the south (impassable, blocks line of sight).

### New in v0.5.0: the approved UI kit
The HUD now wears the UI Component Kit you approved: gold-and-cyan command bar, icon tiles for MOVE / ATTACK / SKILL / RADAR / SUPPORT (they glow on hover, go grey when locked), gold END TURN, gold-trim panels, tick/cross CONFIRM and CANCEL. Hover any action tile for a tip.

### New in v0.4.0: the pilot HUD

- The bottom of the screen shows your **pilot card** (portrait, mech, HP) and the **action bar**: MOVE, ATTACK, SKILL (coming later), RADAR (shows where enemies can hit), SUPPORT (land/take off, upgrade, wait).
- The **squad roster** in the middle shows every commander: click one on the field to select it.
- The top bar shows the turn, your EP or Biomass, **Crowns** (nodes and cities you hold) and Deployment. **END TURN** is top right.
- Objectives are top left; the minimap and legend are bottom right.

### New in v0.3.1: the battle screen

- **Click your unit**: its action menu opens at the edge of the map. Blue hexes are moves, red hexes are attacks.
- **Attacking**: click a red hex (or an Attack line in the menu). The bottom bar shows the preview (damage, and whether it hits back). Press **CONFIRM** to attack or **CANCEL**.
- **Click your node** to open its recruit menu. Pick a unit (Units tab) or a reserve commander (Commanders tab), then press **RECRUIT** or **DEPLOY**.
- **Numbers, not bars**: each unit shows its HP as a green number. Damage pops up in red, healing and upgrades in green.
- Close any menu with **X**, **Esc** or a **right-click**. **Log & Roster** (bottom left) shows the battle log and your commanders.

### New in Milestone B2: upgrading TERA mechs

- Press **Research** and buy **Mk II Engineering**. This unlocks the upgrade but does not upgrade anything yet.
- Walk your commander mech onto **your own HQ**, click it, and press **Upgrade to Mk II**. It costs 10 EP.
- The mech goes into the **hangar**: its turn ends, it sits out your next turn (it cannot move, attack or hit back), and it rolls out at the start of the turn after that, stronger (+4 HP, +1 attack, +1 armor). The map shows "HANGAR" under it while it works.
- **Mk III Engineering** and a second upgrade (16 EP) take it to Mk III. Kaiju do not get Mk tiers: they evolve instead (see Fire Kaiju below).

### New in Milestone B1: air, sea and research

- **Pick a map** on the title screen with the **Map:** button: the standard battle or **Twin Shores**, the design team's test map with a sea channel through the middle.
- **Two slots per hex.** A hex can hold one flying unit and one ground or water unit. Click the hex again to switch between your two units there. Your own units can move *through* each other but not stop on each other. Enemy units never stop in the same hex, even one in the air and one on the ground.
- **Terrain costs.** Forest, hills and rubble cost 2 movement. Mountains and intact buildings block ground units. Flyers pay 1 everywhere.
- **Wind nodes** (Wi) build flyers: the Kaiju **Skyscout** and the TERA **A-7 Kestrel**. They appear in the air above the node. Flyers cannot capture. The Skyscout can **Land** (button in the panel, 1 action) on a node to capture it, and **Take off** again later.
- **Water nodes** (Wa) sit on the shore. Boats (**Shoalfin**, **P-4 Breakwater**) launch at the node's **dock**, the water hex with the anchor. Boats cannot capture the land node.
- **Who can hit what.** The unit panel shows each unit's layer, which layers it can hit, its range and its actions. Skyscout talons only hit flyers. Scouts, tanks and walkers cannot hit flyers.
- **Line of sight.** Mountains and buildings between two units block direct fire. Artillery fires over them.
- **Retaliation.** A unit that survives an attack and can hit back does so once per round. Artillery never does.
- **Hidden submarines** (Sea Serpent, Submarine) are still in this build while the creator decides whether to keep them for later.
- **Research.** Press **Research** (bottom right) for income boosts and advanced units.

### New in 0.14.18: rifles take both hands

- A mech with a rifle carries no shield. Want a shield? Pair it with a sword (Hangar).

### New in 0.14.17: LOCKDOWN TEST and new weapons

- NEW BATTLE has a LOCKDOWN TEST row: attack with or against a commander and the pylons slam down; fight in rounds with moves, or RETREAT and leave a rearguard. Nodes hold 3 units (upgrade for more), commanders come from your HQ, Kaiju evolve with Biomass from kills, TERA salvage wrecks for gear. Everything is a test.
- The new mechs now hold the new v2.1 weapons, and there are 4 swords in the Hangar.

### New in 0.14.16: solid black outlines

- The new-style units have their black outlines and dark armour back (they had see-through holes).

### New in 0.14.15: sharper TERA helpers

- Sentinel, Bulldog, Hornet and Neptune Sub use their new, more detailed art and animations.

### New in 0.14.14: the new droids and Kaiju helpers move again

- Droids A/B/C, Crusher, Stinger and Tide Serpent have animations made from their new art.

### New in 0.14.13: sharper droids and Kaiju helpers

- Droids A/B/C, Crusher, Stinger and Tide Serpent use their new, more detailed art. Their animations come back once they are redrawn from the new art.

### New in 0.14.12: new main menu

- The menu has new key art and one column of buttons. **NEW BATTLE** opens the setup page (who plays, map, Kaiju, your pilots). **HOW TO PLAY** has the settings at the bottom.
- The Combat Lab buttons are now hidden: press **F9** on the menu (or How to Play > Developer) to show them.

### New in 0.14.11: COMBAT LAB (a test, not the real game yet)

- Main menu > **LAB A / LAB B / LAB C** plays the same small fight three ways (Ashwing Stage III vs Atlas Mk III, 2 helpers each). **You: TERA** switches which side you play.
- **A** is today's combat. **B**: select your commander and pick one of its 4 moves on the right, then click a red hex; the camera zooms in on the hit. **C**: attacking opens a battle screen where both sides (and helpers standing next to them) take turns picking moves.
- Play all three and tell us which feels best. Every move and number is a first guess.

### New in 0.14.10: calmer battlefield

- The ground is darker and calmer so units, nodes and buildings stand out. Press **Grid** (under the legend) or **G** to switch hex lines: Immersive (none), Normal (faint) or Full.

### New in 0.14.9: mutations and the redrawn map

- HOLLOW EARTH now has MUTATIONS: horns, spikes and scars (3 of each, per stage). Each piece has its own colour row, like hide, glow and wings.
- The map is redrawn: city blocks, nodes, HQs, the mountain and the remains (carcasses and wrecks now lie on a small dirt patch). Buildings and the mountain rise above their hexes.

### New in 0.14.8: Hollow Earth ritual chamber

- Main menu > HOLLOW EARTH: pick a Kaiju, give it another element's wings and new hide, glow and wing colours, then BIND THE RITUAL. Your battles use that look.

### New in 0.14.7: element effects

- Kaiju attacks now shoot fire, water, wind or earth at their target, with a burst on impact.

### New in 0.14.6: colour schemes

- TERA TEK HANGAR > PILOT MECHS: pick a colour scheme (or your own armour, stripe and light colours) for each pilot's mech.
- TERA TEK HANGAR > UNIT COLOURS: pick a scheme for each unit type, or press "Use on every unit type". SAVE HANGAR keeps it for every battle.

### New in 0.14.5: new pilot faces and terrain

- The Pilot Foundry has 8 new pilot faces; pick hair colour, skin tone, background and extras like a scar or earpiece.
- The battlefield uses the new clean pixel terrain.

### New in 0.14.4: clean terrain and clearer nodes

- The terrain has no more speckle; it is cut in high detail from the approved sheet.
- Nodes stand on a platform ringed in their owner's colour (grey = unclaimed) with an element emblem on top.

### New in 0.14.3: clean hex edges

- Every ground hex now has a crisp dark rim and a light bevel, so the board reads cleanly.

### New in 0.14.2: unit animations

- Every mech, droid and support unit now breathes, moves and attacks, and gun units fire with a muzzle flash.

### New in 0.14.1: evolution cocoon

- When your Kaiju evolves on its nest it now sits inside a glowing egg until the next stage hatches out with a burst.
- Atlas mechs now breathe, walk and fire with a muzzle flash.

### New in 0.14.0: three more birds and gray nodes

- On the main menu, the **Kaiju:** button picks which bird leads the Kaiju side: **Ashwing** (fire), **Tidewing** (water), **Galewing** (wind) or **Stonewing** (earth). Each evolves through 3 stages with its own art. (Names and powers are placeholders until the creator decides.)
  - Tidewing walks and swims through shallow and deep water, and heals 2 HP at the start of its turn on or next to water.
  - Galewing gets +1 move, and every hex it can cross costs only 1 move.
  - Stonewing gets +2 armor.
- **Gray nodes:** pick the map **Gray Frontier**. A gray node (G) pays income but builds nothing until you attune it. Click it, then press **ATTUNE TO EARTH / FIRE / WIND / WATER** (5 EP or Biomass). It is ready at your next turn and earns nothing in between. Water needs a shoreline. The Map Builder has a **Gray node** tool too.
- Ashwing is animated at every stage (breathing idle, hover flap when it moves, open-beak fire blast when it attacks).
- Support units use the art thread's new crisp redraws.

### New in 0.13.0: the TERA TEK Hangar

- Main menu: **TERA TEK HANGAR**. Pick a pilot on the left. The big preview shows their mech.
- **Mech line:** medium pilots choose Biomech or Angular (light = Droid, heavy = Atlas).
- **Arsenal:** click an item to swap the rifle, shield, backpack or shoulder mount, or choose None. Hover an item to see its stat change. Stats change against the line's standard loadout, so the standard loadout plays exactly as before.
- **Paint:** pick a piece (Mech, Backpack, Shoulder, Shield, Rifle), then a colour. **Factory colours** resets.
- **Saved loadouts:** type a name and press **Keep this loadout**, then **Apply** it to any pilot.
- Press **SAVE HANGAR**. Every new battle uses these mechs.

### New in 0.12.0: the new art moves

- **Basic droids A, B and C** have their own small sprites (the old stand-in was a big mech).
- **Emberkin** and **Ashbellow** (the fire brood) have their own art, breathe and glow while idle, walk when they move and play their attack when they strike.
- **Mechs carry their arsenal:** each mech line is drawn empty-handed with a rifle, shield, backpack and shoulder weapon on top (swappable in the Hangar in a later build).
- **Stage III Ashwing** flies (hover flap) when it moves and breathes a fire blast when it attacks, with the new 3-plume tail.
- Every unit now slides to its new hex instead of jumping.

### New in 0.11.0: save and resume

- The game **auto-saves at the start of every turn**. Quit any time; on the main menu press **CONTINUE** to pick up the newest save.
- In battle press **Save** (top bar) to keep the battle in one of 5 slots, or to load a slot. **Load game** on the main menu opens the same list.
- A save keeps everything: the map, every unit and its health, Kaiju stages and eggs, mech Mk tiers, research, reserves, cities, remains and fires, resources and the log.
- Pass & Play saves open behind the "pass the device" screen, so nobody sees the other side's turn by accident.
- Saves live in Godot's user folder (`%APPDATA%\Godot\app_userdata\KAIJU NOIDS...\saves`), so updating the game keeps them.

### New in 0.10.1: bigger hexes

- Battles open zoomed in. **Mouse wheel** (or + and -) zooms, **drag** the map (or WASD / arrow keys) to scroll, **Home** shows the whole map.
- Ashwing grows on the map with each stage; at Stage III it towers over a mech.

### New in 0.10.0: the Fire Kaiju (Ashwing Brood)

- The Kaiju side's first commander is now **Ashwing**, a fire bird.
- **Evolve:** park a Kaiju commander on your own HQ, open **SUPPORT** and press **Evolve** (10 Biomass for Stage II, 16 for Stage III). It spends your next turn in a cocoon (armor 0, cannot act), then bursts out bigger and stronger.
- **Scorch:** Ashwing, Emberkin and Ashbellow leave the hex they hit **burning** (flames on the hex) until the Kaiju's next turn. TERA units that start their turn in the fire, or walk into it, take 2 damage. Fire Kaiju are fireproof.
- **Rise from ash:** the first time Ashwing dies it becomes an **Ash Egg**. Kill the egg before it hatches (2 Kaiju turns), or Ashwing comes back at half health, one stage lower.

### What is not in this build yet

Gray adaptive nodes, city districts and Devour, the King of Monsters scenario and a smarter computer opponent are the next steps of Milestone B. Burrowing/tunnelling, Energy and Void units, fog of war and random maps come later. There is no online play.

## 6. Change the balance yourself

All numbers live in two plain text files you can open with Notepad or any text editor:

- `data/prototype_rules.json`: action points, income, costs, DP, commander stats, starting resources.
- `data/milestone_a_scenario.json`: the map layout, node positions, starting units, rosters, support unit stats.

Change a number, save, and press F5 again. If the game will not start after an edit, you probably removed a comma or a quote. Undo your last change.

## 7. Run the automated tests (optional)

The tests check the important rules (capture timing, income, node-only recruiting, reserves, combat, win/loss).

Open a terminal in the project folder and run (replace the Godot path with yours):

```
godot --headless --path . -s res://tests/run_tests.gd
```

On Windows, use the `Godot_v4.7.2-stable_win64_console.exe` that came in the same zip, so the results print in the window.
The last line says how many checks passed and failed.

The pilot and map tools, and the Fire Kaiju, have their own tests:

```
godot --headless --path . -s res://tests/run_front_end_tests.gd
godot --headless --path . -s res://tests/run_fire_tests.gd
godot --path . -s res://tests/run_front_end_ui_tests.gd
godot --path . -s res://tests/run_camera_ui_tests.gd
```

There is also a test that clicks through the real screen with the mouse (menu, handoff screen, selecting and moving a unit, recruiting, End Turn, the Research panel, building a flier at a Wind node, and switching between two units on one hex). It needs a window, so run it **without** `--headless`. A game window opens for a few seconds and closes by itself:

```
godot --path . -s res://tests/run_ui_tests.gd
```
