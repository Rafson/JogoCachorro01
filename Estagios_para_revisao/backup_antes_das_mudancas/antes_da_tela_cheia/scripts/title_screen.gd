extends Control

@export var level_scene_path: String = "res://scenes/level_01.tscn"
@export var credits_text: String = "Feito por Rafson Rafael Silva Agosto/2026"

const GameSave := preload("res://scripts/game_save.gd")
const Pelagens := preload("res://scripts/pelagens.gd")
const Sound := preload("res://scripts/sound.gd")
const DogVoice := preload("res://scripts/dog_voice.gd")
const SlotsScreen := preload("res://scripts/slots_screen.gd")
const OptionsScreen := preload("res://scripts/options_screen.gd")
const CreditsScreen := preload("res://scripts/credits_screen.gd")
const Controle := preload("res://scripts/controle.gd")
const DebugMenu := preload("res://scripts/debug_menu.gd")
const ART := "res://assets/menu/"
## Onde cada cao fica no caminho: posicao das patas e se olha para a esquerda.
const DOG_SPOTS := [[Vector2(918, 706), true], [Vector2(316, 708), false], [Vector2(1046, 710), true]]
const DOG_SCALE := 2.0
const DOG_ACTS := ["sit", "sit", "idle", "look_up", "bark", "crouch"]
## Trecho do rio que aparece ao lado dos botoes.
const RIVER := Rect2(836, 566, 150, 60)

@onready var buttons: Array[TextureRect] = [$MenuNewGame, $MenuOptions, $MenuCredits, $MenuExit]
@onready var logo: TextureRect = $Logo

var selected_option: int = 0
var screen: Control = null
var up_was_down: bool = false
var down_was_down: bool = false
var confirm_was_down: bool = true
var escape_was_down: bool = false
var glow: TextureRect
var paws: Array[TextureRect] = []
var rays: TextureRect
var dogs: Array[AnimatedSprite2D] = []
var act_timers: Array[float] = [2.5, 1.2, 3.8]
var clock: float = 0.0
var logo_home: Vector2
var intro: float = 0.0
var sparkle_timer: float = 0.0

func _ready() -> void:
	GameSave.close_slot()
	Sound.play_music("musica_menu")
	logo_home = logo.position
	logo.pivot_offset = logo.size / 2.0
	for b in buttons:
		b.pivot_offset = b.size / 2.0
	build_scenery()
	animate(0.0)
	DebugMenu.attach(self)
	Controle.ensure()

func picture(file: String, rect: Rect2, before: Node = null) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(ART + file + ".png")
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.position = rect.position
	t.size = rect.size
	add_child(t)
	if before:
		move_child(t, before.get_index())
	return t

func build_scenery() -> void:
	rays = picture("raios", Rect2(0, 0, 1280, 720), logo)
	var light := CanvasItemMaterial.new()
	light.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	rays.material = light
	picture("vinheta", Rect2(0, 0, 1280, 720), logo)
	glow = picture("brilho", Rect2(0, 0, 460, 160), buttons[0])
	glow.pivot_offset = glow.size / 2.0
	for i in 2:
		paws.append(picture("pata", Rect2(0, 0, 36, 36)))
	for i in 3:
		picture("sombra", Rect2(DOG_SPOTS[i][0] - Vector2([84, 150, 70][i], 16), Vector2([84, 150, 70][i] * 2, 28)))
		var dog := AnimatedSprite2D.new()
		dog.scale = Vector2.ONE * DOG_SCALE
		dog.flip_h = DOG_SPOTS[i][1]
		dog.animation_finished.connect(_on_dog_animation_finished.bind(dog))
		add_child(dog)
		dogs.append(dog)
	dress_dogs()
	for i in 3:
		add_child(make_leaves(i))

func make_leaves(kind: int) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = load("%sfolha_%d.png" % [ART, kind])
	p.amount = [9, 5, 4][kind]
	p.lifetime = 11.0
	p.preprocess = 11.0
	p.position = Vector2(560, -20)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(760, 8)
	p.direction = Vector2(0.5, 1)
	p.spread = 22.0
	p.gravity = Vector2(3, 4)
	p.initial_velocity_min = 38.0
	p.initial_velocity_max = 70.0
	p.angle_max = 360.0
	p.angular_velocity_min = -90.0
	p.angular_velocity_max = 90.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	return p

## Os caes do menu usam as pelagens escolhidas em Opcoes.
func dress_dogs() -> void:
	for i in 3:
		dogs[i].sprite_frames = Pelagens.frames(i)
		dogs[i].play("idle")
		var height := dogs[i].sprite_frames.get_frame_texture("idle", 0).get_height()
		dogs[i].position = DOG_SPOTS[i][0] - Vector2(0, (height / 2.0 - 5.0) * DOG_SCALE)

func _on_dog_animation_finished(dog: AnimatedSprite2D) -> void:
	var hold := str(dog.animation) + "_idle"
	dog.play(hold if dog.sprite_frames.has_animation(hold) else "idle")

func update_dogs(delta: float) -> void:
	for i in 3:
		act_timers[i] -= delta
		if act_timers[i] <= 0.0:
			act_timers[i] = randf_range(3.5, 7.5)
			dogs[i].play(DOG_ACTS.pick_random())

func pet(i: int) -> void:
	dogs[i].play("bark")
	dogs[i].set_frame_and_progress(0, 0.0)
	act_timers[i] = 3.0
	Sound.play_ui("latido_" + DogVoice.NAMES[Pelagens.TYPES[i]], -3.0)

func _process(delta: float) -> void:
	handle_input()
	animate(delta)

func animate(delta: float) -> void:
	clock += delta
	intro = minf(1.0, intro + delta / 1.1)
	var drop := ease_back(clampf(intro / 0.6, 0.0, 1.0))
	logo.position = logo_home + Vector2(0.0, (drop - 1.0) * 380.0 + sin(clock * 1.3) * 4.0)
	logo.rotation = sin(clock * 0.9) * 0.008
	rays.modulate.a = 0.42 + 0.16 * sin(clock * 0.55)
	for i in buttons.size():
		var on := i == selected_option
		var goal := 0.84 + 0.012 * sin(clock * 4.0) if on else 0.76
		var shown := clampf((intro - 0.25 - i * 0.1) / 0.4, 0.0, 1.0)
		var b := buttons[i]
		b.scale = b.scale.lerp(Vector2.ONE * goal, 1.0 - exp(-14.0 * delta)) if delta > 0.0 else Vector2.ONE * goal
		b.self_modulate = Color(1.08, 1.05, 1.0) if on else Color(0.86, 0.82, 0.84)
		b.modulate.a = shown
	var chosen := buttons[selected_option]
	var middle := chosen.position + chosen.size / 2.0
	glow.position = middle - glow.size / 2.0
	glow.scale = Vector2(1.06, 0.98) * (chosen.scale.x / 0.84)
	glow.modulate.a = chosen.modulate.a * (0.72 + 0.22 * sin(clock * 4.0))
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		paws[i].position = middle + Vector2(side * (228.0 + 5.0 * sin(clock * 4.0)) - 18.0, -18.0)
		paws[i].modulate.a = chosen.modulate.a
	update_dogs(delta)
	sparkle_timer -= delta
	if sparkle_timer <= 0.0:
		sparkle_timer = randf_range(0.12, 0.4)
		sparkle()

func ease_back(t: float) -> float:
	var u := t - 1.0
	return 1.0 + 2.2 * u * u * u + 1.2 * u * u

func sparkle() -> void:
	var at := RIVER.position + Vector2(randf(), randf()) * RIVER.size
	var s := picture("cintila", Rect2(at, Vector2(18, 18)), logo)
	s.pivot_offset = Vector2(9, 9)
	s.scale = Vector2.ZERO
	var t := s.create_tween()
	t.tween_property(s, "scale", Vector2.ONE * randf_range(0.5, 0.95), 0.3)
	t.tween_property(s, "scale", Vector2.ZERO, 0.45)
	t.tween_callback(s.queue_free)

func handle_input() -> void:
	var up := Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)
	var down := Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)
	var confirm := Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER) or Input.is_key_pressed(KEY_SPACE)

	if screen == null:
		if up and not up_was_down:
			select((selected_option + 3) % 4)
		if down and not down_was_down:
			select((selected_option + 1) % 4)
		if confirm and not confirm_was_down:
			activate_selected()

	up_was_down = up
	down_was_down = down
	confirm_was_down = confirm

func select(i: int) -> void:
	if i != selected_option:
		selected_option = i
		Sound.play_ui("menu_mover")

func activate_selected() -> void:
	Sound.play_ui("menu_ok")
	match selected_option:
		0:
			open_screen(SlotsScreen.new())
			screen.game_chosen.connect(start_game)
		1:
			open_screen(OptionsScreen.new())
		2:
			var credits := CreditsScreen.new()
			credits.credits = credits_text
			open_screen(credits)
		3:
			get_tree().quit()

func open_screen(new_screen: Control) -> void:
	screen = new_screen
	screen.closed.connect(_on_screen_closed)
	add_child(screen)

func _on_screen_closed() -> void:
	screen = null
	dress_dogs()
	# A tecla que fechou a tela nao pode valer tambem para o menu.
	confirm_was_down = true

func start_game() -> void:
	var phase := GameSave.current_phase(GameSave.data)
	get_tree().change_scene_to_file(level_scene_path if phase == 1 else GameSave.phase_scene(phase))

## Area visivel do botao, ja com a escala.
func button_rect(i: int) -> Rect2:
	var b := buttons[i]
	return Rect2(b.position + b.size * 0.12, b.size * 0.76)

func dog_rect(i: int) -> Rect2:
	var half: float = [70.0, 120.0, 55.0][i]
	return Rect2(DOG_SPOTS[i][0] - Vector2(half, half * 1.9), Vector2(half * 2.0, half * 1.9))

func _input(event: InputEvent) -> void:
	# Mouse: passar por cima destaca, clicar ativa; os caes latem se forem clicados.
	if screen != null or not event is InputEventMouse:
		return
	var clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	for i in buttons.size():
		if button_rect(i).has_point(event.position):
			select(i)
			if clicked:
				get_viewport().set_input_as_handled()
				activate_selected()
			return
	if clicked:
		for i in 3:
			if dog_rect(i).has_point(event.position):
				pet(i)
				return
