# Art direction and asset handoff
Target: crisp detailed 2D pixel art, futuristic ruined cities, continuous natural landscape, selective hex overlay, strong silhouettes, dramatic golden/cyan/purple accents. Camera strategic -> tactical -> cinematic. UI resembles tactical military command interface but remains legible at mobile scale. Nearest-neighbor texture filtering, integer scaling when feasible, sprite bottom anchors and y-sort. Use small vehicles/scouts and tall towers to communicate Kaiju scale. Avoid implying physical collision from sprite bounds; overlay footprint when selected.

## OFFICIAL ART STYLE (locked by Andre, 2026-12-10)
Reference: `docs/art_reference/official_style_sheet_v1.png` (12-unit sheet). Every new sprite, icon and UI element must match it from now on, including the battle UI designed with ChatGPT.
- Crisp, hand-placed-looking pixel art with dark 1-2px outlines, chunky readable silhouettes, three-quarter side view facing right, soft drop shadow under each unit, on a near-black blue-gray backdrop (about #1c1d26).
- Kaiju: charcoal/obsidian bodies (#2a2633 to #4a4152) with molten crimson accents (#e0284a, #ff5a3a), glowing red eyes, bone/ivory claws and spikes (#e8d9b0), gold armor plates on higher stages (#d9a53a), lava-crack veins that grow brighter with each stage. Stage I small and compact, stage II bulkier, stage III huge with gold-tipped spines and a glowing core. Water Kaiju swap crimson for teal glow (#4fd6d0) with splash effects.
- TERA TEK machines: gunmetal and charcoal plating (#3a3d45 to #8a8f99) with hazard gold/yellow stripes (#e0b030), cyan or red sensor lights (#5fe0ff, #ff3a3a), boxy industrial panels, visible rivets and vents. Mechs are tall, broad and blocky with a glowing chest core.
- UI should borrow the same palette: dark panels, gold trim for TERA, crimson trim for Kaiju, cyan for information and highlights, pixel-style bevels, no glossy gradients.
- The sheet is a style reference, not a finished asset pack. The 12 figures are not yet assigned to roster names; Andre decides which unit each one is.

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
