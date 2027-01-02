extends "res://scripts/game_manager.gd"
## Fase 2: caminhada dos tres caes ao lado da base de foguetes.
## Abertura: decolagem, dialogo, os tres saem andando e o jogador assume.

const Dialogos := preload("res://scripts/dialogos_fase_2.gd")
const DialogueBox := preload("res://scripts/dialogue_box.gd")
const Rocket := preload("res://scripts/rocket.gd")
## Muda quando o mapa muda: um ponto salvo no mapa antigo poderia cair dentro de um morro.
const MAP_VERSION := 3
const SPIKES_LAYER := 8
## Distancia entre a parede direita do paredao e a coluna onde os cachorros saltam de degrau em degrau.
const CLIMB_COLUMN := 110.0
## Comprimento dos degraus do paredao, a partir da parede.
const LEDGES_REACH := 330.0
const SMALL_ROCKET := preload("res://assets/fase2/foguete_pequeno.png")

## Segundos entre um foguete pequeno e outro, no minimo e no maximo.
@export var rocket_interval: Vector2 = Vector2(6.0, 12.0)
## Quanto a tela treme (px) na decolagem da abertura e nos foguetes distantes.
@export var big_shake: float = 9.0
@export var small_shake: float = 2.2
## Distancia que cada companheiro guarda de quem esta na frente.
@export var follow_gaps: Vector2 = Vector2(135.0, 260.0)
## Velocidade de corrida do Jack Russell, do Mastim e do Shih Tzu.
@export var run_speeds: Vector3 = Vector3(760.0, 440.0, 660.0)
## Quem fica para tras alem desta distancia acelera, para nao se perder do grupo.
@export var max_lag: float = 300.0
@export var auto_walk_seconds: float = 2.4
@export var auto_walk_speed: float = 170.0

@onready var far_layer: ParallaxLayer = $ParallaxBackground/FoguetesDistantes
@onready var big_rocket: Node2D = $ParallaxBackground/Base/FogueteGrande
@onready var mountain: Node2D = $Montanha
@onready var cliff: Node2D = $Paredao
@onready var lift: AnimatableBody2D = $Mecanismos/PlataformaA1
@onready var lift_button: Area2D = $Mecanismos/BotaoA1
@onready var second_rocket: Node2D = $ParallaxBackground/Base/FogueteMedio

var in_intro: bool = false
var walking: bool = false
var shake: float = 0.0
var shake_goal: float = 0.0
var shake_time: float = 0.0
var rocket_timer: float = 5.0
var last_speaker: int = -1
## Ultima dica dada sobre a plataforma A1 (0: nenhuma).
var lift_hint: int = 0
var dialogue: CanvasLayer
var rumble: AudioStreamPlayer
var big_rumble: AudioStreamPlayer

func _ready() -> void:
	music_track = "musica_fase_2"
	rumble = make_rumble()
	big_rumble = make_rumble()
	dialogue = DialogueBox.new()
	add_child(dialogue)
	dialogue.line_started.connect(_on_line_started)
	if GameSave.slot > 0:
		var saved = phase_data().get("estado")
		if saved is Dictionary and int(saved.get("mapa", 1)) != MAP_VERSION:
			phase_data()["estado"] = null
	super()
	for i in characters.size():
		in_group[i] = true
		characters[i].scripted = true
		characters[i].run_speed = run_speeds[i]
		# Mantem as patas no chao ao descer as rampas correndo.
		characters[i].floor_snap_length = 16.0
	# O Shih Tzu passa por baixo das tabuas e entra na montanha; os outros sobem por elas.
	for ramp in mountain.ramps:
		ramp.add_collision_exception_with(characters[2])
	hud.hint_label.text = "Setas andar (3 toques e segurar: correr)    Espaço pular    X latir e trocar    C latir    1 2 3 escolher cão    R reiniciar    Esc menu"
	if GameSave.slot > 0 and phase_data().get("estado") is Dictionary:
		big_rocket.queue_free()
		second_rocket.queue_free()
	else:
		play_intro()

func make_rumble() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = Sound.EFFECTS_BUS
	add_child(p)
	return p

# ----- Abertura -----

func play_intro() -> void:
	in_intro = true
	for tag in tags:
		tag.visible = false
	hud.hint_label.visible = false
	for c in characters:
		c.controllable = false
	characters[0].facing_right = false
	hud.show_notice("Fase 2")
	await pause(2.4)
	# Ignicao: barulho, tremor e os caes se viram para a base.
	big_rumble.stream = Sound.pick("foguete_grande")
	big_rumble.play()
	Sound.duck(9.0)
	big_rocket.launch()
	shake_goal = big_shake
	await pause(0.7)
	for c in characters:
		c.facing_right = true
	for i in [0, 2, 1]:
		characters[i].start_bark(false)
		await pause(0.45)
	for c in characters:
		c.script_look_up = true
	await pause(2.6)
	second_rocket.launch()
	await pause(2.4)
	shake_goal = small_shake
	await pause(1.8)
	shake_goal = 0.0
	for c in characters:
		c.script_look_up = false
	dialogue.start(Dialogos.ABERTURA)
	await dialogue.finished
	# Os tres saem andando juntos; depois o jogador assume.
	for c in characters:
		c.facing_right = true
	walking = true
	await pause(auto_walk_seconds)
	walking = false
	in_intro = false
	for c in characters:
		c.script_velocity = 0.0
	characters[active_index].controllable = true
	# Teclas ja pressionadas nao contam como novo toque.
	characters[active_index].jump_key_was_down = true
	characters[active_index].bark_key_was_down = true
	characters[active_index].bark_only_key_was_down = true
	hud.hint_label.visible = true
	save_progress()

func pause(seconds: float) -> Signal:
	return get_tree().create_timer(seconds, false).timeout

func _on_line_started(dog: int) -> void:
	var who := characters[dog]
	for c in characters:
		if c != who:
			c.facing_right = who.global_position.x > c.global_position.x
	if last_speaker >= 0 and last_speaker != dog:
		who.facing_right = characters[last_speaker].global_position.x > who.global_position.x
	last_speaker = dog
	who.start_bark(false)

# ----- Andamento -----

func _process(delta: float) -> void:
	if in_intro:
		if handle_menu_keys():
			return
		update_camera(1.0 - exp(-camera_smoothing * delta))
		hud.update_state(characters, active_index, score, collected_items(), total_items, in_group)
	else:
		super(delta)
		if is_queued_for_deletion() or not is_inside_tree():
			return
	if not in_intro and not end_reached:
		give_lift_hint()
	update_far_rockets(delta)
	shake_time += delta
	shake = move_toward(shake, shake_goal, delta * 5.0)
	camera.offset = Vector2(sin(shake_time * 47.0) + sin(shake_time * 31.0), sin(shake_time * 53.0) + cos(shake_time * 37.0)) * 0.5 * shake

func _physics_process(delta: float) -> void:
	for c in characters:
		tilt_on_slope(c, delta)
	if walking:
		for c in characters:
			c.script_velocity = auto_walk_speed
	elif not in_intro:
		follow_leader()
	for c in characters:
		if not c.controllable and not in_intro and not end_reached and cross_cliff(c):
			continue
		if not c.controllable and c.script_velocity != 0.0:
			jump_if_blocked(c)
		if not c.controllable and not in_intro and not end_reached and not over_passage(c):
			climb_to_leader(c)

## Dentro ou em cima da montanha, ou embaixo do paredao: ali nao se salta atras do lider.
func over_passage(c: CharacterBody2D) -> bool:
	var x := c.global_position.x
	if x > mountain.topo[0].x - mountain.tabuas - 60.0 and x < mountain.topo[-1].x + mountain.tabuas + 60.0:
		return true
	return c == characters[2] and x > cliff.topo[0].x - LEDGES_REACH and x < cliff.topo[-1].x + LEDGES_REACH

## Leva quem acompanha o grupo para o outro lado do paredao. O Shih Tzu passa pela fresta;
## os outros usam a plataforma A1 na esquerda e os degraus na direita.
## Verdadeiro enquanto conduz o cachorro.
func cross_cliff(c: CharacterBody2D) -> bool:
	var leader := characters[active_index]
	if c.is_dead or c.mount == leader:
		return false
	var left: float = cliff.topo[0].x
	var right: float = cliff.topo[-1].x
	var at := c.global_position
	if at.x < left + 70.0 and at.x > left - LEDGES_REACH - 120.0:
		if c == characters[2]:
			return leader.global_position.x > left and at.x < left and drop_down(c)
		return ride_lift(c, leader, left)
	if at.x > right and at.x < right + LEDGES_REACH + 120.0 and leader.global_position.x < right and at.y > cliff.topo[0].y + 4.0:
		return drop_down(c) if c == characters[2] else climb_ledges(c, right + CLIMB_COLUMN)
	return false

## Os degraus e a plataforma so seguram por cima: um passo para baixo e o Shih Tzu atravessa.
func drop_down(c: CharacterBody2D) -> bool:
	if c.global_position.y > cliff.base - 90.0 or c.global_position.y < cliff.topo[0].y + 4.0:
		return false
	c.script_velocity = 0.0
	if c.is_on_floor():
		c.global_position.y += 4.0
	return true

## Embarca na plataforma A1, espera ela subir e desce dela no alto do paredao.
func ride_lift(c: CharacterBody2D, leader: CharacterBody2D, left: float) -> bool:
	var beyond: bool = leader.global_position.x > left
	if not beyond and not lift.carries(leader):
		return false
	var at := c.global_position
	if at.y < cliff.topo[0].y + 12.0:
		if beyond:
			c.script_velocity = minf(c.run_speed, 340.0)
		return beyond
	if at.x > left:
		return false
	# Lado a lado na plataforma: o Jack Russell atras, o Mastim na frente.
	var gap := lift.global_position.x + (-60.0 if c == characters[0] else 45.0) - at.x
	c.script_velocity = 0.0 if absf(gap) < 10.0 else signf(gap) * clampf(absf(gap) * 6.0, 50.0, c.run_speed)
	if lift.carries(c):
		return true
	if absf(gap) > 40.0:
		jump_if_blocked(c)
	elif c.is_on_floor() and at.y > cliff.base - 10.0 and lift.global_position.y > cliff.base - 90.0:
		c.do_jump()
	return true

func climb_ledges(c: CharacterBody2D, column: float) -> bool:
	var gap := column - c.global_position.x
	if absf(gap) > 70.0 and c.global_position.y > cliff.base - 90.0:
		c.script_velocity = signf(gap) * minf(c.run_speed, 120.0 + absf(gap) * 3.0)
		jump_if_blocked(c)
		return true
	c.script_velocity = 0.0 if absf(gap) < 10.0 else signf(gap) * clampf(absf(gap) * 6.0, 50.0, 260.0)
	if c.is_on_floor() and absf(gap) < 24.0 and absf(c.velocity.x) < 150.0:
		c.do_jump()
	return true

# ----- Plataforma A1 -----

## Chamado pela plataforma quando o botao a liga.
func gate_opened(_lift: Node2D) -> void:
	hud.show_notice("Plataforma ligada! Agora o Jack Russell e o Mastim podem subir")
	save_progress()

## Alguem do grupo ainda nao atravessou o paredao?
func someone_behind() -> bool:
	return characters.any(func(c): return c.global_position.x < cliff.topo[-1].x)

## Explica o botao a quem chega na plataforma parada ou segue sem liga-la.
func give_lift_hint() -> void:
	if lift.is_on():
		return
	var x := characters[active_index].global_position.x
	var wanted := 0
	if active_index != 2 and absf(x - lift.global_position.x) < 170.0:
		wanted = 1
	elif x > cliff.topo[-1].x + 700.0 and someone_behind():
		wanted = 2
	if wanted != 0 and wanted != lift_hint:
		hud.show_notice("Plataforma desligada: o Shih Tzu passa pela fresta e alcança o botão lá em cima" if wanted == 1 else "Os outros ficaram para trás: volte e aperte o botão no alto do paredão")
	lift_hint = wanted

## A bandeira so vale quando todos passaram do paredao.
func update_level_end() -> void:
	if someone_behind():
		return
	super()

## Inclina o desenho do cachorro nas rampas.
func tilt_on_slope(c: CharacterBody2D, delta: float) -> void:
	if c.posing:
		return
	var angle := 0.0
	if c.is_on_floor():
		angle = clampf(c.get_floor_normal().angle() + PI / 2.0, -0.5, 0.5)
	c.sprite.rotation = lerp_angle(c.sprite.rotation, angle, 1.0 - exp(-18.0 * delta))
	c.sprite.position.y = absf(tan(c.sprite.rotation)) * get_character_rect(c).size.x * 0.5

## Se o cachorro ativo subiu em uma plataforma, os outros sobem quando passam por baixo dela.
func climb_to_leader(c: CharacterBody2D) -> void:
	var leader := characters[active_index]
	if not c.is_on_floor() or not leader.is_on_floor() or leader.global_position.y > c.global_position.y - 60.0:
		return
	var from := c.global_position - Vector2(0.0, 6.0)
	var hit := get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from, from - Vector2(0.0, 118.0), 1))
	if not hit.is_empty():
		c.do_jump()

## Os companheiros saltam sozinhos quando ha um obstaculo logo a frente.
func jump_if_blocked(c: CharacterBody2D) -> void:
	if not c.is_on_floor() or c.jump_prepare_timer > 0.0:
		return
	var rect := get_character_rect(c)
	var side := signf(c.script_velocity)
	var from := Vector2(rect.get_center().x, rect.end.y - 6.0)
	var reach := rect.size.x / 2.0 + 24.0 + absf(c.velocity.x) * 0.13
	# O Mastim nao se fere com espinhos e passa por cima deles.
	var mask := 1 if c.character_type == "character_2" else 1 | SPIKES_LAYER
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(side * reach, 0.0), mask)
	query.collide_with_areas = true
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	# Rampa da para subir andando; so parede e espinho pedem salto. A plataforma A1 se atravessa.
	if not hit.is_empty() and hit["collider"] != lift and absf(hit["normal"].x) > 0.7:
		c.do_jump()

## Quem nao esta no controle acompanha o cachorro ativo, sem passar dele.
func follow_leader() -> void:
	var leader := characters[active_index]
	leader.script_velocity = 0.0
	var others: Array[CharacterBody2D] = []
	for c in characters:
		if c != leader:
			others.append(c)
	others.sort_custom(func(a, b): return absf(a.global_position.x - leader.global_position.x) < absf(b.global_position.x - leader.global_position.x))
	for i in others.size():
		var c := others[i]
		var gap: float = leader.global_position.x - c.global_position.x
		var extra := absf(gap) - follow_gaps[i]
		# Comeca a andar com folga e so para ao encostar na distancia certa.
		if extra > 40.0 or (extra > 4.0 and c.script_velocity != 0.0):
			# Cada um corre no proprio limite: Jack Russell, Shih Tzu e por ultimo o Mastim.
			var pace := clampf(absf(leader.velocity.x) + extra * 1.5, 70.0, c.run_speed)
			if extra > max_lag:
				pace = maxf(pace, absf(leader.velocity.x) + clampf(extra - max_lag, 20.0, 320.0))
			c.script_velocity = signf(gap) * pace
		else:
			c.script_velocity = 0.0

func update_far_rockets(delta: float) -> void:
	if in_intro and not walking:
		return
	rocket_timer -= delta
	if rocket_timer > 0.0:
		return
	rocket_timer = randf_range(rocket_interval.x, rocket_interval.y)
	var r := Rocket.new()
	var size := randf_range(0.55, 1.0)
	r.texture = SMALL_ROCKET
	r.picture_scale = size
	r.flame_scale = 0.42 * size
	r.puff_scale = 0.42 * size
	r.puff_life = 4.5
	r.start_speed = 45.0
	r.thrust = 34.0
	r.auto_launch = true
	# Sai de tras da floresta, em um ponto qualquer da tela.
	r.position = Vector2(randf_range(160.0, 1160.0), 440.0) - far_layer.position
	far_layer.add_child(r)
	rumble.stream = Sound.pick("foguete_longe")
	rumble.pitch_scale = randf_range(0.88, 1.1)
	rumble.volume_db = lerpf(-9.0, -4.0, inverse_lerp(0.55, 1.0, size))
	rumble.play()
	shake_goal = small_shake * size
	await pause(2.6)
	if not in_intro:
		shake_goal = 0.0

# ----- Fim e progresso: tudo da fase 2 fica em data["fase2"] -----

func phase_data() -> Dictionary:
	if not GameSave.data.get("fase2") is Dictionary:
		GameSave.data["fase2"] = {"concluida": false, "estado": null}
	return GameSave.data["fase2"]

func save_progress() -> void:
	if GameSave.slot == 0 or in_intro:
		return
	autosave_timer = AUTOSAVE_SECONDS
	var d := phase_data()
	if end_reached:
		d["concluida"] = true
		d["estado"] = null
		GameSave.finish_phase(2)
	else:
		GameSave.data["fase"] = 2
		var remaining := get_tree().get_nodes_in_group("collectibles").filter(func(n): return not n.is_queued_for_deletion()).map(func(n): return str(n.name))
		d["estado"] = current_state(item_names.filter(func(n): return not n in remaining))
		d["estado"]["mapa"] = MAP_VERSION
		d["estado"]["plataforma"] = lift_button.pressed
	GameSave.save_slot()
	show_slot()

func clear_saved_state() -> void:
	phase_data()["estado"] = null
	GameSave.data["fase"] = 2

func restore_progress() -> void:
	if GameSave.slot == 0:
		return
	var state = phase_data().get("estado")
	if state is Dictionary and (state.get("caes", []) as Array).size() == characters.size():
		for i in characters.size():
			restore_dog(i, state["caes"][i])
		score = int(state["pontos"])
		lift_button.pressed = state.get("plataforma", false)
		lift.shown = lift_button.pressed
		switch_to(int(state["ativo"]))
		for item in get_tree().get_nodes_in_group("collectibles"):
			if str(item.name) in state["itens"]:
				item.free()
	show_slot()

func show_slot() -> void:
	hud.slot_label.text = "Jogo %d   ·   Fase 2" % GameSave.slot

func show_end_panel() -> void:
	hud.show_end_message("Fase 2 concluída!", "Os três chegaram juntos!\nPontos: %d     Lembranças: %d de %d\n\nEnter: ir para a fase 3     R: jogar de novo     Esc: menu" % [score, collected_items(), total_items])

func leave_finished() -> void:
	get_tree().change_scene_to_file(GameSave.phase_scene(3))
