# Pilot kit v2 (Pilot Foundry)
All art is 128x128 RGBA, true pixels, draw 1:1 (or integer zoom, nearest).
Draw order: background (or plain #14141c) -> look (recoloured) -> extras.
- looks/look_1..8.png: the 8 approved v2 pilot heads (anime-comic pixel style), transparent bg.
- masks/look_N_hair.png, look_N_skin.png: white = recolourable pixels.
- Recolour (shader or CPU, see pilot_kit_v2.json "recolour"): luminance inside the mask, normalised by the 3rd/97th percentile of that mask on the original look, mapped through a 3-stop ramp [shadow, mid, highlight]. Hair ramps: crimson, blond, cobalt, silver, black, jade. Skin ramps s1 (light) .. s4 (deep). "none" keeps the drawn colours.
- backgrounds/bg_{neon_city,hangar,battlefield,command_bridge}.png.
- extras/{earpiece,scar,bandage,warpaint}.png: top-left = anchor - pivot; anchor per look in the manifest ("ear", "eye", "cheek").
- Looks 3 and 6 (braids): hair recolour only reaches the highlights; fine for v1.
- recolor.py / extras.py = reference implementation that made the previews.
