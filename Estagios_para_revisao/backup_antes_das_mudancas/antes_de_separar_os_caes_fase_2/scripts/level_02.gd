extends "res://scripts/game_manager.gd"
## Fase 2: caminhada dos tres caes ao lado da base de foguetes.
## Abertura: decolagem, dialogo, os tres saem andando e o jogador assume.

const Dialogos := preload("res://scripts/dialogos_fase_2.gd")
const DialogueBox := preload("res://scripts/dialogue_box.gd")
const Rocket := preload("res://scripts/rocket.gd")
## Muda quando o mapa muda: um ponto salvo no mapa antigo poderia cair dentro de um morro.
const MAP_VERSION := 3
const SPIKES_LAYER := 8
const Fragment := preload("res://scripts/aventura/fragmento.gd")
## Poco de espinhos: as duas beiradas e onde os outros esperam o Mastim.
const PIT := Vector2(14397.0, 15667.0)
const PIT_WAIT := Vector2(14205.0, 15750.0)
const MOUNT_JUMP := 700.0
## Distancia da beirada em que valem o chamado do Mastim e a carona.
const PIT_REACH := 800.0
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
## Segundos de queda de fragmentos depois de cada foguete; o grande da abertura dura mais.
@export var debris_seconds: float = 5.5
@export var big_debris_seconds: float = 11.0
## Segundos entre um fragmento e outro, no minimo e no maximo.
@export var debris_interval: Vector2 = Vector2(0.18, 0.5)
@export var debris_damage: float = 8.0
@export var auto_walk_seconds: float = 2.4
@export var auto_walk_speed: float = 170.0

@onready var far_layer: ParallaxLayer = $ParallaxBackground/FoguetesDistantes
@onready var big_rocket: Node2D = $ParallaxBackground/Base/FogueteGrande
@onready var mountain: Node2D = $Montanha
@onready var cliff: Node2D = $Paredao
@onready var lift: AnimatableBody2D = $Mecanismos/PlataformaA1
@onready var lift_button: Area2D = $Mecanismos/BotaoA1
@onready var shelter: StaticBody2D = $Abrigo
@onready var heavy_box: CharacterBody2D = $CaixaPesada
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
var debris_time: float = 0.0
var debris_timer: float = 0.0
var told_shelter: bool = false
var pit_hint: bool = false
var box_hint: bool = false
## Poco: lado de cada cachorro (-1 antes, 1 depois), quem foi chamado e de que lado subiu.
var pit_side: Array[float] = [-1.0, -1.0, -1.0]
var called: Array[float] = [0.0, 0.0, 0.0]
var boarded_side: Array[float] = [0.0, 0.0, 0.0]
var returning: Array[bool] = [false, false, false]
var last_bark: float = 0.0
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
	if is_instance_valid(heavy_box):
		heavy_box.pusher = characters[1]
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
	# O foguete se foi, mas os pedacos que ele arrancou da base comecam a cair.
	debris_time = big_debris_seconds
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
	hud.show_notice("Estão caindo pedaços de pedra e aço do foguete! Corram!", 3.5)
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
		hud.update_state(characters, active_index, GameSave.memory_total(GameSave.data), collected_items(), total_items, in_group)
	else:
		super(delta)
		if is_queued_for_deletion() or not is_inside_tree():
			return
	if not in_intro and not end_reached:
		give_lift_hint()
		give_hints()
	update_debris(delta)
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
	hear_call(delta)
	for c in characters:
		if not c.controllable and not in_intro and not end_reached and mind_pit(c):
			continue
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

# ----- Fragmentos do foguete -----

func update_debris(delta: float) -> void:
	if end_reached or (in_intro and not walking):
		return
	debris_time = maxf(0.0, debris_time - delta)
	debris_timer -= delta
	if debris_time <= 0.0 or debris_timer > 0.0:
		return
	debris_timer = randf_range(debris_interval.x, debris_interval.y)
	var dog := characters[active_index]
	var x := camera.position.x + dog.velocity.x * 0.8 + randf_range(-760.0, 760.0)
	# Um em cada tres mira em quem esta no controle: parado apanha, correndo escapa.
	if randf() < 0.34 and dog.riders.is_empty() and not lift.carries(dog):
		x = dog.global_position.x + randf_range(-70.0, 70.0)
	var from := Vector2(clampf(x, 30.0, level_width - 30.0), camera.position.y - HEIGHT / 2.0 - 50.0)
	var space := get_world_2d().direct_space_state
	var inside := PhysicsPointQueryParameters2D.new()
	inside.position = from
	# Dentro da montanha, do tronco ou do paredao nao ha ceu de onde cair.
	if not space.intersect_point(inside, 1).is_empty():
		return
	var ground := space.intersect_ray(PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, 2000.0), 1))
	if ground.is_empty():
		return
	var piece := Fragment.new()
	piece.damage = debris_damage
	piece.position = from
	piece.landing = ground["position"]
	add_child(piece)

## Chamado por cada fragmento: so machuca quem o jogador controla.
func debris_hit(area: Rect2, damage: float) -> bool:
	var dog := characters[active_index]
	if in_intro or end_reached or dog.is_dead or dog.blink_timer > 0.0 or not area.intersects(get_character_rect(dog)):
		return false
	var before := dog.velocity
	dog.take_damage(damage)
	if not dog.riders.is_empty() and not dog.is_dead:
		# Com alguem nas costas o Mastim aguenta firme, para nao derrubar ninguem.
		dog.velocity = before
	return true

func give_hints() -> void:
	var dog := characters[active_index]
	var at := dog.global_position
	if not told_shelter and at.x > shelter.position.x + 40.0 and at.x < shelter.position.x + 930.0 and at.y > shelter.position.y + 70.0:
		told_shelter = true
		hud.show_notice("Aqui embaixo vocês estão protegidos dos fragmentos!\nQualquer plataforma como esta também serve de abrigo.", 6.0)
	var near_pit := at.x > PIT.x - 420.0 and at.x < PIT.x + 40.0
	if near_pit and not pit_hint:
		hud.show_notice("Só o Mastim atravessa os espinhos.\n" + ("Aperte C: ele late e os outros sobem nas costas dele." if active_index == 1 else "Troque para ele e aperte C para chamar os outros."), 5.0)
	pit_hint = near_pit
	var near_box: bool = active_index != 1 and is_instance_valid(heavy_box) and absf(at.x - heavy_box.global_position.x) < 190.0 and at.y < heavy_box.global_position.y + 10.0
	if near_box and not box_hint:
		hud.show_notice("Esta caixa é pesada demais: só o Mastim consegue empurrar")
	box_hint = near_box

# ----- Poco de espinhos -----

## O latido do Mastim (tecla C) perto do poco manda os outros subirem nas costas dele.
func hear_call(delta: float) -> void:
	var mastiff := characters[1]
	var x := mastiff.global_position.x
	var barked: bool = mastiff.bark_timer > last_bark and mastiff.controllable and not mastiff.bark_requested
	last_bark = mastiff.bark_timer
	var inside := x > PIT.x - 20.0 and x < PIT.y + 20.0
	for i in [0, 2]:
		called[i] = 0.0 if inside or in_intro else maxf(0.0, called[i] - delta)
		if barked and not inside and x > PIT.x - PIT_REACH and x < PIT.y + PIT_REACH and pit_side[i] == signf(x - PIT.x - 1.0):
			called[i] = 7.0
	for i in characters.size():
		var dog := characters[i]
		if dog.is_on_floor() and not returning[i]:
			if dog.global_position.x < PIT.x:
				pit_side[i] = -1.0
			elif dog.global_position.x > PIT.y:
				pit_side[i] = 1.0

## Jack Russell e Shih Tzu sem comando: esperam na beirada, sobem quando chamados e
## descem do outro lado. Verdadeiro enquanto conduz o cachorro.
func mind_pit(c: CharacterBody2D) -> bool:
	var i := characters.find(c)
	var x := c.global_position.x
	if i == 1 or c.is_dead or x < PIT.x - PIT_REACH - 300.0 or x > PIT.y + PIT_REACH + 300.0:
		return false
	var mastiff := characters[1]
	var carrier_x := mastiff.global_position.x
	if c.mount == mastiff:
		called[i] = 0.0
		c.script_velocity = 0.0
		if boarded_side[i] == 0.0:
			boarded_side[i] = -1.0 if carrier_x < (PIT.x + PIT.y) / 2.0 else 1.0
		var crossed := carrier_x > PIT_WAIT.y + 20.0 if boarded_side[i] < 0.0 else carrier_x < PIT_WAIT.x - 20.0
		if crossed and mastiff.is_on_floor() and c.is_on_floor():
			# Chegaram: escorrega das costas para o chao.
			boarded_side[i] = 0.0
			c.global_position.y += 5.0
			c.mount = null
			c.mount_timer = 0.0
		return true
	if c.is_on_floor():
		boarded_side[i] = 0.0
	if called[i] > 0.0:
		var gap := carrier_x + (-18.0 if i == 0 else 14.0) - x
		c.script_velocity = 0.0 if absf(gap) < 6.0 else signf(gap) * clampf(absf(gap) * 7.0, 40.0, c.run_speed)
		if c.is_on_floor() and c.global_position.y < mastiff.global_position.y - 90.0:
			# Esta em uma plataforma acima dele: desce por ela.
			c.global_position.y += 4.0
		elif absf(gap) > 70.0:
			jump_if_blocked(c)
		elif absf(gap) < 20.0 and c.is_on_floor():
			c.do_jump()
			# Salto curto, so ate as costas: nao alcanca plataformas logo acima.
			c.velocity.y = -MOUNT_JUMP
		return true
	# Sem ser mandado, ninguem passa da beirada.
	if x <= PIT.x and x > PIT_WAIT.x and c.script_velocity >= 0.0 or x >= PIT.y and x < PIT_WAIT.y and c.script_velocity <= 0.0:
		var back := (PIT_WAIT.x - 15.0 if x <= PIT.x else PIT_WAIT.y + 15.0) - x
		var leader_x := characters[active_index].global_position.x
		if x <= PIT.x and leader_x < PIT.x or x >= PIT.y and leader_x > PIT.y:
			return false
		c.script_velocity = signf(back) * 150.0
		jump_if_blocked(c)
		return true
	var ahead: float = c.script_velocity * 0.12
	if x <= PIT_WAIT.x and x + ahead > PIT_WAIT.x - 10.0 and characters[active_index].global_position.x > PIT.x or x >= PIT_WAIT.y and x + ahead < PIT_WAIT.y + 10.0 and characters[active_index].global_position.x < PIT.y:
		c.script_velocity = 0.0
		return true
	return false

## Chamado pelos espinhos do poco: machuca e devolve a beirada de onde veio.
func hazard_hit(c: CharacterBody2D, damage: float) -> void:
	var i := characters.find(c)
	if i < 0 or returning[i] or c.is_dead:
		return
	returning[i] = true
	if c.controllable:
		c.blink_timer = 0.0
		c.take_damage(damage)
	c.velocity = Vector2(0.0, -420.0)
	c.hurt_timer = 0.45
	await pause(0.4)
	if not c.is_dead:
		c.global_position = Vector2(PIT_WAIT.x - 20.0 if pit_side[i] < 0.0 else PIT_WAIT.y + 20.0, 1358.0)
		c.velocity = Vector2.ZERO
		c.reset_physics_interpolation()
	returning[i] = false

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
	await pause(1.4)
	debris_time = maxf(debris_time, debris_seconds)
	await pause(1.2)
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
		d["estado"]["aviso_abrigo"] = told_shelter
		d["estado"]["caixa_x"] = heavy_box.global_position.x if is_instance_valid(heavy_box) and not heavy_box.is_queued_for_deletion() else -1.0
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
		told_shelter = state.get("aviso_abrigo", false)
		var box_x := float(state.get("caixa_x", heavy_box.global_position.x))
		if box_x < 0.0:
			heavy_box.free()
		else:
			heavy_box.global_position.x = box_x
		switch_to(int(state["ativo"]))
		for item in get_tree().get_nodes_in_group("collectibles"):
			if str(item.name) in state["itens"]:
				item.free()
	show_slot()

func show_slot() -> void:
	hud.slot_label.text = "Jogo %d   ·   Fase 2" % GameSave.slot

func show_end_panel() -> void:
	hud.show_end_message("Fase 2 concluída!", "Os três chegaram juntos!\nMemórias nesta fase: %d de %d\nTotal de memórias: %d\n\nEnter: ir para a fase 3     R: jogar de novo     Esc: menu" % [collected_items(), total_items, GameSave.memory_total(GameSave.data)])

func leave_finished() -> void:
	get_tree().change_scene_to_file(GameSave.phase_scene(3))
