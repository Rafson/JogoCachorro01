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
## Ha quanto tempo quem esta no controle tenta sair do lugar sem conseguir.
var stuck_time: float = 0.0
var stuck_x: float = 0.0
## Ha quanto tempo ele tenta se mexer sem nenhum espaco, para lado nenhum.
var jammed_time: float = 0.0
const JAMMED_SECONDS := 0.9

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
		characters[i].floor_snap_length = 16.0
		safe_spots.append(characters[i].global_position)
	characters[0].wall_climb = true
	hen = get_tree().get_first_node_in_group("galinha")
	if get_tree().get_nodes_in_group("pedras").any(func(s): return s.leve):
		hud.hint_label.text = hud.hint_label.text.replace("    1 2 3", "    Z puxar caixa    1 2 3")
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
	characters[dog].start_bark()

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
	super(delta)
	free_crushed(delta)
	var dog := characters[active_index]
	if not told_bite and dog.pushing and get_tree().get_nodes_in_group("pedras").any(func(s): return s.leve and s.was_pushed.get(dog, false)):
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

## Nenhuma caixa prende um cachorro. Encaixado entre duas (ou entre uma e a parede), elas se
## afastam um pouco; se nao houver para onde, ou se uma caiu em cima dele, ele sobe na pilha.
func free_crushed(delta: float) -> void:
	var boxes := get_tree().get_nodes_in_group("pedras").filter(func(b): return not b.is_queued_for_deletion())
	for c in characters:
		if c.is_dead or c.biting != null:
			continue
		var body := get_character_rect(c)
		var left: Array = []
		var right: Array = []
		var buried := false
		for box in boxes:
			var block: Rect2 = box.get_rect()
			if minf(block.end.y, body.end.y) - maxf(block.position.y, body.position.y) <= 12.0:
				continue
			var on_right := block.get_center().x > body.get_center().x
			var gap := block.position.x - body.end.x if on_right else body.position.x - block.end.x
			if gap < 1.5:
				(right if on_right else left).append(box)
				buried = buried or gap < -12.0
		if left.is_empty() and right.is_empty():
			continue
		var held_left := not left.is_empty() or against_wall(c, -1.0, boxes)
		var held_right := not right.is_empty() or against_wall(c, 1.0, boxes)
		if not buried and not (held_left and held_right):
			continue
		if buried and climb_out(c, c.global_position.y, boxes):
			continue
		# Os dois lados tentam abrir; basta um conseguir.
		var opened := false
		for box in left:
			opened = make_room(box, minf(3.0 - (body.position.x - box.get_rect().end.x), 4.0) * -1.0, boxes) or opened
		for box in right:
			opened = make_room(box, minf(3.0 - (box.get_rect().position.x - body.end.x), 4.0), boxes) or opened
		if not opened and not buried:
			climb_out(c, c.global_position.y, boxes)
	free_enclosed(delta, boxes)
	free_jammed(delta, boxes)

## Ultimo recurso: sem espaco para os lados nem para cima, volta ao ultimo lugar firme.
func free_jammed(delta: float, boxes: Array) -> void:
	var c := characters[active_index]
	var trying: bool = c.controllable and [KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D, KEY_SPACE].any(func(k): return Input.is_key_pressed(k))
	var walled: bool = not c.is_dead and c.biting == null and not returning[active_index]
	for way in [Vector2(-6.0, 0.0), Vector2(6.0, 0.0), Vector2(0.0, -14.0)]:
		walled = walled and c.test_move(c.global_transform.translated(Vector2(0.0, -1.0)), way)
	if not walled:
		jammed_time = 0.0
		return
	if trying:
		jammed_time += delta
	if jammed_time < JAMMED_SECONDS:
		return
	jammed_time = 0.0
	if climb_out(c, c.global_position.y, boxes):
		return
	# O lugar guardado pode ser justamente este: tenta tambem os lados, cada vez mais longe.
	var spots: Array[Vector2] = [safe_spots[active_index]]
	for step in range(1, 9):
		for side in [-1.0, 1.0]:
			spots.append(c.global_position + Vector2(side * 60.0 * step, -40.0))
			spots.append(c.global_position + Vector2(side * 60.0 * step, -130.0))
	for spot in spots:
		if spot.distance_to(c.global_position) > 30.0 and has_room(c, spot.y, [], spot.x) and not near_hazard(spot):
			c.global_position = spot
			c.velocity = Vector2.ZERO
			c.reset_physics_interpolation()
			return

## Fechado por caixas dos dois lados e por cima, tentando sair sem conseguir: sobe na pilha.
func free_enclosed(delta: float, boxes: Array) -> void:
	var c := characters[active_index]
	var trying: bool = c.controllable and [KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D, KEY_SPACE].any(func(k): return Input.is_key_pressed(k))
	if absf(c.global_position.x - stuck_x) > 8.0 or c.is_dead or c.biting != null:
		stuck_x = c.global_position.x
		stuck_time = 0.0
		return
	if not trying:
		return
	stuck_time += delta
	if stuck_time < 0.5:
		return
	stuck_time = 0.0
	var body := get_character_rect(c)
	var sides := [false, false]
	var roof := INF
	for box in boxes:
		var block: Rect2 = box.get_rect()
		if block.end.y <= body.position.y + 6.0:
			if block.end.x > body.position.x + 1.0 and block.position.x < body.end.x - 1.0 and body.position.y - block.end.y < 130.0:
				roof = minf(roof, block.position.y)
		elif block.position.y < body.end.y - 12.0:
			var on_right := block.get_center().x > body.get_center().x
			if (block.position.x - body.end.x if on_right else body.position.x - block.end.x) < 16.0:
				sides[int(on_right)] = true
	if roof < INF and (sides[0] or against_wall(c, -1.0, boxes)) and (sides[1] or against_wall(c, 1.0, boxes)):
		climb_out(c, roof - 1.0, boxes)

## Encostado em algo fixo deste lado?
func against_wall(c: CharacterBody2D, side: float, boxes: Array) -> bool:
	for box in boxes:
		c.add_collision_exception_with(box)
	var hit := c.test_move(c.global_transform.translated(Vector2(0.0, -6.0)), Vector2(side * 2.0, 0.0))
	for box in boxes:
		c.remove_collision_exception_with(box)
	return hit

## Empurra a caixa dx para o lado, com as que estiverem encostadas nela e em cima dela.
func make_room(box: CharacterBody2D, dx: float, boxes: Array) -> bool:
	var row: Array = [box]
	var i := 0
	while i < row.size():
		var rect: Rect2 = row[i].get_rect()
		var ahead := Rect2(rect.position + Vector2(dx, 4.0), rect.size - Vector2(0.0, 8.0))
		for other in boxes:
			if not other in row and (ahead.intersects(other.get_rect()) or (other.leve and other in row[i].boxes_above())):
				row.append(other)
		for other in boxes:
			if other != row[i]:
				row[i].add_collision_exception_with(other)
		var blocked: bool = row[i].test_move(row[i].global_transform.translated(Vector2(0.0, -2.0)), Vector2(dx, 0.0))
		for other in boxes:
			if other != row[i]:
				row[i].remove_collision_exception_with(other)
		if blocked:
			return false
		i += 1
	for each in row:
		each.global_position.x += dx
	return true

## Sobe para cima da pilha em que o cachorro esta enterrado, se houver espaco la.
func climb_out(c: CharacterBody2D, top: float, boxes: Array) -> bool:
	var body := get_character_rect(c)
	var changed := true
	while changed:
		changed = false
		for box in boxes:
			var block: Rect2 = box.get_rect()
			if block.end.x > body.position.x - 1.5 and block.position.x < body.end.x + 1.5 and block.position.y < top - 2.0 and block.end.y > top - body.size.y + 2.0:
				top = block.position.y - 1.0
				changed = true
	if top >= c.global_position.y or not has_room(c, top, boxes):
		return false
	c.global_position.y = top
	c.velocity = Vector2.ZERO
	return true

## Cabe ali em cima, sem entrar no teto?
func has_room(c: CharacterBody2D, top: float, boxes: Array, x: float = INF) -> bool:
	var shape := RectangleShape2D.new()
	shape.size = get_character_rect(c).size - Vector2(8.0, 8.0)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, Vector2(get_character_rect(c).get_center().x + (0.0 if x == INF else x - c.global_position.x), top - shape.size.y / 2.0 - 4.0))
	query.exclude = (boxes + Array(characters)).map(func(b): return b.get_rid())
	# Plataforma que se atravessa por baixo nao conta como teto.
	return not get_world_2d().direct_space_state.intersect_shape(query, 8).any(func(hit):
		var body: CollisionObject2D = hit.collider
		return not body.is_shape_owner_one_way_collision_enabled(body.shape_find_owner(hit.shape)))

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
