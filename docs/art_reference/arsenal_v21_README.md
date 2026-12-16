# Arsenal v2.1 (2026-12-15): same 16 file names as arsenal_v1, redrawn for the 128-cell v2.1 mechs. Draw 1:1 (no 2x).
Transparent, cropped to the item, facing right. Sizes: backpacks ~27-30x20-24, shoulder ~17-26x18-22, shields ~20-34x24-30, rifles ~29-33x14-15.
Anchor rules unchanged (see units_v21/mounts/mounts_v21.json): rifle (30% w, 70% h) at hand_r; shield centre at hand_l; backpack centre at back (behind body); shoulder item bottom-centre at shoulder_top.
Preview on all 12 mechs: loadout_v21_arsenal21_2x.png. Source kaiju_v2/src/v21_arsenal.png, cut with units_v21/cut_units.py GLOBAL=1 4x4.

UPDATE 2026-12-15 (creator: rifles didn't look held; wants swords):
- Rifles recut bigger (~38-41 x 18-19).
- NEW swords: sword_cleaver 56x16, sword_katana 65x11, sword_chain 58x13, sword_plasma 47x9 (hilt left, blade right).
- HOLD RULE (both rifles and swords): draw body, then the item, then redraw the FIST on top = the body's own pixels in box (hx-10, hy-6)..(hx+1, hy+7), where (hx,hy)=hand_r. So the fist wraps the grip.
  rifle: top-left = (hx-4 - int(0.25*w), hy+1 - int(0.75*h))
  sword: top-left = (hx-6 - int(0.22*w), hy-1 - h//2)
- Preview: loadout_rifles_and_swords_2x.png (top row rifles, bottom row swords). Scripts grip_test2.py / sword_test.py.
