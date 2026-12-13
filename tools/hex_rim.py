# Clean-hex experiment: hex mask alpha (no colour-key holes), small palette, speckle removal,
# 2px bevel + dark rim, at 64x74 logical pixels then exact x2.
import sys, numpy as np
from PIL import Image, ImageDraw, ImageFilter
src, dst, ncol = sys.argv[1], sys.argv[2], int(sys.argv[3])
im = Image.open(src).convert('RGBA')
W, H = 64, 74
lo = im.resize((W, H), Image.NEAREST)          # source already 2x2 blocks: exact
rgb = lo.convert('RGB')
a = np.array(lo)[..., 3]
# fill colour-key holes from neighbours before quantizing
arr = np.array(rgb).astype(np.int32)
filled = Image.fromarray(arr.astype(np.uint8)).filter(ImageFilter.MedianFilter(5))
fa = np.array(filled)
arr[a == 0] = fa[a == 0]
img = Image.fromarray(arr.astype(np.uint8))
q = img

out = np.array(q.convert('RGB')).astype(np.int32)
# hex mask (pointy), logical size
mask = Image.new('L', (W, H), 0)
d = ImageDraw.Draw(mask)
pts = [(32, 0), (63.5, 18.5), (63.5, 55.5), (32, 73.5), (0, 55.5), (0, 18.5)]
d.polygon(pts, fill=255)
m = np.array(mask) > 0
# distance-ish rim: pixels whose 4-neighbour is outside the mask
pad = np.pad(m, 1)
edge1 = m & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
er = np.pad(m & ~edge1, 1)
edge2 = (m & ~edge1) & ~(er[:-2, 1:-1] & er[2:, 1:-1] & er[1:-1, :-2] & er[1:-1, 2:])
yy, xx = np.mgrid[0:H, 0:W]
light = (yy < H * 0.5) & (xx < W * 0.62)          # light from the upper left
out[edge2 & light] = np.minimum(out[edge2 & light] * 1.22 + 10, 255)
out[edge2 & ~light] = out[edge2 & ~light] * 0.72
out[edge1] = (out[edge1] * 0.35).astype(np.int32)  # dark rim = the clean hex line
rgba = np.dstack([np.clip(out, 0, 255), m * 255]).astype(np.uint8)
Image.fromarray(rgba, 'RGBA').resize((128, 148), Image.NEAREST).save(dst)
