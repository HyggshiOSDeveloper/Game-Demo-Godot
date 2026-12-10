class_name GridMath
extends RefCounted

var cols: int = 11
var rows: int = 6
var cell: float = 64.0
var grid_x: float = 40.0
var grid_y: float = 140.0
var grid_w: float = 704.0
var grid_h: float = 384.0

const CELL_MAX := 100.0

func init_grid(win_w: float, win_h: float, new_cols: int = -1, new_rows: int = -1, top_margin: float = 134.0, right_reserve: float = 110.0) -> void:
	if new_cols > 0:
		cols = new_cols
	if new_rows > 0:
		rows = new_rows

	var side_margin := 36.0 * clampf(win_w / 1280.0, 0.6, 1.0)
	var bottom_margin := 30.0 * clampf(win_h / 800.0, 0.6, 1.0)
	var avail_w := maxf(100.0, win_w - side_margin - maxf(side_margin, right_reserve))
	var avail_h := maxf(100.0, win_h - top_margin - bottom_margin)

	cell = minf(avail_w / float(cols), minf(avail_h / float(rows), CELL_MAX))
	cell = maxf(cell, 16.0)

	grid_w = float(cols) * cell
	grid_h = float(rows) * cell
	grid_x = side_margin + (avail_w - grid_w) * 0.5
	grid_y = top_margin + (avail_h - grid_h) * 0.5

func cell_to_pixel(col: int, row: int) -> Vector2:
	return Vector2(
		grid_x + float(col - 1) * cell + cell * 0.5,
		grid_y + float(row - 1) * cell + cell * 0.5
	)

func pixel_to_cell(pos: Vector2) -> Vector2i:
	if pos.x < grid_x or pos.x > grid_x + grid_w or pos.y < grid_y or pos.y > grid_y + grid_h:
		return Vector2i(-1, -1)
	var c := int(floor((pos.x - grid_x) / cell)) + 1
	var r := int(floor((pos.y - grid_y) / cell)) + 1
	return Vector2i(clampi(c, 1, cols), clampi(r, 1, rows))
