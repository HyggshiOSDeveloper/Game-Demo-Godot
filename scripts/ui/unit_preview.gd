class_name UnitPreview
extends Control

var unit_key: String = ""

func _init(p_key: String = "", p_size: Vector2 = Vector2(48, 48)) -> void:
	unit_key = p_key
	custom_minimum_size = p_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	if unit_key.is_empty():
		return
	var tex_key := unit_key + "_idle"
	if unit_key.begins_with("soviet_") and unit_key != "soviet_commander":
		tex_key = unit_key
	elif unit_key == "infi_wall":
		tex_key = "infi_wall_idle"
	var tex := AudioMgr.get_texture(tex_key)
	if tex == null:
		tex = AudioMgr.get_texture(unit_key)

	var sz := size
	var pad := 4.0
	var box := Rect2(Vector2(pad, pad), sz - Vector2(pad * 2.0, pad * 2.0))
	if tex != null:
		var tw := float(tex.get_width())
		var th := float(tex.get_height())
		var scale_f := minf(box.size.x / maxf(1.0, tw), box.size.y / maxf(1.0, th))
		var draw_sz := Vector2(tw * scale_f, th * scale_f)
		var draw_pos := box.position + (box.size - draw_sz) * 0.5
		draw_texture_rect(tex, Rect2(draw_pos, draw_sz), false)
		return

	# Vector fallback for Wall-nut & Cherry Bomb
	var c := sz * 0.5
	var r := minf(sz.x, sz.y) * 0.36
	if unit_key == "wallnut":
		draw_circle(c, r, Color(0.58, 0.36, 0.16))
		draw_arc(c, r, 0.0, TAU, 24, Color(0.35, 0.2, 0.08), 2.0)
		draw_circle(c + Vector2(-r * 0.28, -r * 0.15), r * 0.14, Color.WHITE)
		draw_circle(c + Vector2(r * 0.28, -r * 0.15), r * 0.14, Color.WHITE)
		draw_circle(c + Vector2(-r * 0.26, -r * 0.15), r * 0.07, Color.BLACK)
		draw_circle(c + Vector2(r * 0.30, -r * 0.15), r * 0.07, Color.BLACK)
	elif unit_key == "cherrybomb":
		draw_circle(c + Vector2(-r * 0.42, r * 0.25), r * 0.45, Color(0.85, 0.1, 0.1))
		draw_circle(c + Vector2(r * 0.42, r * 0.25), r * 0.45, Color(0.85, 0.1, 0.1))
		draw_line(c + Vector2(-r * 0.42, -r * 0.15), c + Vector2(0.0, -r * 0.8), Color(0.2, 0.7, 0.2), 2.5)
		draw_line(c + Vector2(r * 0.42, -r * 0.15), c + Vector2(0.0, -r * 0.8), Color(0.2, 0.7, 0.2), 2.5)
	else:
		var def: Dictionary = GameData.plants.get(unit_key, {})
		draw_circle(c, r, def.get("color", Color.GRAY))
