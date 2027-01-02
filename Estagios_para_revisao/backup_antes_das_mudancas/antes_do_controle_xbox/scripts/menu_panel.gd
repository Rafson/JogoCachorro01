extends Control
## Base das telas abertas a partir do menu principal.

signal closed

const Pelagens := preload("res://scripts/pelagens.gd")
const GameSave := preload("res://scripts/game_save.gd")
const Sound := preload("res://scripts/sound.gd")
const GOLD := Color("f0c84a")
const WOOD := Color("5a2f1a")
const DARK := Color("1a1016")

var hint: Label

func box(bg: Color, border: Color, width: int = 2, radius: int = 10, margin: float = 10.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	return s

static var _bold: FontVariation = null

## Fonte do jogo com traco mais encorpado, para combinar com os botoes.
static func bold_font() -> Font:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 0.75
	return _bold

## Tabua com moldura: "painel"/"botao", e a versao dourada de cada um.
static func wood(piece: String, selected: bool, margin: float = 12.0) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = load("res://assets/menu/%s%s.png" % [piece, "_sel" if selected else ""])
	s.set_texture_margin_all(32.0 if piece == "painel" else 16.0)
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT if piece == "painel" else StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	s.set_content_margin_all(margin)
	return s

func style_button(b: Button, size_px: int, tint: Color = Color.WHITE) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", bold_font())
	b.add_theme_font_size_override("font_size", size_px)
	b.add_theme_color_override("font_outline_color", DARK)
	b.add_theme_constant_override("outline_size", 5)
	for state in ["normal", "hover", "pressed"]:
		var s := wood("botao", state != "normal", 6)
		s.modulate_color = tint.darkened(0.2) if state == "pressed" else tint
		b.add_theme_stylebox_override(state, s)

func text(content: String, size_px: int, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = content
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", bold_font())
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", DARK)
	l.add_theme_constant_override("outline_size", 6)
	return l

func place(node: Control, rect: Rect2, parent: Node = self) -> void:
	node.position = rect.position
	node.size = rect.size
	parent.add_child(node)

func build_frame(title: String, hint_text: String) -> void:
	size = Vector2(1280, 720)
	var back_image := TextureRect.new()
	back_image.texture = load("res://assets/menu/fundo_telas.png")
	place(back_image, Rect2(0, 0, 1280, 720))
	var plaque := Panel.new()
	plaque.add_theme_stylebox_override("panel", wood("botao", true))
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(plaque, Rect2(410, 10, 460, 62))
	var heading := text(title, 34, Color("ffe07a"))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	place(heading, Rect2(410, 8, 460, 62))
	hint = text(hint_text, 17, Color(1, 1, 1, 0.92))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place(hint, Rect2(0, 684, 1280, 28))
	var back := Button.new()
	back.text = "◀ Voltar"
	style_button(back, 18)
	back.pressed.connect(close)
	place(back, Rect2(28, 18, 128, 46))
	# Entrada suave.
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.18)

func close() -> void:
	Sound.play_ui("menu_voltar")
	closed.emit()
	queue_free()

static func is_left_click(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
