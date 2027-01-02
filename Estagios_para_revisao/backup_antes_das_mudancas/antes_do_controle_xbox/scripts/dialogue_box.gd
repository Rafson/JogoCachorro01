extends CanvasLayer
## Caixa de dialogo com retrato. Enter, Espaco ou clique completam a fala e depois avancam.

signal line_started(dog: int)
signal finished

const Pelagens := preload("res://scripts/pelagens.gd")
const Sound := preload("res://scripts/sound.gd")
const SPEAKERS := {"jack": 0, "mastim": 1, "shih": 2, "galinha": 3}
const NAMES := ["Jack Russell", "Mastim", "Shih Tzu", "Galinha"]
const COLORS := [Color("4aa3ff"), Color("ff6257"), Color("56cf6b"), Color("ff9a3c")]
const HEN_FACE := preload("res://assets/fase1/portrait_galinha.png")
const LETTERS_PER_SECOND := 42.0

var lines: Array = []
var index: int = -1
var shown: float = 0.0
var clock: float = 0.0
var panel: Panel
var face: TextureRect
var speaker: Label
var words: Label
var arrow: Label

func _ready() -> void:
	layer = 5
	panel = Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.24, 0.13, 0.09, 0.95)
	style.border_color = Color("f0c84a")
	style.set_border_width_all(4)
	style.set_corner_radius_all(12)
	panel.add_theme_stylebox_override("panel", style)
	panel.position = Vector2(140, 566)
	panel.size = Vector2(1000, 140)
	add_child(panel)
	face = TextureRect.new()
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.position = Vector2(20, 18)
	face.size = Vector2(104, 104)
	panel.add_child(face)
	speaker = make_label(22, Rect2(146, 12, 600, 32))
	words = make_label(21, Rect2(146, 46, 826, 86))
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	arrow = make_label(16, Rect2(780, 106, 200, 26))
	arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	arrow.text = "Enter ▼"
	arrow.add_theme_color_override("font_color", Color("ffe07a"))
	panel.visible = false

func make_label(size: int, rect: Rect2) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color("1a1016"))
	l.add_theme_constant_override("outline_size", 5)
	l.position = rect.position
	l.size = rect.size
	panel.add_child(l)
	return l

func start(new_lines: Array) -> void:
	lines = new_lines
	index = -1
	advance()

func is_open() -> bool:
	return panel.visible

func advance() -> void:
	index += 1
	if index >= lines.size():
		panel.visible = false
		finished.emit()
		return
	var dog: int = SPEAKERS[lines[index][0]]
	face.texture = HEN_FACE if dog == 3 else Pelagens.portrait(dog)
	speaker.text = NAMES[dog]
	speaker.add_theme_color_override("font_color", COLORS[dog].lightened(0.3))
	words.text = lines[index][1]
	words.visible_characters = 0
	shown = 0.0
	arrow.visible = false
	panel.visible = true
	line_started.emit(dog)

func _process(delta: float) -> void:
	if not panel.visible:
		return
	clock += delta
	shown += delta * LETTERS_PER_SECOND
	words.visible_characters = mini(int(shown), words.text.length())
	arrow.visible = shown >= words.text.length()
	arrow.modulate.a = 0.6 + 0.4 * sin(clock * 6.0)

func _input(event: InputEvent) -> void:
	if not panel.visible:
		return
	var key: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if not key and not click:
		return
	get_viewport().set_input_as_handled()
	if shown < words.text.length():
		shown = words.text.length()
	else:
		Sound.play_ui("menu_mover", -6.0)
		advance()
