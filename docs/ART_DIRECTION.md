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
