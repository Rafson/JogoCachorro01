extends "res://scripts/menu_panel.gd"
## Opcoes: pelagem de cada cao, volumes e tela cheia. Cada mudanca ja fica gravada.

const DogVoice := preload("res://scripts/dog_voice.gd")
const Tela := preload("res://scripts/tela.gd")
const ROW_TOP := 82.0
const ROW_HEIGHT := 172.0
const THUMB := 66.0
const VOLUMES := [["volume_musica", "Música"], ["volume_sons", "Sons"]]

const ROWS := 6
const SCREEN_ROW := 5

## 0 a 2: caes; 3 e 4: volumes; 5: tela cheia.
var row: int = 0
var panels: Array[Panel] = []
var dogs: Array[AnimatedSprite2D] = []
var names: Array[Label] = []
var thumbs: Array = []
var bars: Array[ProgressBar] = []
var levels: Array[Label] = []
var screen_label: Label

func _ready() -> void:
	build_frame("Opções", "↑ ↓ escolhe a linha     ← → muda     F11: tela cheia     Enter ou Esc: salvar e voltar")
	for i in 3:
		build_dog_row(i)
	for i in VOLUMES.size():
		build_volume_row(i)
	build_screen_row()
	refresh()

func build_dog_row(i: int) -> void:
	var panel := Panel.new()
	place(panel, Rect2(120, ROW_TOP + i * (ROW_HEIGHT + 4.0), 1040, ROW_HEIGHT))
	panel.gui_input.connect(_on_row_input.bind(i))
	panels.append(panel)

	var stage := Panel.new()
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.clip_contents = true
	stage.add_theme_stylebox_override("panel", box(Color("78b0d8"), DARK, 3, 6))
	place(stage, Rect2(30, 16, 250, 140), panel)
	var ground := ColorRect.new()
	ground.color = Color("4aa63a")
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(ground, Rect2(3, 122, 244, 15), stage)
	var grass := ColorRect.new()
	grass.color = Color("9bdc50")
	grass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(grass, Rect2(3, 122, 244, 3), stage)
	var dog := AnimatedSprite2D.new()
	dog.centered = false
	stage.add_child(dog)
	dog.animation_finished.connect(func(): dog.play("idle"))
	dogs.append(dog)

	place(text(Pelagens.NAMES[i], 24, Color("ffe07a")), Rect2(302, 8, 420, 34), panel)
	var coat := text("", 18)
	place(coat, Rect2(302, 40, 600, 28), panel)
	names.append(coat)

	var line: Array[Panel] = []
	for c in Pelagens.COATS[i].size():
		var frame := Panel.new()
		place(frame, Rect2(300 + c * (THUMB + 21.0), 74, THUMB + 12.0, THUMB + 12.0), panel)
		frame.gui_input.connect(_on_thumb_input.bind(i, c))
		var face := TextureRect.new()
		face.texture = Pelagens.portrait(i, c)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		place(face, Rect2(7, 7, 64, 64), frame)
		line.append(frame)
	thumbs.append(line)
	show_coat(i, "idle")

func build_volume_row(i: int) -> void:
	var panel := Panel.new()
	place(panel, small_row(i))
	panel.gui_input.connect(_on_row_input.bind(3 + i))
	panels.append(panel)
	place(text(VOLUMES[i][1], 21, Color("ffe07a")), Rect2(24, 17, 90, 32), panel)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.01
	bar.add_theme_stylebox_override("background", box(Color("2a1c22"), DARK, 2, 6, 0))
	bar.add_theme_stylebox_override("fill", box(GOLD, DARK, 2, 6, 0))
	bar.gui_input.connect(_on_bar_input.bind(i))
	place(bar, Rect2(112, 23, 146, 22), panel)
	bars.append(bar)
	var level := text("", 20)
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	place(level, Rect2(256, 18, 64, 30), panel)
	levels.append(level)

## As tres opcoes de baixo ficam lado a lado.
func small_row(i: int) -> Rect2:
	return Rect2(120 + i * 349.0, ROW_TOP + 3.0 * (ROW_HEIGHT + 4.0), 342, 68)

func build_screen_row() -> void:
	var panel := Panel.new()
	place(panel, small_row(2))
	panel.gui_input.connect(_on_screen_input)
	panels.append(panel)
	place(text("Tela cheia", 21, Color("ffe07a")), Rect2(24, 17, 130, 32), panel)
	screen_label = text("", 20)
	screen_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	place(screen_label, Rect2(150, 18, 170, 30), panel)

func _on_screen_input(event: InputEvent) -> void:
	if is_left_click(event):
		row = SCREEN_ROW
		toggle_screen()

func toggle_screen() -> void:
	if Tela.available():
		Tela.set_full(not Tela.is_full())
	Sound.play_ui("menu_mover")
	refresh()

func _process(_delta: float) -> void:
	# O F11 tambem muda esta opcao.
	var wanted := "◀ Sim ▶" if Tela.is_full() else "◀ Não ▶"
	if not Tela.available():
		wanted = "só fora do editor"
	if screen_label.text != wanted:
		screen_label.text = wanted

func show_coat(i: int, anim: String) -> void:
	var dog := dogs[i]
	dog.sprite_frames = Pelagens.frames(i)
	dog.play(anim)
	var piece := dog.sprite_frames.get_frame_texture("idle", 0).get_size()
	# As patas ficam 5 px acima da base do quadro.
	dog.position = Vector2(roundf((250.0 - piece.x) / 2.0), 129.0 - (piece.y - 5.0))

func refresh() -> void:
	for i in panels.size():
		panels[i].add_theme_stylebox_override("panel", wood("painel" if i < 3 else "botao", i == row))
	for i in 3:
		var coat: int = Pelagens.chosen(i)
		names[i].text = "%s   (%d de %d)" % [Pelagens.COATS[i][coat][1], coat + 1, Pelagens.COATS[i].size()]
		for c in thumbs[i].size():
			var picked: bool = c == coat
			thumbs[i][c].add_theme_stylebox_override("panel", box(Color("f3dcae") if picked else Color("8a6a55"), GOLD if picked else DARK, 4 if picked else 2, 8))
	for i in VOLUMES.size():
		bars[i].value = Sound.volume(VOLUMES[i][0])
		levels[i].text = "%d%%" % roundi(bars[i].value * 100.0)

func go_to_row(i: int) -> void:
	if i != row:
		Sound.play_ui("menu_mover")
	row = i
	refresh()

func pick(i: int, coat: int) -> void:
	row = i
	if coat != Pelagens.chosen(i):
		Pelagens.choose(i, coat)
		show_coat(i, "bark")
		Sound.play_ui("latido_" + DogVoice.NAMES[Pelagens.TYPES[i]], -5.0)
	refresh()

func set_volume(i: int, value: float) -> void:
	row = 3 + i
	Sound.set_volume(VOLUMES[i][0], value)
	Sound.play_ui("menu_mover")
	refresh()

func change(step: int) -> void:
	if row < 3:
		pick(row, posmod(Pelagens.chosen(row) + step, Pelagens.COATS[row].size()))
	elif row == SCREEN_ROW:
		toggle_screen()
	else:
		set_volume(row - 3, Sound.volume(VOLUMES[row - 3][0]) + 0.1 * step)

## Segurar a tecla repete nos volumes, mas nao fica ligando e desligando a tela cheia.
func step_once(step: int, echo: bool) -> void:
	if not (echo and row == SCREEN_ROW):
		change(step)

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed) or is_queued_for_deletion():
		return
	match event.keycode:
		KEY_UP, KEY_W:
			go_to_row(posmod(row - 1, ROWS))
		KEY_DOWN, KEY_S:
			go_to_row(posmod(row + 1, ROWS))
		KEY_LEFT, KEY_A:
			step_once(-1, event.echo)
		KEY_RIGHT, KEY_D:
			step_once(1, event.echo)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE:
			if not event.echo:
				close()
	get_viewport().set_input_as_handled()

func _on_row_input(event: InputEvent, i: int) -> void:
	if is_left_click(event):
		go_to_row(i)

func _on_thumb_input(event: InputEvent, i: int, coat: int) -> void:
	if is_left_click(event):
		pick(i, coat)

func _on_bar_input(event: InputEvent, i: int) -> void:
	var dragging: bool = event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT
	if is_left_click(event) or dragging:
		var value := snappedf(clampf(event.position.x / bars[i].size.x, 0.0, 1.0), 0.1)
		if not is_equal_approx(value, Sound.volume(VOLUMES[i][0])):
			set_volume(i, value)
