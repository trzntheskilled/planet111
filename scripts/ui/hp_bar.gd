class_name HpBar
extends Control
## Segmented pilot-card HP bar: one block per 2 HP up to 20 blocks, green / amber / red by health,
## with the HP numbers drawn on the right. Pixel-snapped, no textures.

var hp: int = 0
var max_hp: int = 1


func set_hp(p_hp: int, p_max: int) -> void:
	hp = p_hp
	max_hp = maxi(1, p_max)
	queue_redraw()


func _draw() -> void:
	var font: Font = get_theme_default_font()
	var label: String = "HP %d / %d" % [hp, max_hp]
	var lw: float = 78.0
	var bar := Rect2(0, 1, maxf(10.0, size.x - lw - 6.0), size.y - 2)
	draw_rect(bar, Color("#0b0c12"))
	draw_rect(bar, Color("#2a3040"), false, 1.0)
	var frac: float = clampf(float(hp) / float(max_hp), 0.0, 1.0)
	var col: Color = Color("#62e6a2") if frac > 0.5 else (Color("#e0b030") if frac > 0.25 else Color("#ff6b78"))
	var blocks: int = clampi(int(ceil(max_hp / 2.0)), 1, 20)
	var inner := bar.grow(-2)
	var bw: float = floorf((inner.size.x - (blocks - 1) * 2.0) / blocks)
	var lit: int = int(ceil(frac * blocks)) if hp > 0 else 0
	for i in blocks:
		var r := Rect2(inner.position.x + i * (bw + 2.0), inner.position.y, bw, inner.size.y)
		draw_rect(r, col if i < lit else Color("#1b2130"))
	draw_string(font, Vector2(size.x - lw, size.y - 2), label, HORIZONTAL_ALIGNMENT_RIGHT, lw, 12, col)
