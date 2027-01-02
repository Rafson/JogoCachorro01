extends CanvasLayer
## Controle de Xbox (ou compativel). Traduz os botoes nas teclas que o jogo ja usa, entao fases,
## conversas e menus funcionam sem saber de onde veio o comando. O no fica na raiz da arvore e
## atravessa as trocas de cena. Tambem troca as dicas da tela e cuida da pausa (Start).
##
## Na fase:  direcional ou alavanca andar   A pular   X morder a caixa   B latir   Y latir e trocar
##           LB/RB escolher cao   RT correr   LT arrancada   Start pausa   View menu de debug
## Nos menus: A confirma   B volta   X apaga   Y joga de novo

const Sound := preload("res://scripts/sound.gd")
## Teclas que nenhum teclado comum tem: so o controle manda correr e arrancar por aqui.
const KEY_RUN := KEY_F13
const KEY_DASH := KEY_F14
## Marca os eventos criados aqui, para diferenciar do teclado de verdade.
const MADE_HERE := &"do_controle"
const PRESS := 0.5
const RELEASE := 0.35
const REPEAT_DELAY := 0.42
const REPEAT_EVERY := 0.13
## Logo que a fase termina o A ainda vale pulo: nao pode pular o aviso de fim.
const END_GUARD_MS := 900

const IN_LEVEL := {JOY_BUTTON_A: KEY_SPACE, JOY_BUTTON_B: KEY_C, JOY_BUTTON_X: KEY_Z, JOY_BUTTON_Y: KEY_X}
const IN_MENU := {JOY_BUTTON_A: KEY_ENTER, JOY_BUTTON_B: KEY_ESCAPE, JOY_BUTTON_X: KEY_DELETE, JOY_BUTTON_Y: KEY_R, JOY_BUTTON_START: KEY_ENTER}
const DIRECTIONS := [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]
const DPAD := {JOY_BUTTON_DPAD_LEFT: KEY_LEFT, JOY_BUTTON_DPAD_RIGHT: KEY_RIGHT, JOY_BUTTON_DPAD_UP: KEY_UP, JOY_BUTTON_DPAD_DOWN: KEY_DOWN}
const PAUSE_ITEMS := ["Continuar", "Recomeçar a fase", "Menu inicial"]

## Como cada trecho das dicas fica com o controle na mao. Vale o primeiro que servir.
const WORDS := [
	["Setas andar (3 toques e segurar: correr)", "Direcional andar    RT correr    LT arrancada"],
	["Setas andar", "Direcional andar    LT arrancada"],
	["Setas ou A/D andam", "Direcional anda"],
	["Setas escolhem", "Direcional escolhe"],
	["Toque duas vezes na direção para disparar", "LT dispara para a frente"],
	["Três toques e segure para correr", "Segure RT para correr"],
	["Espaço pula", "A pula"],
	["X latir e trocar", "Y latir e trocar"],
	["X late e passa", "Y late e passa"],
	["C latir", "B latir"],
	["(C)", "(B)"],
	["Z morder", "X morder"],
	["egure Z", "egure X"],
	["1 2 3 escolher cão", "LB RB escolher cão"],
	["R reiniciar    Esc menu", "Start pausar"],
	["segure S ou seta para baixo", "segure o direcional para baixo"],
	["Segure S ", "Segure o direcional para baixo "],
	["Aperte X ou 1", "Aperte Y ou RB"],
	["Aperte X ou 2", "Aperte Y ou RB"],
	["Aperte X ou 3", "Aperte Y ou RB"],
	["perte C", "perte B"],
	["Aperte 1", "Escolha o Jack Russell (LB/RB)"],
	["Aperte 2", "Escolha o Mastim (LB/RB)"],
	["Aperte 3", "Escolha o Shih Tzu (LB/RB)"],
	["Mastim (2)", "Mastim (LB/RB)"],
	["Enter ou Esc:", "A ou B:"],
	["Enter ▼", "A ▼"],
	["Enter:", "A:"],
	["Delete:", "X:"],
	["R: jogar de novo", "Y: jogar de novo"],
	["Esc:", "B:"],
]

static var _instance: Node = null

## Verdadeiro enquanto o ultimo comando veio do controle.
var active: bool = false
## Tecla que cada botao esta segurando agora.
var held: Dictionary = {}
var stick: int = 0
var repeat_timer: float = 0.0
var ended_at: int = -1
var focused: bool = true
## Os testes usam um controle de mentira.
var accept_unknown: bool = false
## Dicas na tela: rotulo -> [texto do teclado, texto mostrado, texto do controle].
var hints: Dictionary = {}
var pause_panel: Control
var pause_title: Label
var pause_lines: Array[Label] = []
var pause_choice: int = 0
var pause_pressed: int = 0

static func ensure() -> void:
	if is_instance_valid(_instance):
		return
	_instance = new()
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_instance)

## Este rotulo mostra uma dica de tecla: acompanha o que o jogador tem na mao.
static func watch(label: Label) -> void:
	label.add_to_group("dicas")

static func translate(content: String) -> String:
	var out := ""
	var i := 0
	while i < content.length():
		var hit: Array = []
		for pair in WORDS:
			if content.substr(i, pair[0].length()) == pair[0]:
				hit = pair
				break
		if hit.is_empty():
			out += content[i]
			i += 1
		else:
			out += hit[1]
			i += hit[0].length()
	return out

func _init() -> void:
	name = "Controle"
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	build_pause()
	Input.joy_connection_changed.connect(_on_connection)

func _notification(what: int) -> void:
	# Com a janela em segundo plano, o controle e de outro programa.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		focused = false
		release_all()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		focused = true

func _on_connection(_device: int, connected: bool) -> void:
	if connected or not active:
		return
	release_all()
	active = false
	if can_pause():
		open_pause("Controle desconectado")

# ----- Situacao do jogo -----

func level() -> Node:
	return get_tree().get_first_node_in_group("game_manager")

func debug_open() -> bool:
	var scene := get_tree().current_scene
	var menu := scene.get_node_or_null("MenuDebug") if scene else null
	return menu != null and menu.panel != null and menu.panel.visible

func talking(game: Node) -> bool:
	return "dialogue" in game and game.dialogue != null and game.dialogue.is_open()

func can_pause() -> bool:
	var game := level()
	return game != null and not game.end_reached and not get_tree().paused

## Tecla que o botao representa agora; 0 se nenhuma.
func key_for(button: int) -> int:
	if DPAD.has(button):
		return DPAD[button]
	var game := level()
	if game == null or debug_open():
		return IN_MENU.get(button, 0)
	if game.end_reached:
		return 0 if ended_at < 0 or Time.get_ticks_msec() - ended_at < END_GUARD_MS else IN_MENU.get(button, 0)
	if talking(game):
		return KEY_ENTER if button in [JOY_BUTTON_A, JOY_BUTTON_X] else 0
	if button == JOY_BUTTON_LEFT_SHOULDER or button == JOY_BUTTON_RIGHT_SHOULDER:
		return dog_key(game, 1 if button == JOY_BUTTON_RIGHT_SHOULDER else -1)
	return IN_LEVEL.get(button, 0)

## Numero do proximo cachorro (ou do anterior) que ja esta no grupo.
func dog_key(game: Node, step: int) -> int:
	var count: int = game.characters.size()
	for n in range(1, count):
		var i := posmod(game.active_index + step * n, count)
		if game.in_group[i] and not game.characters[i].is_dead:
			return KEY_1 + i
	return 0

# ----- Entrada -----

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if focused and (accept_unknown or Input.is_joy_known(event.device)):
			if event is InputEventJoypadButton:
				on_button(event.button_index, event.pressed)
			else:
				on_axis(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and not event.has_meta(MADE_HERE):
		if event.pressed:
			use_pad(false)
		if pause_panel.visible:
			get_viewport().set_input_as_handled()
			# Escolhe ao soltar: com a tecla ainda apertada, a fase tambem obedeceria a ela.
			if event.keycode in DIRECTIONS + [KEY_W, KEY_S]:
				if event.pressed:
					pause_key(event.keycode)
			elif event.pressed:
				pause_pressed = event.keycode
			elif event.keycode == pause_pressed:
				pause_key(event.keycode)
	elif event is InputEventMouseButton:
		use_pad(false)
		if pause_panel.visible:
			get_viewport().set_input_as_handled()

func use_pad(on: bool) -> void:
	if on == active:
		return
	active = on
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if on else Input.MOUSE_MODE_VISIBLE

func on_button(button: int, pressed: bool) -> void:
	if not pressed:
		release("b%d" % button)
		return
	use_pad(true)
	if pause_panel.visible:
		match button:
			JOY_BUTTON_START, JOY_BUTTON_B:
				close_pause()
			_:
				if DPAD.has(button) or button == JOY_BUTTON_A:
					pause_key(DPAD.get(button, KEY_ENTER))
		return
	if button == JOY_BUTTON_BACK:
		tap(KEY_F1)
	elif button == JOY_BUTTON_START and can_pause():
		open_pause("Jogo pausado")
	else:
		press("b%d" % button, key_for(button))

func on_axis(event: InputEventJoypadMotion) -> void:
	var value := event.axis_value
	if event.axis == JOY_AXIS_LEFT_X or event.axis == JOY_AXIS_LEFT_Y:
		move_stick(Vector2(Input.get_joy_axis(event.device, JOY_AXIS_LEFT_X), Input.get_joy_axis(event.device, JOY_AXIS_LEFT_Y)))
	elif event.axis == JOY_AXIS_TRIGGER_RIGHT or event.axis == JOY_AXIS_TRIGGER_LEFT:
		var id := "t%d" % event.axis
		if value < RELEASE:
			release(id)
		elif value > PRESS and not held.has(id) and not pause_panel.visible:
			use_pad(true)
			press(id, KEY_RUN if event.axis == JOY_AXIS_TRIGGER_RIGHT else KEY_DASH)

## Uma direcao por vez: na diagonal vale a mais forte, para nao abaixar andando.
func move_stick(at: Vector2) -> void:
	var limit := RELEASE if stick != 0 else PRESS
	var wanted := 0
	if maxf(absf(at.x), absf(at.y)) > limit:
		if absf(at.x) >= absf(at.y):
			wanted = KEY_RIGHT if at.x > 0.0 else KEY_LEFT
		else:
			wanted = KEY_DOWN if at.y > 0.0 else KEY_UP
	if wanted == stick:
		return
	stick = wanted
	release("alavanca")
	if wanted == 0:
		return
	use_pad(true)
	if pause_panel.visible:
		pause_key(wanted)
	else:
		press("alavanca", wanted)

func press(id: String, key: int) -> void:
	if key == 0 or held.has(id):
		return
	var already := held.values().has(key)
	held[id] = key
	repeat_timer = REPEAT_DELAY
	if not already:
		send(key, true)

func release(id: String) -> void:
	if not held.has(id):
		return
	var key: int = held[id]
	held.erase(id)
	# Direcional e alavanca juntos: so solta quando os dois largarem.
	if not held.values().has(key):
		send(key, false)

func release_all() -> void:
	for id in held.keys():
		release(id)
	stick = 0

func tap(key: int) -> void:
	send(key, true)
	send(key, false)

func send(key: int, pressed: bool, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.set_meta(MADE_HERE, true)
	event.keycode = key as Key
	event.physical_keycode = key as Key
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)

func _process(delta: float) -> void:
	var game := level()
	if game == null or not game.end_reached:
		ended_at = -1
	elif ended_at < 0:
		ended_at = Time.get_ticks_msec()
	# Nos menus, segurar a direcao repete.
	var way := held.values().filter(func(k): return k in DIRECTIONS)
	if not way.is_empty() and (game == null or debug_open()):
		repeat_timer -= delta
		if repeat_timer <= 0.0:
			repeat_timer = REPEAT_EVERY
			send(way[0], true, true)
	if pause_panel.visible and game == null:
		close_pause()
	refresh_hints()

# ----- Dicas na tela -----

func refresh_hints() -> void:
	for label in hints.keys():
		if not is_instance_valid(label):
			hints.erase(label)
	for label: Label in get_tree().get_nodes_in_group("dicas"):
		if not hints.has(label) or label.text != hints[label][1]:
			# Texto novo, posto pelo jogo.
			hints[label] = [label.text, label.text, translate(label.text)]
		var wanted: String = hints[label][2] if active else hints[label][0]
		if wanted != hints[label][1]:
			hints[label][1] = wanted
			label.text = wanted
			if label.get_parent() is PanelContainer:
				label.get_parent().reset_size()

# ----- Pausa -----

func make_label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color("1a1016"))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func build_pause() -> void:
	pause_panel = ColorRect.new()
	(pause_panel as ColorRect).color = Color(0.05, 0.04, 0.1, 0.6)
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("5a2f1a")
	style.border_color = Color("f0c84a")
	style.set_border_width_all(5)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(34)
	frame.add_theme_stylebox_override("panel", style)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 14)
	pause_title = make_label(40, Color("ffe07a"))
	list.add_child(pause_title)
	for i in PAUSE_ITEMS.size():
		var line := make_label(26, Color.WHITE)
		line.custom_minimum_size = Vector2(420, 0)
		pause_lines.append(line)
		list.add_child(line)
	var note := make_label(16, Color(1, 1, 1, 0.8))
	note.text = "Enter: escolher     Esc: voltar ao jogo"
	watch(note)
	list.add_child(note)
	frame.add_child(list)
	center.add_child(frame)
	pause_panel.add_child(center)
	pause_panel.visible = false
	add_child(pause_panel)

func open_pause(title: String) -> void:
	release_all()
	pause_title.text = title
	pause_choice = 0
	pause_pressed = 0
	show_choice()
	pause_panel.visible = true
	get_tree().paused = true
	Sound.play_ui("menu_ok", -4.0)

func close_pause() -> void:
	pause_panel.visible = false
	get_tree().paused = false

func show_choice() -> void:
	for i in pause_lines.size():
		var on := i == pause_choice
		pause_lines[i].text = ("▶ %s ◀" if on else "%s") % PAUSE_ITEMS[i]
		pause_lines[i].add_theme_color_override("font_color", Color("ffe07a") if on else Color(1, 1, 1, 0.75))

func pause_key(key: int) -> void:
	match key:
		KEY_UP, KEY_W, KEY_DOWN, KEY_S:
			pause_choice = posmod(pause_choice + (-1 if key in [KEY_UP, KEY_W] else 1), PAUSE_ITEMS.size())
			show_choice()
			Sound.play_ui("menu_mover", -4.0)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			choose()
		KEY_ESCAPE:
			close_pause()

func choose() -> void:
	var game := level()
	close_pause()
	if game == null or pause_choice == 0:
		return
	if pause_choice == 1:
		# Escolher no menu ja e a confirmacao que o R pediria.
		game.restart_level()
	else:
		game.leave_to_title()
