extends RefCounted

const FACE := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const TICKET := preload("res://art/title/ticket_ready.png")
const TICKET_HOVER := preload("res://art/title/ticket_hover.png")
const TICKET_DOWN := preload("res://art/title/ticket_pressed.png")
const INK := Color("#503445")

static func focus_line() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_width_bottom = 2
	style.border_color = Color("#ffe6a0")
	return style

static func face(texture: Texture2D) -> StyleBoxTexture:
	var skin := StyleBoxTexture.new()
	skin.texture = texture
	skin.content_margin_left = 5
	skin.content_margin_right = 32
	skin.content_margin_bottom = 1
	return skin

static func apply(button: Button) -> void:
	button.add_theme_font_override("font", FACE)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_stylebox_override("normal", face(TICKET))
	button.add_theme_stylebox_override("hover", face(TICKET_HOVER))
	button.add_theme_stylebox_override("pressed", face(TICKET_DOWN))
	# A focused ticket shows its lit face, so the ticket itself is the selection mark.
	button.add_theme_stylebox_override("focus", face(TICKET_HOVER))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(state, INK)
	button.custom_minimum_size = TICKET.get_size()
	button.size = TICKET.get_size()
