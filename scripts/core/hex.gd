extends RefCounted
## Hex grid math. Pointy-top hexes, axial coordinates (q, r) stored as Vector2i.
## Maps are authored as "odd-r" offset rows (col, row) and converted on load.

const DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1),
	Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1),
]
const SQRT3: float = 1.7320508075688772


static func offset_to_axial(col: int, row: int) -> Vector2i:
	return Vector2i(col - ((row - (row & 1)) >> 1), row)


static func axial_to_offset(a: Vector2i) -> Vector2i:
	return Vector2i(a.x + ((a.y - (a.y & 1)) >> 1), a.y)


static func distance(a: Vector2i, b: Vector2i) -> int:
	var dq: int = a.x - b.x
	var dr: int = a.y - b.y
	return (absi(dq) + absi(dq + dr) + absi(dr)) >> 1


static func neighbors(a: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in DIRECTIONS:
		out.append(a + d)
	return out


static func to_pixel(a: Vector2i, size: float) -> Vector2:
	return Vector2(size * SQRT3 * (float(a.x) + float(a.y) / 2.0), size * 1.5 * float(a.y))


static func from_pixel(p: Vector2, size: float) -> Vector2i:
	var q: float = (SQRT3 / 3.0 * p.x - p.y / 3.0) / size
	var r: float = (2.0 / 3.0 * p.y) / size
	return cube_round(q, r)


static func cube_round(fq: float, fr: float) -> Vector2i:
	var fs: float = -fq - fr
	var q: float = roundf(fq)
	var r: float = roundf(fr)
	var s: float = roundf(fs)
	var dq: float = absf(q - fq)
	var dr: float = absf(r - fr)
	var ds: float = absf(s - fs)
	if dq > dr and dq > ds:
		q = -r - s
	elif dr > ds:
		r = -q - s
	return Vector2i(int(q), int(r))


static func corners(center: Vector2, size: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 6:
		var ang: float = deg_to_rad(60.0 * i - 30.0)
		pts.append(center + Vector2(cos(ang), sin(ang)) * size)
	return pts


## Hexes on the straight line from a to b, inclusive. The end points are nudged by a tiny
## fixed offset so lines that run exactly along hex edges always resolve the same way.
static func line(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var n: int = distance(a, b)
	var out: Array[Vector2i] = []
	if n == 0:
		out.append(a)
		return out
	var aq: float = float(a.x) + 1e-6
	var ar: float = float(a.y) + 1e-6
	var bq: float = float(b.x) + 1e-6
	var br: float = float(b.y) + 1e-6
	for i in n + 1:
		var t: float = float(i) / float(n)
		out.append(cube_round(lerpf(aq, bq, t), lerpf(ar, br, t)))
	return out
