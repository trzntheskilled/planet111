# Foundry kit: cut layers v0.1 (2026-12-11)

Cut by Claude from ChatGPT's presentation sheets. Prototype quality: usable for the
customization UI and for testing, not final art.

## mechs/  (rig mech_r_v1)
- 15 files `frame_{a,b,c}_{head,chest,arm_l,arm_r,legs}.png`, each 128x128 RGBA,
  already placed on the shared rig. Ground pivot (64,112).
- Assemble: draw all five at the same position (0,0 of the canvas = pivot minus (64,112)),
  in Z order arm_l 10, legs 20, chest 30, head 40, arm_r 50. No per-part offsets.
- Game scale: shrink the finished 128 composite to 64x64 with nearest-neighbour (pivot 32,56).
- All 243 combinations assemble (see `previews/mech_all_243_combos_64px.png`).
- On this pass the sockets are: waist ~y74, neck ~(66,50), shoulder_l ~(49,52),
  shoulder_r ~(81,54). These replace the guide numbers in CUSTOMIZATION_SPEC.md
  section 4 for these files; see mechs/mech_parts_manifest.json.

## pilots/  (rig pilot_front_v1)
- face_a-d, eyes_a-d, brows_a-d, hair_a-f, clothing_a-d, background_a-d, 128x128 RGBA.
- Draw order: background, clothing, face, eyes, brows, hair. Same position for all.
- Hair is one combined layer here (the sheet drew back and front hair together),
  so long hair cannot yet tuck behind the collar.

## Known limits
- Cut by colour distance from the dark sheet background; a few edge pixels may be lost.
- No palette/colour masks yet (region/shade/emission masks in the spec still to make).
- Idle right-facing pose only; no walk/attack frames.
- Ashwing mutation overlays are not cut yet (need registering against one base pose).
