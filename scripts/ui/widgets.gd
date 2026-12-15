extends RefCounted

const Pal = preload("res://scripts/palette.gd")
const Paths = preload("res://scripts/paths.gd")

const FONT_SIZE := 16


static func label(text: String, color: Color = Pal.PAPER) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_override("font", Data.font)
	node.add_theme_font_size_override("font_size", FONT_SIZE)
	node.add_theme_color_override("font_color", color)
	node.add_theme_constant_override("line_spacing", 2)
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return node


static func style(border: Color = Pal.CREAM, fill: Color = Pal.PANEL) -> StyleBox:
	var frame := Paths.ui_frame()
	if frame != null:
		var textured := StyleBoxTexture.new()
		textured.texture = frame
		textured.texture_margin_left = 8
		textured.texture_margin_right = 8
		textured.texture_margin_top = 8
		textured.texture_margin_bottom = 8
		textured.set_content_margin_all(6)
		textured.modulate_color = Color.WHITE if border == Pal.CREAM else Color(1, 0.95, 0.8)
		return textured
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(3)
	box.set_content_margin_all(6)
	return box


static func button(text: String) -> Button:
	var node := Button.new()
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.add_theme_font_override("font", Data.font)
	node.add_theme_font_size_override("font_size", FONT_SIZE)
	node.add_theme_color_override("font_color", Pal.PAPER)
	node.add_theme_color_override("font_hover_color", Pal.GOLD)
	node.add_theme_color_override("font_pressed_color", Pal.GOLD)
	node.add_theme_color_override("font_disabled_color", Pal.CREAM)
	node.add_theme_stylebox_override("normal", style())
	node.add_theme_stylebox_override("hover", style(Pal.GOLD, Pal.BARK))
	node.add_theme_stylebox_override("pressed", style(Pal.GOLD, Pal.BARK))
	node.add_theme_stylebox_override("disabled", style(Color("5c5348"), Color(0.08, 0.06, 0.05, 0.8)))
	return node


static func hp_color(ratio: float) -> Color:
	if ratio > 0.5:
		return Pal.MOSS
	if ratio > 0.2:
		return Pal.GOLD
	return Pal.BERRY


static func type_color(type_id: String) -> Color:
	match type_id:
		"Blaze":
			return Pal.EMBER
		"Tide":
			return Pal.TIDE
		"Flora":
			return Pal.MOSS
		"Volt":
			return Pal.GOLD
		"Spirit", "Shade", "Mind":
			return Color("8b7ec8")
		_:
			return Pal.CREAM
