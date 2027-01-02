extends Node2D

const WIDTH := 1280.0
const HEIGHT := 720.0
const GameSave := preload("res://scripts/game_save.gd")
const Sound := preload("res://scripts/sound.gd")
const AUTOSAVE_SECONDS := 3.0
const RESTART_CONFIRM_MS := 3000
const TITLE_SCENE := "res://scenes/title_screen.tscn"
const PHASE_2_SCENE := "res://scenes/level_02.tscn"

@export var level_width: float = 1600.0
@export var level_height: float = 620.0
## Velocidade de corrida do Jack Russell, do Mastim e do Shih Tzu.
@export var run_speeds: Vector3 = Vector3(760.0, 440.0, 660.0)
## Distancia (px) entre dois caes para valer como primeiro encontro na fase.
@export var meet_distance: float = 40.0
## Ao passar por um destes pontos, o cachorro passa a renascer nele.
@export var checkpoints: Array[Vector2] = []
@export var camera_smoothing: float = 6.0

@onready var characters: Array[CharacterBody2D] = [$Character1, $Character2, $Character3]
@onready var camera: Camera2D = $Camera2D
@onready var moving_platform: CharacterBody2D = get_node_or_null("MovingPlatform")
@onready var hud: CanvasLayer = get_node_or_null("HUD")
@onready var level_end: Node2D = get_node_or_null("LevelEnd")

## Teclas que chamam cada cao direto, na ordem de characters.
const DogTag := preload("res://scripts/dog_tag.gd")
const TAG_COLORS := [Color("4aa3ff"), Color("ff6257"), Color("56cf6b")]
const DOG_KEYS := [[KEY_1, KEY_KP_1], [KEY_2, KEY_KP_2], [KEY_3, KEY_KP_3]]
## Chamado do Mastim: ate onde os outros escutam, por quantos segundos tentam chegar e o salto ate as costas.
const CALL_REACH := Vector2(800.0, 230.0)
const CALL_SECONDS := 7.0
const MOUNT_JUMP := 700.0
## O latido do Mastim destroi pedras a esta distancia: atras, acima, a frente e abaixo dele.
const BARK_BREAK := Rect2(-70.0, -400.0, 430.0, 550.0)
const LEVEL_END_SIZE := Vector2(60.0, 110.0)

var active_index: int = 0
var music_track: String = "musica_fase"
var score: int = 0
var total_items: int = 0
var end_reached: bool = false
var restart_key_was_down: bool = true
var dog_keys_were_down: Array[bool] = [true, true, true]
## Quem ja se encontrou nesta fase; so estes podem ser escolhidos.
var in_group: Array[bool] = []
## Plaquinha com o numero da tecla que chama cada cachorro.
var tags: Array[DogTag] = []
var item_names: Array[String] = []
var stone_start_y: float = 0.0
var autosave_timer: float = AUTOSAVE_SECONDS
var restart_asked_at: int = -100000
## Chamado do Mastim: segundos que cada um ainda tem para chegar, e quem subiu por causa dele.
var called: Array[float] = [0.0, 0.0, 0.0]
var aboard: Array[bool] = [false, false, false]
var was_scripted: Array[bool] = [false, false, false]

func _ready() -> void:
	add_to_group("game_manager")
	Sound.play_music(music_track)
	for i in characters.size():
		in_group.append(i == active_index)
		characters[i].controllable = (i == active_index)
		characters[i].run_speed = run_speeds[i]
		characters[i].effect_requested.connect(spawn_effect)
		characters[i].z_index = 3 if i == active_index else 2
		var tag := DogTag.new()
		tag.setup(i + 1, TAG_COLORS[i])
		add_child(tag)
		tags.append(tag)
	characters[1].call_requested.connect(call_dogs)
	if moving_platform:
		moving_platform.pusher = characters[1]
		stone_start_y = moving_platform.global_position.y
	for item in get_tree().get_nodes_in_group("collectibles"):
		item_names.append(str(item.name))
	total_items = item_names.size()
	restore_progress()
	prepare_memories()
	update_camera(1.0)

func make_label(content: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = content
	l.z_index = 20
	l.size = Vector2(80, 28)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color("1a1016"))
	l.add_theme_constant_override("outline_size", 7)
	add_child(l)
	return l

func _process(delta: float) -> void:
	if handle_menu_keys():
		return
	if not end_reached:
		update_meetings()
		handle_number_switch()
		update_level_end()
		update_checkpoints()
	autosave(delta)
	update_camera(1.0 - exp(-camera_smoothing * delta))
	update_markers()
	if hud and hud.has_method("update_state"):
		hud.update_state(characters, active_index, GameSave.memory_total(GameSave.data), collected_items(), total_items, in_group)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		save_progress()

func autosave(delta: float) -> void:
	if GameSave.slot == 0 or end_reached:
		return
	GameSave.data["tempo"] = float(GameSave.data.get("tempo", 0.0)) + delta
	autosave_timer -= delta
	if autosave_timer <= 0.0:
		save_progress()

## Grava no jogo aberto o que ja foi conquistado e a situacao atual da fase.
func save_progress() -> void:
	if GameSave.slot == 0:
		return
	autosave_timer = AUTOSAVE_SECONDS
	var d: Dictionary = GameSave.data
	var remaining: Array[String] = []
	for item in get_tree().get_nodes_in_group("collectibles"):
		if not item.is_queued_for_deletion():
			remaining.append(str(item.name))
	var taken: Array = item_names.filter(func(n): return not n in remaining)
	# As conquistas so somam: recomecar a fase nao diminui a porcentagem.
	var found: Array = d.get("itens", [])
	for item_name in taken:
		if not item_name in found:
			found.append(item_name)
	d["itens"] = found
	d["total_itens"] = total_items
	var met: Array = d.get("encontros", [true, false, false])
	for i in in_group.size():
		met[i] = met[i] or in_group[i]
	d["encontros"] = met
	# A pedra conta quando cai no vao, longe de onde comecou.
	d["pedra"] = d.get("pedra", false) or (moving_platform.is_on_floor() and moving_platform.global_position.y - stone_start_y > 20.0)
	d["concluida"] = d.get("concluida", false) or end_reached
	d["recorde"] = maxi(int(d.get("recorde", 0)), score)
	d["estado"] = null
	if not end_reached:
		d["estado"] = current_state(taken)
	GameSave.save_slot()
	show_slot()

func show_slot() -> void:
	if hud and hud.has_method("show_slot"):
		hud.show_slot(GameSave.slot, GameSave.progress(GameSave.data))

func current_state(taken: Array) -> Dictionary:
	var dogs := []
	for c in characters:
		var at: Vector2 = c.spawn_position if c.is_dead else c.global_position
		dogs.append({
			"x": at.x, "y": at.y, "direita": c.facing_right,
			"vida": c.max_health if c.is_dead else c.health,
			"retorno_x": c.spawn_position.x, "retorno_y": c.spawn_position.y,
		})
	var state := {"caes": dogs, "ativo": active_index, "grupo": in_group.duplicate(), "pontos": score, "itens": taken}
	if moving_platform:
		state["pedra_x"] = moving_platform.global_position.x
		state["pedra_y"] = moving_platform.global_position.y
	return state

func restore_progress() -> void:
	if GameSave.slot == 0:
		return
	var state = GameSave.data.get("estado")
	if state is Dictionary and (state.get("caes", []) as Array).size() == characters.size():
		for i in characters.size():
			restore_dog(i, state["caes"][i])
			in_group[i] = state["grupo"][i]
		moving_platform.global_position = Vector2(state["pedra_x"], state["pedra_y"])
		score = int(state["pontos"])
		switch_to(int(state["ativo"]))
		for item in get_tree().get_nodes_in_group("collectibles"):
			if str(item.name) in state["itens"]:
				item.free()
	show_slot()

func restore_dog(i: int, saved: Dictionary) -> void:
	var c := characters[i]
	c.global_position = Vector2(saved["x"], saved["y"])
	c.spawn_position = Vector2(saved["retorno_x"], saved["retorno_y"])
	c.health = clampf(saved["vida"], 1.0, c.max_health)
	c.facing_right = saved["direita"]
	c.reset_physics_interpolation()
	var back := c.get_node_or_null("BackPlatform")
	if back:
		back.global_position = c.global_position + back.local_offset

## Numero desta fase, tirado do nome da cena (level_07.tscn = 7); 0 fora das fases.
func phase_number() -> int:
	return scene_file_path.get_file().trim_prefix("level_").trim_suffix(".tscn").to_int()

## Guarda a memoria no placar do jogo; a mesma nunca conta duas vezes.
func remember(item_name: String) -> void:
	var known := GameSave.memories_of(phase_number())
	if not item_name in known:
		known.append(item_name)

func prepare_memories() -> void:
	var known := GameSave.memories_of(phase_number())
	# Memorias que sairam do mapa desta fase deixam de contar.
	for old in known.filter(func(n): return not n in item_names):
		known.erase(old)
	var waiting := get_tree().get_nodes_in_group("collectibles").filter(func(n): return not n.is_queued_for_deletion())
	var here := waiting.map(func(n): return str(n.name))
	for item_name in item_names:
		if not item_name in here:
			remember(item_name)
	# As que o jogador ja tem de outra visita aparecem apagadas.
	for item in waiting:
		if str(item.name) in known:
			item.modulate.a = 0.4

func collected_items() -> int:
	return total_items - get_tree().get_nodes_in_group("collectibles").size()

func update_checkpoints() -> void:
	for character in characters:
		for point in checkpoints:
			if character.is_on_floor() and not character.is_dead and character.spawn_position.x < point.x and character.global_position.x >= point.x:
				character.spawn_position = point
				save_progress()

func update_level_end() -> void:
	if level_end == null:
		return
	var active := characters[active_index]
	if active.is_dead:
		return
	if Rect2(level_end.global_position - Vector2(30.0, 110.0), LEVEL_END_SIZE).intersects(get_character_rect(active)):
		end_reached = true
		Sound.duck(3.6)
		Sound.play_ui("vitoria")
		active.controllable = false
		save_progress()
		spawn_effect("spark", level_end.global_position + Vector2(30, -90), false)
		show_end_panel()

func show_end_panel() -> void:
	if hud and hud.has_method("show_end"):
		hud.show_end(GameSave.memory_total(GameSave.data), collected_items(), total_items)

## Enter depois da bandeira: segue para a fase 2.
func leave_finished() -> void:
	if GameSave.slot > 0:
		GameSave.data["fase"] = 2
		GameSave.save_slot()
	get_tree().change_scene_to_file(PHASE_2_SCENE)

func clear_saved_state() -> void:
	GameSave.data["estado"] = null

func handle_menu_keys() -> bool:
	var restart_is_down := Input.is_key_pressed(KEY_R)
	var just_pressed := restart_is_down and not restart_key_was_down
	restart_key_was_down = restart_is_down
	if just_pressed:
		# No meio da fase, o recomeco pede confirmacao: ele descarta o ponto salvo.
		if GameSave.slot > 0 and not end_reached and Time.get_ticks_msec() - restart_asked_at > RESTART_CONFIRM_MS:
			restart_asked_at = Time.get_ticks_msec()
			if hud and hud.has_method("show_notice"):
				hud.show_notice("Recomeçar a fase? Aperte R de novo")
			return false
		restart_level()
		return true
	if end_reached and Input.is_key_pressed(KEY_ENTER):
		save_progress()
		leave_finished()
		return true
	if Input.is_key_pressed(KEY_ESCAPE):
		leave_to_title()
		return true
	return false

## Tambem usadas pelo menu de pausa do controle.
func restart_level() -> void:
	if GameSave.slot > 0:
		save_progress()
		clear_saved_state()
		GameSave.save_slot()
	get_tree().reload_current_scene()

func leave_to_title() -> void:
	save_progress()
	get_tree().change_scene_to_file(TITLE_SCENE)

## 1, 2 e 3 passam o controle direto para um cao que ja esta no grupo.
func handle_number_switch() -> void:
	for i in characters.size():
		var is_down: bool = DOG_KEYS[i].any(func(k): return Input.is_key_pressed(k))
		var just_pressed := is_down and not dog_keys_were_down[i]
		dog_keys_were_down[i] = is_down
		if not just_pressed or i == active_index:
			continue
		if not in_group[i]:
			if hud and hud.has_method("show_notice"):
				hud.show_notice("Você ainda não encontrou este cão")
		elif not characters[i].is_dead:
			switch_to(i)

## Um cachorro entra no grupo ao ser alcancado por alguem que ja faz parte dele.
func update_meetings() -> void:
	for i in characters.size():
		if in_group[i] or characters[i].is_dead:
			continue
		var reach := get_character_rect(characters[i]).grow(meet_distance)
		for j in characters.size():
			if in_group[j] and not characters[j].is_dead and reach.intersects(get_character_rect(characters[j])):
				in_group[i] = true
				Sound.play_ui("encontro", -4.0)
				spawn_effect("spark", get_character_rect(characters[i]).get_center(), false)
				if hud and hud.has_method("show_meeting"):
					hud.show_meeting(i)
				save_progress()
				break

func switch_to(i: int) -> void:
	var active := characters[active_index]
	var target := characters[i]
	active.controllable = false
	active.leap_direction = 0
	# Quem assume no meio da corrida continua correndo enquanto a tecla estiver segura.
	target.run_direction = active.run_direction
	active.run_direction = 0
	active.z_index = 2
	target.controllable = true
	target.z_index = 3
	target.bark_timer = 0.0
	# As teclas ainda pressionadas nao contam como novo toque no outro cachorro.
	target.jump_key_was_down = true
	target.bark_key_was_down = true
	active_index = i
	spawn_effect("spark", target.global_position + Vector2(0.0, -get_character_rect(target).size.y - 12.0), false)

# ----- Chamado do Mastim: segurar o latido traz quem esta por perto para as costas dele -----

func _physics_process(delta: float) -> void:
	update_call(delta)
	if characters[1].controllable and characters[1].bark_timer > 0.0:
		break_stones()

## Enquanto o Mastim late, as pedras que vem na direcao dele se quebram antes de chegar.
func break_stones() -> void:
	var mastiff := characters[1]
	for stone in get_tree().get_nodes_in_group("pedras_perigosas"):
		var at: Vector2 = stone.stone_place() - mastiff.global_position
		if not mastiff.facing_right:
			at.x = -at.x
		if BARK_BREAK.has_point(at):
			stone.smash()

## Segurou o latido: quem esta perto vem. Se todos ja subiram, o mesmo chamado manda descer.
func call_dogs() -> void:
	var mastiff := characters[1]
	var coming := false
	var riding: Array[int] = []
	for i in [0, 2]:
		if characters[i].mount == mastiff:
			riding.append(i)
		elif can_call(i):
			if called[i] <= 0.0:
				was_scripted[i] = characters[i].scripted
			called[i] = CALL_SECONDS
			coming = true
	var hen := call_hen()
	if coming or hen == 1:
		return
	if riding.is_empty() and hen == 0:
		hud.show_notice("Não há ninguém por perto para subir no Mastim")
		return
	for i in riding:
		step_down(i)
	dismiss_hen()

## A galinha so acompanha os caes a partir da fase 9. 0: nao esta aqui; 1: vem; 2: ja esta nas costas.
func call_hen() -> int:
	return 0

func dismiss_hen() -> void:
	pass

func can_call(i: int) -> bool:
	var c := characters[i]
	var gap := (c.global_position - characters[1].global_position).abs()
	return in_group[i] and not c.is_dead and gap.x < CALL_REACH.x and gap.y < CALL_REACH.y

## Escorrega das costas para o chao.
func step_down(i: int) -> void:
	var c := characters[i]
	aboard[i] = false
	c.global_position.y += 5.0
	c.mount = null
	c.mount_timer = 0.0

## Vindo para o Mastim ou nas costas dele: nao segue o lider.
func on_call(i: int) -> bool:
	return called[i] > 0.0 or aboard[i]

func stop_call(i: int) -> void:
	called[i] = 0.0
	characters[i].script_velocity = 0.0
	characters[i].scripted = was_scripted[i]

func update_call(delta: float) -> void:
	for i in [0, 2]:
		var c := characters[i]
		if aboard[i]:
			c.script_velocity = 0.0
			if i == active_index or c.is_dead or (c.mount == null and c.is_on_floor()):
				aboard[i] = false
		if called[i] <= 0.0:
			continue
		called[i] -= delta
		if c.mount == characters[1]:
			aboard[i] = true
			stop_call(i)
		elif called[i] <= 0.0 or active_index != 1 or c.is_dead or end_reached:
			stop_call(i)
		else:
			c.scripted = true
			come_to_mastiff(i)

func come_to_mastiff(i: int) -> void:
	var c := characters[i]
	var mastiff := characters[1]
	var gap := mastiff.global_position.x + (-18.0 if i == 0 else 14.0) - c.global_position.x
	c.script_velocity = 0.0 if absf(gap) < 6.0 else signf(gap) * clampf(absf(gap) * 7.0, 40.0, c.run_speed)
	if absf(gap) > 70.0 and not safe_ahead(c, signf(gap)):
		# Perigo no caminho: para na beirada em vez de se machucar.
		stop_call(i)
	elif not c.is_on_floor():
		return
	elif c.global_position.y < mastiff.global_position.y - 90.0 and on_thin_floor(c):
		# Esta em uma plataforma acima dele: desce por ela.
		c.global_position.y += 4.0
	elif absf(gap) > 70.0:
		jump_if_blocked(c)
	elif absf(gap) < 20.0 and c.global_position.y > mastiff.global_position.y - 60.0:
		c.do_jump()
		# Salto curto, so ate as costas: nao alcanca plataformas logo acima.
		c.velocity.y = -MOUNT_JUMP

## De pe em algo que se atravessa por baixo?
func on_thin_floor(c: CharacterBody2D) -> bool:
	for k in c.get_slide_collision_count():
		var hit := c.get_slide_collision(k)
		if hit.get_normal().y < -0.6:
			var body := hit.get_collider() as CollisionObject2D
			return body != null and body.is_shape_owner_one_way_collision_enabled(body.shape_find_owner(hit.get_collider_shape_index()))
	return false

## Sem espinho, fogo ou buraco logo adiante.
func safe_ahead(c: CharacterBody2D, side: float) -> bool:
	var at := c.global_position + Vector2(side * (get_character_rect(c).size.x / 2.0 + 45.0), -12.0)
	if near_hazard(at, 30.0):
		return false
	for item in get_tree().get_nodes_in_group("items"):
		if item.remove_health_enabled or item.is_spike:
			var shape: CollisionShape2D = item.get_node("CollisionShape2D")
			if shape.shape is RectangleShape2D:
				var size: Vector2 = shape.shape.size + Vector2(60.0, 60.0)
				if Rect2(shape.global_position - size / 2.0, size).has_point(at):
					return false
	return not get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(at - Vector2(0.0, 30.0), at + Vector2(0.0, 420.0), 1)).is_empty()

## Perto demais de um perigo das fases 3 em diante?
func near_hazard(at: Vector2, margin: float = 110.0) -> bool:
	return get_tree().get_nodes_in_group("perigos").any(func(h): return h.is_near(at, margin))

## Conduzido pela fase, salta sozinho o que estiver logo a frente.
func jump_if_blocked(c: CharacterBody2D) -> void:
	if not c.is_on_floor() or c.jump_prepare_timer > 0.0:
		return
	var rect := get_character_rect(c)
	var from := Vector2(rect.get_center().x, rect.end.y - 8.0)
	var reach := rect.size.x / 2.0 + 24.0 + absf(c.velocity.x) * 0.13
	var hit := get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from, from + Vector2(signf(c.script_velocity) * reach, 0.0), 1))
	if not hit.is_empty() and absf(hit["normal"].x) > 0.7:
		c.do_jump()

func update_markers() -> void:
	for i in characters.size():
		var dog := characters[i]
		var rect := get_character_rect(dog)
		# So quem ja entrou no grupo atende pelo numero.
		tags[i].visible = not end_reached and in_group[i] and not dog.is_dead
		tags[i].set_active(i == active_index)
		var at := Vector2(rect.get_center().x, rect.position.y - 42.0)
		if not dog.riders.is_empty():
			# Com alguem nas costas, a plaquinha do Mastim vai para o corpo dele.
			at.y = rect.get_center().y - 2.0
		elif i == active_index:
			at.y += sin(Time.get_ticks_msec() / 260.0) * 2.5 - 6.0
		tags[i].position = at

func update_camera(weight: float) -> void:
	var rect := get_character_rect(characters[active_index])
	var target := Vector2(rect.get_center().x + WIDTH * 0.05, rect.end.y - HEIGHT * 0.18)
	target.x = clampf(target.x, WIDTH / 2.0, maxf(WIDTH / 2.0, level_width - WIDTH / 2.0))
	target.y = clampf(target.y, HEIGHT / 2.0, maxf(HEIGHT / 2.0, level_height - HEIGHT / 2.0))
	camera.position = camera.position.lerp(target, weight)

func spawn_effect(effect: String, at: Vector2, flip: bool) -> void:
	var fx := AnimatedSprite2D.new()
	fx.sprite_frames = load("res://assets/fase1/efeitos.tres")
	fx.z_index = 6
	fx.flip_h = flip
	fx.position = at - Vector2(0.0, 12.0 if effect == "dust" else 0.0)
	add_child(fx)
	fx.animation_finished.connect(fx.queue_free)
	fx.play(effect)

func show_pickup(at: Vector2, points: int, healed: float) -> void:
	spawn_effect("spark", at, false)
	Sound.play_ui("moeda", -3.0)
	var l := make_label("+%d" % points, 20, Color("ffe07a") if healed <= 0.0 else Color("8dff9a"))
	l.position = at - Vector2(40.0, 34.0)
	var tween := create_tween()
	tween.tween_property(l, "position:y", l.position.y - 42.0, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.parallel().tween_property(l, "modulate:a", 0.0, 0.7).set_ease(Tween.EASE_IN)
	tween.tween_callback(l.queue_free)

func get_character_rect(character: CharacterBody2D) -> Rect2:
	var shape_node: CollisionShape2D = character.get_node("CollisionShape2D")
	var size: Vector2 = (shape_node.shape as RectangleShape2D).size
	return Rect2(character.global_position + shape_node.position - size / 2.0, size)
