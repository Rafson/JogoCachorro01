extends CanvasLayer
## Menu de Debug, no alto da tela: escolhe a fase para onde ir. F1 ou clique abre e fecha.
## So aparece rodando pelo editor ou em exportacao de debug; na versao final ele some sozinho.

const GameSave := preload("res://scripts/game_save.gd")
const TITLE_SCENE := "res://scenes/title_screen.tscn"
const COLUMNS := 4
const GOLD := Color("f0c84a")

var tab: Button
var panel: PanelContainer

## Poe o menu na tela pedida. Entra por ultimo para receber o clique antes das conversas.
static func attach(screen: Node) -> void:
	if OS.is_debug_build():
		screen.add_child.call_deferred(new())

func _init() -> void:
	name = "MenuDebug"
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	tab = make_button("DEBUG  F1", false)
	tab.position = Vector2(790, 17)
	tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tab)

	panel = PanelContainer.new()
	var style := box(Color(0.1, 0.07, 0.12, 0.96), GOLD, 3)
	style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.offset_top = 84.0
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	var title := Label.new()
	title.text = "Ir para qual fase?"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color("ffe07a"))
	list.add_child(title)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	var here := get_tree().current_scene.scene_file_path if get_tree().current_scene else ""
	for n in range(1, GameSave.PHASES + 1):
		var path := GameSave.phase_scene(n)
		var label := "Fase %d" % n
		var phase_name := read_name(path)
		if phase_name != "":
			label += "\n" + phase_name
		var b := make_button(label, path == here)
		b.name = "Fase%d" % n
		b.custom_minimum_size = Vector2(268, 56)
		b.pressed.connect(go_to.bind(path))
		grid.add_child(b)
	list.add_child(grid)
	var home := make_button("Tela inicial", here == TITLE_SCENE)
	home.name = "TelaInicial"
	home.custom_minimum_size = Vector2(0, 40)
	home.pressed.connect(go_to.bind(TITLE_SCENE))
	list.add_child(home)
	var note := Label.new()
	note.text = "O jogo fica pausado com este menu aberto. Fases abertas por aqui começam do início e não gravam no jogo salvo."
	note.add_theme_font_size_override("font_size", 14)
	note.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	list.add_child(note)
	panel.add_child(list)
	panel.visible = false
	add_child(panel)

func box(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(8)
	s.content_margin_left = 12.0
	s.content_margin_right = 12.0
	s.content_margin_top = 5.0
	s.content_margin_bottom = 5.0
	return s

func make_button(label: String, current: bool) -> Button:
	var b := Button.new()
	b.text = label
	# Sem foco: espaco e setas continuam sendo so do jogo.
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_stylebox_override("normal", box(Color("5a2f1a") if current else Color(0.2, 0.15, 0.24, 0.95), GOLD if current else Color("7a6890"), 2))
	b.add_theme_stylebox_override("hover", box(Color("7a4526"), GOLD, 2))
	b.add_theme_stylebox_override("pressed", box(Color("40200f"), GOLD, 2))
	return b

## Nome da fase, lido do arquivo da cena (campo "nome_da_fase").
func read_name(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	while not file.eof_reached():
		var line := file.get_line()
		if line.begins_with("nome_da_fase = "):
			return line.trim_prefix("nome_da_fase = ").trim_prefix("\"").trim_suffix("\"")
	return ""

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_F1 and event.pressed and not event.echo:
		toggle()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and tab.get_global_rect().has_point(event.position):
		toggle()
	elif panel.visible and event is InputEventKey and event.keycode == KEY_ESCAPE:
		# Fecha ao soltar: com a tecla ainda apertada, a fase voltaria ao menu inicial.
		if not event.pressed:
			toggle()
	else:
		return
	get_viewport().set_input_as_handled()

func toggle() -> void:
	panel.visible = not panel.visible
	get_tree().paused = panel.visible

func go_to(path: String) -> void:
	# Guarda o jogo aberto e o fecha, para o teste nao mexer no progresso do jogador.
	var screen := get_tree().current_scene
	if screen.has_method("save_progress"):
		screen.save_progress()
	# O placar de memorias segue junto, para testar o acumulado de uma fase para outra.
	var kept: Variant = GameSave.data.get("memorias")
	GameSave.close_slot()
	if kept is Dictionary:
		GameSave.data = {"memorias": kept.duplicate(true)}
	get_tree().paused = false
	get_tree().change_scene_to_file(path)
