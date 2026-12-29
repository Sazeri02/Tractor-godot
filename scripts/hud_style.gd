class_name HudStyle
extends RefCounted
## Colours and boxes shared by everything on screen.

const ACCENT := Color(0.99, 0.76, 0.1)
const GOOD := Color(0.42, 0.75, 0.32)
const BAD := Color(0.88, 0.27, 0.2)
const INK := Color(0.98, 0.95, 0.87)
const DARK := Color(0.11, 0.12, 0.15, 0.93)
const TEAL := Color(0.25, 0.91, 0.87)


static var _bold: FontVariation


## Heavy slanted lettering, used for every word on screen.
static func font() -> Font:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 0.9
		_bold.variation_transform = Transform2D(Vector2(0.92, 0.2), Vector2(0.0, 1.0), Vector2.ZERO)
	return _bold


## A dark sign with leaning sides.
static func slant(color := DARK, lean := 0.18) -> StyleBoxFlat:
	var box := panel(color)
	box.skew = Vector2(lean, 0.0)
	box.set_corner_radius_all(6)
	box.content_margin_left = 24
	box.content_margin_right = 24
	box.content_margin_top = 2
	box.content_margin_bottom = 4
	return box


static func panel(color := DARK) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(8)
	box.set_content_margin_all(16)
	return box


static func label(size: int, text := "") -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_override("font", font())
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", INK)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func button(text: String) -> Button:
	var node := Button.new()
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.add_theme_font_override("font", font())
	node.add_theme_font_size_override("font_size", 28)
	for state: String in ["normal", "hover", "pressed"]:
		var shade := ACCENT.lightened(0.15) if state == "hover" else ACCENT
		node.add_theme_stylebox_override(state, panel(shade.darkened(0.15) if state == "pressed" else shade))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, Color(0.13, 0.08, 0.04))
	return node
