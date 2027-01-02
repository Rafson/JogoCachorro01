extends "res://scripts/game_manager.gd"
## Fases 3 a 8: cada cachorro espera onde foi deixado e a fase termina com os tres na bandeira.

const DialogueBox := preload("res://scripts/dialogue_box.gd")
const LAST_PHASE := GameSave.PHASES
const Rocket := preload("res://scripts/rocket.gd")
const SMALL_ROCKET := preload("res://assets/fase2/foguete_pequeno.png")
const MEDIUM_ROCKET := preload("res://assets/fase2/foguete_medio.png")
const BIG_ROCKET := preload("res://assets/fase2/foguete_grande.png")
const GOAL_RADIUS := 230.0

@export var phase: int = 3
## Quem comeca no controle: 0 Jack Russell, 1 Mastim, 2 Shih Tzu.
@export var first_dog: int = 0
@export var track: String = "musica_fase"
@export var falas: Script
## Velocidade de corrida do Jack Russell, do Mastim e do Shih Tzu.
@export var run_speeds: Vector3 = Vector3(760.0, 440.0, 660.0)

## Segundos entre um foguete e outro, no minimo e no maximo. Zero desliga.
@export var rocket_interval: Vector2 = Vector2(28.0, 55.0)

var rocket_timer: float = 18.0
var shake: float = 0.0
var shake_goal: float = 0.0
var rumble: AudioStreamPlayer
var far_layer: ParallaxLayer
var dialogue: CanvasLayer
## Enquanto for maior que zero, o jogador espera (conversa ou camera mostrando algo).
var locks: int = 0
var look_at_point: Variant = null
var safe_spots: Array[Vector2] = []
var safe_time: Array[float] = [0.0, 0.0, 0.0]
var returning: Array[bool] = [false, false, false]
var told_waiting: int = 0
## Quem os tres encontram na bandeira, se houver alguem na fase.
var hen: Node2D
var meeting: bool = false
var told_bite: bool = false

func _ready() -> void:
	music_track = track
	active_index = first_dog
	dialogue = DialogueBox.new()
	add_child(dialogue)
	dialogue.line_started.connect(_on_line_started)
	super()
	for stone in get_tree().get_nodes_in_group("pedras"):
		stone.pusher = characters[1]
		if stone.leve:
			stone.helper = characters[0]
	rumble = AudioStreamPlayer.new()
	rumble.bus = Sound.EFFECTS_BUS
	add_child(rumble)
	far_layer = ParallaxLayer.new()
	far_layer.motion_scale = Vector2(0.12, 0.0)
	$ParallaxBackground.add_child(far_layer)
	$ParallaxBackground.move_child(far_layer, $ParallaxBackground/Base.get_index())
	for i in characters.size():
		in_group[i] = true
		characters[i].run_speed = run_speeds[i]
		characters[i].floor_snap_length = 16.0
		safe_spots.append(characters[i].global_position)
	characters[0].wall_climb = true
	hen = get_tree().get_first_node_in_group("galinha")
	hud.hint_label.text = "Setas andar (3 toques e segurar: correr)    Espaço pular    X latir e trocar    C latir    1 2 3 escolher cão    R reiniciar    Esc menu"
	if get_tree().get_nodes_in_group("pedras").any(func(s): return s.leve):
		hud.hint_label.text = hud.hint_label.text.replace("    1 2 3", "    Z morder e puxar caixa    1 2 3")
	hud.show_notice("Fase %d" % phase)
	update_camera(1.0)

# ----- Conversas e camera -----

func lock() -> void:
	locks += 1
	characters[active_index].controllable = false

func unlock() -> void:
	locks -= 1
	if locks > 0 or end_reached:
		return
	var dog := characters[active_index]
	dog.controllable = true
	# Teclas ja pressionadas nao contam como novo toque.
	dog.jump_key_was_down = true
	dog.bark_key_was_down = true
	dog.bark_only_key_was_down = true

func play_dialogue(conversa: String, wait: float) -> void:
	var lines: Array = falas.FALAS.get(conversa, []) if falas else []
	if lines.is_empty():
		return
	lock()
	await get_tree().create_timer(wait, false).timeout
	hud.hint_label.visible = false
	dialogue.start(lines)
	await dialogue.finished
	hud.hint_label.visible = true
	look_at_point = null
	unlock()

func _on_line_started(dog: int) -> void:
	if dog >= characters.size():
		look_at_point = hen.global_position
		hen.speak()
		return
	var rect := get_character_rect(characters[dog])
	look_at_point = Vector2(rect.get_center().x, rect.end.y)
	characters[dog].start_bark(false)

## Mostra rapidamente o portao que abriu, se ele estiver fora da tela.
func gate_opened(gate: Node2D) -> void:
	var timed := get_tree().get_nodes_in_group("botoes").any(func(p): return p.canal == gate.canal and p.modo == 2)
	if timed or locks > 0 or end_reached or (absf(gate.global_position.x - camera.position.x) < 560.0 and absf(gate.global_position.y - camera.position.y) < 330.0):
		return
	lock()
	look_at_point = gate.global_position
	await get_tree().create_timer(1.5, false).timeout
	look_at_point = null
	unlock()

func update_camera(weight: float) -> void:
	if look_at_point == null:
		super(weight)
		return
	var at: Vector2 = look_at_point
	var target := Vector2(clampf(at.x, WIDTH / 2.0, level_width - WIDTH / 2.0), clampf(at.y - HEIGHT * 0.18, HEIGHT / 2.0, level_height - HEIGHT / 2.0))
	camera.position = camera.position.lerp(target, weight)

func handle_number_switch() -> void:
	if locks == 0:
		super()

func handle_bark_switch() -> void:
	if locks == 0:
		super()

# ----- Foguetes: de vez em quando um vai embora -----

func _process(delta: float) -> void:
	super(delta)
	shake = lerpf(shake, shake_goal, 1.0 - exp(-3.0 * delta))
	camera.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake)) if shake > 0.05 else Vector2.ZERO
	if rocket_interval.y <= 0.0 or locks > 0 or end_reached:
		return
	rocket_timer -= delta
	if rocket_timer <= 0.0:
		rocket_timer = randf_range(rocket_interval.x, rocket_interval.y)
		launch_rocket()

## Usa um foguete parado na base, se ele estiver a vista; senao, um distante.
func launch_rocket() -> void:
	var r := Rocket.new()
	var power := 1.0
	var parked := parked_rocket()
	if parked:
		var big: bool = parked.name == &"FogueteGrande"
		r.texture = BIG_ROCKET if big else MEDIUM_ROCKET
		r.nozzles.assign([-15.0, 0.0, 15.0] if big else [-7.0, 0.0, 7.0])
		r.flame_scale = 1.15 if big else 0.6
		r.puff_scale = 1.2 if big else 0.7
		r.puff_life = 6.0
		r.ignition = 1.8 if big else 1.0
		r.thrust = 46.0
		r.ground_smoke = true
		r.position = parked.position
		parked.get_parent().add_child(r)
		parked.queue_free()
		r.launch()
		rumble.stream = Sound.pick("foguete_grande")
		rumble.volume_db = -5.0
		power = 2.0
	else:
		var size := randf_range(0.55, 1.0)
		r.texture = SMALL_ROCKET
		r.picture_scale = size
		r.flame_scale = 0.42 * size
		r.puff_scale = 0.42 * size
		r.puff_life = 4.5
		r.start_speed = 45.0
		r.thrust = 34.0
		r.auto_launch = true
		r.position = Vector2(randf_range(160.0, 1120.0), 470.0) - far_layer.position
		far_layer.add_child(r)
		rumble.stream = Sound.pick("foguete_longe")
		rumble.volume_db = -6.0
	rumble.play()
	shake_goal = 2.0 * power
	# Quem esta parado no chao olha para o ceu.
	for i in characters.size():
		var c := characters[i]
		if i != active_index and c.is_on_floor():
			c.scripted = true
			c.script_look_up = true
	await get_tree().create_timer(3.2, false).timeout
	shake_goal = 0.0
	for c in characters:
		c.script_look_up = false
		c.scripted = false

func parked_rocket() -> Node2D:
	for n in ["FogueteMedio", "FogueteGrande"]:
		var parked: Node2D = $ParallaxBackground/Base.get_node_or_null(n)
		if parked and not parked.is_queued_for_deletion():
			var at := parked.get_global_transform_with_canvas().origin
			if at.x > 90.0 and at.x < WIDTH - 90.0 and at.y > 150.0 and at.y < HEIGHT:
				return parked
	return null

# ----- Perigos -----

func _physics_process(delta: float) -> void:
	free_crushed()
	if not told_bite and characters[0].pushing and get_tree().get_nodes_in_group("pedras").any(func(s): return s.leve and s.was_pushed.get(characters[0], false)):
		told_bite = true
		hud.show_notice("Segure Z para morder a corda e puxar")
	for i in characters.size():
		var c := characters[i]
		tilt_on_slope(c, delta)
		# Guarda o ultimo chao firme; as costas do Mastim nao contam.
		if c.is_on_floor() and not returning[i] and not c.is_dead and stands_on_ground(c):
			safe_time[i] += delta
			if safe_time[i] > 0.12 and not near_hazard(c.global_position) and firm_ground(c):
				safe_spots[i] = c.global_position
				c.spawn_position = c.global_position
		else:
			safe_time[i] = 0.0

## Uma caixa que caiu ou foi empurrada em cima de um cachorro o levanta, em vez de prender.
func free_crushed() -> void:
	for stone in get_tree().get_nodes_in_group("pedras"):
		var block: Rect2 = stone.get_rect()
		for c in characters:
			var overlap := get_character_rect(c).intersection(block)
			if not c.is_dead and overlap.size.x > 12.0 and overlap.size.y > 12.0:
				c.global_position.y = block.position.y - 1.0
				c.velocity = Vector2.ZERO

func stands_on_ground(c: CharacterBody2D) -> bool:
	for k in c.get_slide_collision_count():
		var hit := c.get_slide_collision(k)
		if hit.get_normal().y < -0.6:
			# Plataforma movel nao serve: ela pode nao estar mais la na volta.
			return hit.get_collider() is StaticBody2D and not hit.get_collider() is AnimatableBody2D
	return false

## Chao fixo sob as duas pontas do corpo: na beirada o cachorro cairia de novo.
func firm_ground(c: CharacterBody2D) -> bool:
	var rect := get_character_rect(c)
	for x in [rect.position.x + 2.0, rect.end.x - 2.0]:
		var ray := PhysicsRayQueryParameters2D.create(Vector2(x, rect.end.y - 8.0), Vector2(x, rect.end.y + 24.0), 1)
		var hit := get_world_2d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or not hit.collider is StaticBody2D or hit.collider is AnimatableBody2D:
			return false
	return true

## Perto demais do perigo nao serve para voltar: o cachorro se queimaria de novo.
func near_hazard(at: Vector2) -> bool:
	return get_tree().get_nodes_in_group("perigos").any(func(h): return h.is_near(at, 110.0))

func hazard_hit(c: CharacterBody2D, damage: float) -> void:
	var i := characters.find(c)
	if i < 0 or returning[i] or c.is_dead:
		return
	returning[i] = true
	c.blink_timer = 0.0
	c.take_damage(damage)
	if damage > 0.0:
		c.velocity = Vector2(0.0, -420.0)
		c.hurt_timer = 0.45
	await get_tree().create_timer(0.4, false).timeout
	if not c.is_dead:
		c.global_position = safe_spots[i]
		c.velocity = Vector2.ZERO
		c.reset_physics_interpolation()
	returning[i] = false

func tilt_on_slope(c: CharacterBody2D, delta: float) -> void:
	if c.posing:
		return
	var angle := 0.0
	if c.is_on_floor():
		angle = clampf(c.get_floor_normal().angle() + PI / 2.0, -0.5, 0.5)
	c.sprite.rotation = lerp_angle(c.sprite.rotation, angle, 1.0 - exp(-18.0 * delta))
	c.sprite.position.y = absf(tan(c.sprite.rotation)) * get_character_rect(c).size.x * 0.5

# ----- Fim e progresso -----

func update_checkpoints() -> void:
	pass

func update_level_end() -> void:
	if meeting:
		return
	var missing: Array[String] = []
	for i in characters.size():
		var c := characters[i]
		var gap := (c.global_position - level_end.global_position).abs()
		if c.is_dead or gap.x > GOAL_RADIUS or gap.y > 120.0:
			missing.append(hud.NAMES[i])
	if missing.is_empty():
		if characters[active_index].is_on_floor():
			if hen:
				meet_hen()
			else:
				finish()
	elif missing.size() < 3 and missing.size() != told_waiting:
		hud.show_notice("Falta chegar: " + " e ".join(missing))
	told_waiting = missing.size()

## A galinha corre ate os tres e pede ajuda; so depois a fase termina.
func meet_hen() -> void:
	meeting = true
	lock()
	var left := INF
	var right := -INF
	for c in characters:
		var body := get_character_rect(c)
		left = minf(left, body.position.x)
		right = maxf(right, body.end.x)
	await hen.run_to(hen.place_beside(left, right))
	for c in characters:
		c.facing_right = c.global_position.x < hen.global_position.x
	hen.look_to(characters[active_index].global_position.x)
	await play_dialogue(hen.conversa, 0.3)
	# O Enter da ultima fala nao pode fechar tambem o aviso de fim de fase.
	while Input.is_key_pressed(KEY_ENTER):
		await get_tree().process_frame
	await get_tree().create_timer(0.3, false).timeout
	hen.speak()
	finish()

func finish() -> void:
	end_reached = true
	Sound.duck(3.6)
	Sound.play_ui("vitoria")
	for c in characters:
		c.controllable = false
	save_progress()
	if phase == 8 or phase == LAST_PHASE:
		launch_rocket()
	spawn_effect("spark", level_end.global_position + Vector2(30, -90), false)
	var next := "Enter: ir para a fase %d     R: jogar de novo     Esc: menu" % (phase + 1)
	if phase == LAST_PHASE:
		next = "Enter: voltar ao menu     R: jogar de novo"
	var story := story_text()
	hud.show_end_message("Fase %d concluída!" % phase, story + "\nMemórias nesta fase: %d de %d\nTotal de memórias: %d\n\n%s" % [collected_items(), total_items, GameSave.memory_total(GameSave.data), next])

func story_text() -> String:
	return "A galinha vai junto com vocês!" if hen else "Os três se encontraram!"

## Estas fases sao curtas: o jogo guarda em qual delas parou, e ela recomeca do inicio.
func save_progress() -> void:
	if GameSave.slot == 0:
		return
	autosave_timer = AUTOSAVE_SECONDS
	GameSave.data["fase"] = phase
	if end_reached:
		GameSave.finish_phase(phase)
	GameSave.save_slot()
	show_slot()

func restore_progress() -> void:
	if GameSave.slot > 0:
		save_progress()

func clear_saved_state() -> void:
	GameSave.data["fase"] = phase

func show_slot() -> void:
	hud.slot_label.text = "Jogo %d   ·   Fase %d" % [GameSave.slot, phase]

func leave_finished() -> void:
	get_tree().change_scene_to_file(TITLE_SCENE if phase == LAST_PHASE else GameSave.phase_scene(phase + 1))
