# How to open and play KAIJU NOIDS (Milestone B1)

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
- **Click a blue hex to move, or a red hex to attack.** Each unit gets 2 action points: one move and one attack per turn, in either order.
- **Capture nodes.** The coloured circles on the map are elemental nodes (E = Earth, F = Fire, Wi = Wind, Wa = Water). Move any unit onto one and keep it there until your next turn. A little flag shows a capture in progress. If the unit leaves or dies first, the capture is cancelled.
- **Income.** At the start of your turn every node you own (and no enemy is standing on) pays 3 resources: **EP** for TERA, **Biomass** for Kaiju. You get no income on your very first turn.
- **Recruit.** Click a node you own. The right-hand panel lists what that node can build. New units appear *on that node* and can act on your next turn. Each node can produce one unit per turn. The HQ cannot recruit.
- **Reserve commanders.** You start with only one commander on the map. The rest of your roster (TERA: the "Four Horsemen" pilots) waits in reserve. Click an owned Earth node, or a node that matches a pilot's element, and pay to deploy one.
- **End Turn** when you are done.

### How to win

- Capture the enemy **HQ** (stand on it and survive until your next turn), or
- Destroy the enemy's commanders when they have no way to bring another one back.

Losing one commander does **not** lose the game if you still have reserves you can deploy.

### New in Milestone B1: air, sea and research

- **Three layers.** A hex can hold one unit in the **air**, one on the **surface** and one **submerged** at the same time. Clicking a hex with two of your units on it again switches between them. Flying units are drawn high up with a shadow and an "AIR" tag; submerged units are drawn dark under ripples with a "SUB" tag.
- **Wind nodes** (Wi) build flying units. They launch straight into the air above the node, even if one of your ground units is standing on it. Fliers cross mountains and sea, but they **cannot capture** nodes and do not contest them.
- **Water nodes** (Wa) sit on a **harbor** (blue quay on the coast). Harbors are where ships and submarines launch and dock; land units can stand there too. Submarines and ships stay on sea and harbor tiles. The Kaiju Amphibious Hunter walks on land and swims at sea, and can capture.
- **Hidden submarines.** Submerged units are invisible to the enemy unless an enemy unit that can detect them is close (submarines, warships, the Amphibious Hunter, and the Recon Drone / Aerial Scout right next to them). A submerged unit that attacks is revealed until the end of the enemy's next turn. Submerged units can only strike targets on water tiles (sea or harbor).
- **Who can hit what.** The unit panel shows each unit's layer and which layers it can hit. Mechs, Kaiju commanders, fighters, fliers and warships can hit air; scouts, tanks, walkers and artillery cannot. Only submarines, sea serpents, warships and the Amphibious Hunter can hit submerged units.
- **Research.** Press **Research** (bottom right). Each element has a cheap **basic** research (+1 income from every node of that element you own) and an **advanced** research that unlocks the second unit at those nodes (Warship, Recon Drone, Heavy Artillery, Tunnel Vehicle and the Kaiju versions). Research is paid with your normal EP or Biomass and stays even if you lose the node.

### What is not in this build yet

Gray adaptive nodes, city districts and Devour, Kaiju evolution and TERA upgrades, the King of Monsters scenario, saving a match, and a smarter computer opponent are the next steps of Milestone B (B2 and B3). Burrowing/tunnelling, Energy and Void units, fog of war and random maps come later. There is no online play.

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

There is also a test that clicks through the real screen with the mouse (menu, handoff screen, selecting and moving a unit, recruiting, End Turn, the Research panel, building a flier at a Wind node, and switching between two units on one hex). It needs a window, so run it **without** `--headless`. A game window opens for a few seconds and closes by itself:

```
godot --path . -s res://tests/run_ui_tests.gd
```
