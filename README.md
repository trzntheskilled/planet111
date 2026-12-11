# KAIJU NOIDS: THE GREAT SURFACE WAR

Planet 111 Studio. A 2D turn-based tactical hex strategy game made in Godot 4.

**Status:** v0.6.0 playable prototype: Milestone B1-B2 rules (air and sea, research, TERA mech upgrades in the HQ hangar, Twin Shores map), pilot HUD, the approved UI Component Kit v1 and seamless terrain v2 with a 6-hex mountain. Unit art is still draft.

**Engine:** Godot 4.7 (tested with 4.7.2 stable, standard edition, GL Compatibility renderer).

- **How to play:** see [RUN_GAME.md](RUN_GAME.md)
- **What changed:** see [CHANGELOG.md](CHANGELOG.md)
- **Design, canon, art and technical plan:** see `docs/`
- **Balance values (editable):** `data/prototype_rules.json` and `data/milestone_a_scenario.json`
- **Agent instructions:** `CLAUDE.md`

## Project layout
```
project.godot          Godot project file (open this)
scenes/main.tscn       Main scene
scripts/core/          Rules engine, hex math, data loader
scripts/model/         Unit, node and player data
scripts/ai/            Simple computer opponent
scripts/ui/            Battle screen, HUD, board drawing
scripts/front_end/     Main menu, Pilot Foundry, Map Builder, saves
data/                  Editable JSON rules and scenario
assets/                Draft pixel art from the development kit
tests/run_tests.gd     Headless rule tests
docs/                  Development kit documents
```
