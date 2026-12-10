# Changelog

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
