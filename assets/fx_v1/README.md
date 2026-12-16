# Element attack FX v1 (2026-12-14)

8 horizontal strips, 5 frames each, 64x64 cells (320x64 PNG). Whole-pixel art meant to be drawn at 2x like the mechs.
Art blocks are 2 cell-px (sampled from ChatGPT sheet src/fx_elements.png at block 6.4, then x2 nearest), so FX read chunky and bold.

| file | origin | frames | frame ms | loop |
|---|---|---|---|---|
| fire_stream.png | left-centre (0,32) | 5 | 70 | no (hold frame 3-4 while breath lasts, then 5) |
| fire_impact.png | centre (32,32) | 5 | 80 | no |
| water_stream.png | left-centre (0,32) | 5 | 70 | no (hold 3-4) |
| water_impact.png | centre (32,32) | 5 | 80 | no |
| wind_stream.png | left-centre (0,32) | 5 | 60 | no (hold 3-4) |
| wind_impact.png | centre (32,32) | 5 | 70 | no |
| earth_stream.png | left-centre (0,32) | 5 | 80 | no (hold 3-4) |
| earth_impact.png | centre (32,32) | 5 | 90 | no |

Streams flow LEFT to RIGHT; flip horizontally for attacks facing left. For a longer reach, repeat frame 3/4 along the line or scale the strip x2.
Cutter: cut_fx.py (kmeans 32 colours, transparent bg).
