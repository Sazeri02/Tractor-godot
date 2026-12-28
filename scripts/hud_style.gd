class_name HudStyle
extends RefCounted
## Colours and boxes shared by everything on screen.

const ACCENT := Color(0.96, 0.66, 0.14)
const GOOD := Color(0.42, 0.75, 0.32)
const BAD := Color(0.88, 0.27, 0.2)
## The ghost's teal.
const GHOST := Color(0.28, 0.91, 0.85)
const INK := Color(0.97, 0.95, 0.91)


static func panel(color := Color(0.1, 0.07, 0.05, 0.72)) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(8)
	box.set_content_margin_all(16)
	return box


static func label(size: int, text := "") -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", INK)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func button(text: String) -> Button:
	var node := Button.new()
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.add_theme_font_size_override("font_size", 24)
	for state: String in ["normal", "hover", "pressed"]:
		var shade := ACCENT.lightened(0.15) if state == "hover" else ACCENT
		node.add_theme_stylebox_override(state, panel(shade.darkened(0.15) if state == "pressed" else shade))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		node.add_theme_color_override(state, Color(0.13, 0.08, 0.04))
	return node
