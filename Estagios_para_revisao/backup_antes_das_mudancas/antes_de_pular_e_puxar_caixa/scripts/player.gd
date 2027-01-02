extends CharacterBody2D

signal effect_requested(effect: String, at: Vector2, flip: bool)
## So o Mastim: o jogador segurou o latido para chamar os outros.
signal call_requested

@export var move_speed: float = 300.0
@export var acceleration: float = 2600.0
@export var deceleration: float = 3200.0
@export var gravity: float = 2340.0
@export var max_fall_speed: float = 1080.0
@export var jump_speed: float = -840.0
@export var max_jumps: int = 2
@export var jump_prepare_duration: float = 0.05
@export var coyote_time: float = 0.09
@export var jump_buffer_time: float = 0.12
@export var land_speed_threshold: float = 420.0
@export var land_animation_duration: float = 0.22
## Pulo rapido: dois toques para o mesmo lado. Baixo e comprido.
@export var leap_speed: float = 720.0
@export var leap_lift: float = 430.0
@export var double_tap_window_ms: int = 280
## Corrida: segurando Shift (no controle, Y). A fase define a velocidade.
@export var run_speed: float = 0.0
@export var bark_duration: float = 0.3
@export var character_type: String = "character_1"
@export var max_health: float = 100.0
@export var hit_knockback_speed: float = 260.0
@export var hurt_duration: float = 0.28
@export var wall_bounce_duration: float = 0.22
@export var wall_bounce_speed_multiplier: float = 1.3
@export var wall_contact_grace: float = 0.12
## Acima desta velocidade (px/s) o cachorro galopa em vez de caminhar.
@export var run_anim_speed: float = 380.0
## Velocidade (px/s) em que o ciclo das patas toca no ritmo normal.
@export var walk_anim_speed: float = 230.0

const Pelagens := preload("res://scripts/pelagens.gd")
const DogVoice := preload("res://scripts/dog_voice.gd")
const WALL_BOUNCE_TYPES := ["character_1"]
## Quem tem forca para morder a corda da caixa de rodinhas.
const BITE_TYPES := ["character_1", "character_2"]
## Segundos segurando o latido ate ele virar um chamado, e entre um latido e outro do chamado.
const CALL_HOLD := 0.4
const CALL_REPEAT := 0.85
const DEATH_DURATION := 0.7
const SIT_DELAY := 0.8
const CLIMB_PULL := 540.0
## Puxar de re e um pouco mais lento que empurrar.
const PULL_SPEED := 0.95
## Ate esta distancia (px) da caixa o Z vale: o cachorro da o passo que falta e morde.
const BITE_REACH := 42.0
const BITE_STEP := 260.0
## Depois de escapar, espera isto para morder de novo com o Z ainda seguro.
const BITE_RETRY := 0.35
## Puxando para fora de uma beirada, o cachorro fica pendurado na corda ate a caixa vir junto.
const HANG_DROP := 20.0
const HANG_SECONDS := 1.6
## Degrau (px) que ele sobe sem pular, na quina de uma caixa.
const BOX_STEP := 12.0
## Onde fica a boca na pose de forca, com o cachorro virado para a direita.
const MOUTHS := {"character_1": Vector2(46.0, -41.0), "character_2": Vector2(83.0, -57.0)}
## Quanto o corpo recua para a boca alcancar a corda, com a caixa a direita e a esquerda.
const BITE_LEAN := {"character_1": Vector2(11.0, 19.0), "character_2": Vector2(24.0, 36.0)}

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var health: float
var spawn_position: Vector2
var is_dead: bool = false
var dead_timer: float = 0.0
var hurt_timer: float = 0.0
var blink_timer: float = 0.0

var move_input: float = 0.0
var pushing: bool = false
var jumps_used: int = 0
var jump_prepare_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var coyote_timer: float = 0.0
var landing_timer: float = 0.0
var leap_direction: int = 0
var wall_bounce_timer: float = 0.0
var wall_bounce_direction: int = 0
var wall_contact_timer: float = 0.0
var wall_contact_direction: int = 0
var wall_jump_used: bool = false
## Fases 3 a 5: o Jack Russell escala paredes do grupo "escalavel", saltando sem limite.
var wall_climb: bool = false
## Agarrado ao cipo: tempo restante da pose, lado da parede e posicao dela.
var cling_timer: float = 0.0
var climb_wait: float = 0.0
var climb_steps: int = 0
var cling_side: float = 1.0
var cling_wall_x: float = 0.0
## Mastim que esta carregando este cachorro (null se nenhum).
var mount: CharacterBody2D = null
var mount_timer: float = 0.0
## No Mastim: quem esta nas costas, com o tempo desde o ultimo contato.
var riders: Dictionary = {}
var ride_pull: float = 0.0
## Caixa de rodinhas que o cachorro esta mordendo (null se nenhuma) e o lado dela.
var biting: CharacterBody2D = null
var bite_side: float = 1.0
## A caixa prendeu e escapou da boca: tempo ate poder morder de novo.
var bite_wait: float = 0.0
## Caixa que ele esta indo morder (null se nenhuma).
var reaching: CharacterBody2D = null
## Pendurado na corda, puxando a caixa para fora da beirada: tempo, e altura de onde caiu.
var hanging: float = 0.0
var hang_top: float = 0.0
var mount_speed: float = 0.0
var posing: bool = false
var bark_timer: float = 0.0
var idle_wait_timer: float = 0.0
var crouching: bool = false
var looking_up: bool = false
var facing_right: bool = true
var jump_key_was_down: bool = false
var bark_key_was_down: bool = false
## Ha quanto tempo o latido esta seguro; negativo se nenhum latido valeu.
var bark_held: float = -1.0
## Quantos latidos curtos ja deu (soltou antes de virar chamado).
var short_barks: int = 0
var left_key_was_down: bool = false
var right_key_was_down: bool = false
var last_tap_time_left: int = -100000
var last_tap_time_right: int = -100000
var run_direction: int = 0
## Gatilho LT do controle (ver controle.gd): pulo rapido.
var pad_leap_was_down: bool = false
var controllable: bool = true
var speed_multiplier: float = 1.0
## Sem o jogador no controle, a fase pode conduzir o cachorro por estas tres.
var scripted: bool = false
var script_velocity: float = 0.0
var script_look_up: bool = false
var foot_offset_x: float = 0.0
var dust_timer: float = 0.0
var voice: DogVoice

func _ready() -> void:
	health = max_health
	spawn_position = global_position
	foot_offset_x = sprite.offset.x
	voice = DogVoice.new()
	add_child(voice)
	voice.setup(character_type)
	var breed := Pelagens.TYPES.find(character_type)
	if breed >= 0:
		sprite.sprite_frames = Pelagens.frames(breed)
		sprite.play("idle")

func heal(amount: float) -> void:
	health = minf(max_health, health + amount)

func take_damage(amount: float) -> void:
	# Enquanto pisca (apos um golpe ou ao renascer) o cachorro esta protegido.
	if is_dead or amount <= 0.0 or blink_timer > 0.0:
		return
	health = maxf(0.0, health - amount)
	voice.hurt()
	hurt_timer = hurt_duration
	blink_timer = 1.0
	leap_direction = 0
	jump_prepare_timer = 0.0
	velocity.x = -hit_knockback_speed if facing_right else hit_knockback_speed
	velocity.y = -180.0
	if health <= 0.0:
		die()

func die() -> void:
	if is_dead:
		return
	is_dead = true
	dead_timer = 0.0
	velocity = Vector2(0.0, -420.0)

func respawn() -> void:
	global_position = spawn_position
	velocity = Vector2.ZERO
	health = max_health
	leap_direction = 0
	bark_timer = 0.0
	hurt_timer = 0.0
	blink_timer = 1.0
	jump_prepare_timer = 0.0
	landing_timer = 0.0
	is_dead = false
	dead_timer = 0.0

func _physics_process(delta: float) -> void:
	tick_timers(delta)
	handle_input(delta)
	apply_gravity(delta)
	if hanging > 0.0:
		hang_on(delta)
	step_over_box()
	var was_on_floor := is_on_floor()
	var falling_speed := velocity.y
	move_and_slide()
	if is_on_floor():
		if not was_on_floor and falling_speed > land_speed_threshold:
			landing_timer = land_animation_duration
			voice.landed(falling_speed)
			effect_requested.emit("dust", global_position, false)
		if velocity.y >= 0.0:
			coyote_timer = coyote_time
			jumps_used = 0
			wall_jump_used = false
	check_wall_contact()
	check_mount(delta)
	emit_run_dust(delta)
	if is_dead:
		dead_timer += delta
		if dead_timer >= DEATH_DURATION:
			respawn()
	update_animation()
	apply_pose(delta)
	voice.update(delta, sprite.animation, sprite.frame, is_on_floor(), absf(velocity.x), absf(velocity.x) > run_anim_speed, pushing, not is_dead)

func tick_timers(delta: float) -> void:
	landing_timer = maxf(0.0, landing_timer - delta)
	wall_bounce_timer = maxf(0.0, wall_bounce_timer - delta)
	wall_contact_timer = maxf(0.0, wall_contact_timer - delta)
	bark_timer = maxf(0.0, bark_timer - delta)
	hurt_timer = maxf(0.0, hurt_timer - delta)
	blink_timer = maxf(0.0, blink_timer - delta)
	coyote_timer = maxf(0.0, coyote_timer - delta)
	jump_buffer_timer = maxf(0.0, jump_buffer_timer - delta)
	climb_wait = maxf(0.0, climb_wait - delta)
	bite_wait = maxf(0.0, bite_wait - delta)

func handle_input(delta: float) -> void:
	move_input = 0.0
	crouching = false
	looking_up = false

	if hanging > 0.0 and not is_dead and hurt_timer <= 0.0:
		# A caixa vem junto mesmo que o jogador solte as teclas.
		return
	reaching = null
	if not controllable or is_dead or hurt_timer > 0.0:
		biting = null
		hanging = 0.0
		leap_direction = 0
		bark_held = -1.0
	if not controllable or is_dead:
		jump_prepare_timer = 0.0
		if scripted and not is_dead and (script_velocity != 0.0 or script_look_up):
			looking_up = script_look_up
			idle_wait_timer = 0.0
			velocity.x = move_toward(velocity.x, script_velocity * speed_multiplier, acceleration * delta)
			if script_velocity != 0.0:
				facing_right = script_velocity > 0.0
			return
		velocity.x = move_toward(velocity.x, seat_pull(), deceleration * delta)
		idle_wait_timer += delta
		return
	idle_wait_timer = 0.0

	var left := Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A)
	var right := Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D)
	var down := Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)
	var up := Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)
	var jump_is_down := Input.is_key_pressed(KEY_SPACE)
	var bark_is_down := Input.is_key_pressed(KEY_C)

	if jump_is_down and not jump_key_was_down:
		jump_buffer_timer = jump_buffer_time
	if is_on_floor() and hurt_timer <= 0.0 and bark_is_down and not bark_key_was_down:
		start_bark()
		bark_held = 0.0
	update_call(bark_is_down, delta)

	if hurt_timer <= 0.0:
		if jump_prepare_timer > 0.0:
			jump_prepare_timer -= delta
			if jump_prepare_timer <= 0.0:
				do_jump()
		elif is_on_floor() and bark_timer <= 0.0:
			crouching = down
			looking_up = up and not down and not left and not right
		update_bite(Input.is_key_pressed(KEY_Z))
		if biting == null and reaching == null:
			handle_leap(left, right)
			handle_run(left, right)
		handle_horizontal(left, right, delta)
		handle_jump()

	jump_key_was_down = jump_is_down
	bark_key_was_down = bark_is_down
	left_key_was_down = left
	right_key_was_down = right

## Latido curto: solta logo. Segurando, o Mastim para e late chamando os outros.
func update_call(bark_is_down: bool, delta: float) -> void:
	if bark_held < 0.0:
		return
	if not bark_is_down:
		if bark_held < CALL_HOLD:
			short_barks += 1
		bark_held = -1.0
		return
	var before := bark_held
	bark_held += delta
	if character_type != "character_2" or bark_held < CALL_HOLD:
		return
	if before < CALL_HOLD:
		call_requested.emit()
	elif int((bark_held - CALL_HOLD) / CALL_REPEAT) > int((before - CALL_HOLD) / CALL_REPEAT) and is_on_floor():
		start_bark()

func calling() -> bool:
	return character_type == "character_2" and bark_held >= CALL_HOLD

## Segurando Z perto de uma caixa de rodinhas, o Jack Russell ou o Mastim morde a corda dela.
func update_bite(bite_is_down: bool) -> void:
	if not bite_is_down:
		biting = null
		bite_wait = 0.0
		return
	if biting != null:
		if not is_on_floor() and velocity.y >= 0.0 and jump_prepare_timer <= 0.0 and over_edge():
			hanging = HANG_SECONDS
			hang_top = global_position.y
			biting.drag_over(-bite_side)
		elif not is_on_floor() and coyote_timer <= 0.0 or bark_timer > 0.0 or jump_prepare_timer > 0.0 or not biting.within_bite(self, 20.0):
			biting = null
			bite_wait = BITE_RETRY
		return
	if bite_wait > 0.0 or not (character_type in BITE_TYPES) or not is_on_floor() or bark_timer > 0.0 or jump_prepare_timer > 0.0:
		return
	var nearest := BITE_REACH
	for crate in get_tree().get_nodes_in_group("pedras"):
		if crate.leve and not crate.is_queued_for_deletion() and crate.within_bite(self, nearest):
			nearest = absf(crate.bite_gap(self))
			reaching = crate
	if reaching == null:
		return
	bite_side = reaching.side_of(self)
	facing_right = bite_side > 0.0
	leap_direction = 0
	run_direction = 0
	if nearest <= 8.0:
		biting = reaching
		reaching = null

## Acabou o chao atras dele, e nao e so um degrau?
func over_edge() -> bool:
	return not test_move(global_transform, Vector2(0.0, 45.0))

## Pendurado: o peso dele arrasta a caixa; quando ela sai da beirada, os dois caem lado a lado.
func hang_on(delta: float) -> void:
	hanging -= delta
	if biting == null or not is_instance_valid(biting) or biting.is_queued_for_deletion() or hurt_timer > 0.0 or is_dead:
		hanging = 0.0
		biting = null
		return
	if hanging <= 0.0 or not biting.dragging_over() or (is_on_floor() and global_position.y > hang_top + 30.0):
		# Chegou ao chao (ou a caixa prendeu em algo). Com o Z seguro, ele morde de novo sozinho.
		hanging = 0.0
		biting.drag_side = 0.0
		biting = null
		bite_wait = 0.25
		return
	facing_right = bite_side > 0.0
	velocity.x = biting.velocity.x + bite_side * (biting.bite_gap(self) - 3.0) * 12.0
	if biting.on_edge():
		velocity.y = (hang_top + HANG_DROP - global_position.y) * 9.0

## Uma quina baixa de caixa nao segura ninguem: ele passa por cima andando.
func step_over_box() -> void:
	if not is_on_floor() or not controllable or move_input == 0.0 or biting != null:
		return
	var ahead := Vector2(signf(move_input) * 4.0, 0.0)
	var hit := KinematicCollision2D.new()
	if not test_move(global_transform, ahead, hit):
		return
	var box := hit.get_collider() as Node
	if box == null or not box.is_in_group("pedras"):
		return
	var rise: float = global_position.y - box.get_rect().position.y
	if rise > -2.0 and rise <= BOX_STEP:
		var up := Vector2(0.0, -maxf(rise, 0.0) - 2.0)
		if not test_move(global_transform, up) and not test_move(global_transform.translated(up), ahead):
			global_position += up

func start_bark() -> void:
	bark_timer = bark_duration
	voice.bark()
	jump_prepare_timer = 0.0
	landing_timer = 0.0
	var dir := 1.0 if facing_right else -1.0
	var shape_node: CollisionShape2D = $CollisionShape2D
	var size: Vector2 = (shape_node.shape as RectangleShape2D).size
	effect_requested.emit("bark", global_position + Vector2(dir * size.x * 0.62, -size.y * 0.8), not facing_right)

## Dois toques para o mesmo lado: um salto baixo e veloz, que vai ate tocar o chao.
func handle_leap(left: bool, right: bool) -> void:
	if leap_direction != 0 and ((is_on_floor() and velocity.y >= 0.0) or float(right) - float(left) == -leap_direction):
		leap_direction = 0
	var wanted := 0
	var leap_is_down := Input.is_key_pressed(KEY_F14)
	if leap_is_down and not pad_leap_was_down:
		wanted = 1 if (right if left != right else facing_right) else -1
	pad_leap_was_down = leap_is_down
	var now := Time.get_ticks_msec()
	if left and not left_key_was_down:
		if now - last_tap_time_left <= double_tap_window_ms:
			wanted = -1
		last_tap_time_left = now
	if right and not right_key_was_down:
		if now - last_tap_time_right <= double_tap_window_ms:
			wanted = 1
		last_tap_time_right = now
	if wanted == 0 or not is_on_floor() or crouching or calling() or bark_timer > 0.0 or jump_prepare_timer > 0.0:
		return
	do_jump()
	velocity.y = -leap_lift
	leap_direction = wanted

func handle_run(left: bool, right: bool) -> void:
	var run_is_down := Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_F13)
	run_direction = int(right) - int(left) if run_is_down and run_speed > 0.0 else 0

func handle_horizontal(left: bool, right: bool, delta: float) -> void:
	if wall_bounce_timer > 0.0:
		velocity.x = wall_bounce_direction * move_speed * wall_bounce_speed_multiplier
		facing_right = wall_bounce_direction > 0
		return
	if leap_direction != 0:
		velocity.x = leap_direction * leap_speed * speed_multiplier
		facing_right = leap_direction > 0
		return
	if bark_timer <= 0.0 and not crouching and not calling():
		move_input = float(right) - float(left)
	if reaching != null:
		velocity.x = bite_side * BITE_STEP
		return
	if biting != null:
		# Preso na caixa: anda no passo dela, sem se virar.
		var pace: float = minf(biting.push_speed, move_speed * 0.97) * (1.0 if move_input == bite_side else PULL_SPEED)
		velocity.x = move_toward(velocity.x, move_input * pace, acceleration * delta)
		facing_right = bite_side > 0.0
		return
	var running := run_direction != 0 and move_input == float(run_direction)
	var target := move_input * (run_speed if running else move_speed) * speed_multiplier
	velocity.x = move_toward(velocity.x, target, (acceleration if move_input != 0.0 else deceleration) * delta)
	if move_input != 0.0:
		facing_right = move_input > 0.0

func handle_jump() -> void:
	if jump_buffer_timer <= 0.0 or bark_timer > 0.0 or calling() or crouching or jump_prepare_timer > 0.0:
		return
	if coyote_timer > 0.0 and jumps_used == 0:
		jump_buffer_timer = 0.0
		jump_prepare_timer = jump_prepare_duration
	elif wall_climb and wall_contact_timer > 0.0 and not is_on_floor() and move_input != float(wall_contact_direction):
		# No cipo cada toque e um puxao para cima, sem soltar da parede.
		if climb_wait > 0.0:
			return
		jump_buffer_timer = 0.0
		climb_wait = 0.17
		velocity.y = -CLIMB_PULL
		jumps_used = 1
		if climb_steps % 4 == 0:
			voice.jumped()
		climb_steps += 1
	elif wall_contact_timer > 0.0 and not is_on_floor() and (wall_climb or not wall_jump_used):
		jump_buffer_timer = 0.0
		# No cipo, segurando para o lado de fora, salta para longe da parede.
		wall_bounce_timer = 0.07 if wall_climb else wall_bounce_duration
		wall_bounce_direction = wall_contact_direction
		wall_contact_timer = 0.0
		wall_jump_used = true
		if wall_climb:
			jumps_used = 1
		velocity.y = jump_speed
		voice.jumped()
		effect_requested.emit("dust", global_position + Vector2(-wall_bounce_direction * 30.0, -24.0), false)
	elif not is_on_floor() and maxi(jumps_used, 1) < max_jumps:
		jump_buffer_timer = 0.0
		velocity.y = jump_speed
		leap_direction = 0
		jumps_used = maxi(jumps_used, 1) + 1
		restart_animation("jump")
		voice.jumped()
		effect_requested.emit("dust", global_position, false)

func do_jump() -> void:
	leap_direction = 0
	jump_prepare_timer = 0.0
	coyote_timer = 0.0
	velocity.y = jump_speed
	jumps_used = 1
	voice.jumped()
	landing_timer = 0.0
	effect_requested.emit("dust", global_position, false)

func check_wall_contact() -> void:
	if is_on_floor() or not (character_type in WALL_BOUNCE_TYPES):
		return
	for i in get_slide_collision_count():
		var normal: Vector2 = get_slide_collision(i).get_normal()
		if wall_climb and not get_slide_collision(i).get_collider().is_in_group("escalavel"):
			continue
		if absf(normal.x) > 0.5 and absf(normal.y) < 0.5:
			leap_direction = 0
			wall_contact_timer = wall_contact_grace
			wall_contact_direction = 1 if normal.x > 0.0 else -1
			if wall_climb:
				cling_timer = 0.16
				cling_side = -signf(normal.x)
				cling_wall_x = get_slide_collision(i).get_position().x
			break

func apply_gravity(delta: float) -> void:
	if jump_prepare_timer > 0.0 and is_on_floor():
		return
	velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)
	if wall_climb and wall_contact_timer > 0.0:
		# Agarrado ao cipo, escorrega devagar.
		velocity.y = minf(velocity.y, 110.0)

func emit_run_dust(delta: float) -> void:
	dust_timer -= delta
	if is_on_floor() and absf(velocity.x) > run_anim_speed and dust_timer <= 0.0:
		dust_timer = 0.13
		effect_requested.emit("dust", global_position - Vector2(signf(velocity.x) * 26.0, 0.0), false)

func pick_animation() -> String:
	if is_dead or hurt_timer > 0.0:
		return "hurt"
	if bark_timer > 0.0:
		return "bark"
	if jump_prepare_timer > 0.0:
		return "jump_prepare"
	if cling_timer > 0.0:
		return "run"
	if mount != null and move_input == 0.0 and (absf(mount.velocity.x) > 25.0 or not mount.is_on_floor()):
		return "crouch"
	if hanging > 0.0:
		return "push"
	if not is_on_floor() and coyote_timer <= 0.0:
		return "jump" if velocity.y < 60.0 else "fall"
	if pushing or biting != null:
		return "push"
	if absf(velocity.x) > run_anim_speed:
		return "run"
	if absf(velocity.x) > 25.0:
		return "walk"
	if landing_timer > 0.0:
		return "land"
	if crouching:
		return "crouch"
	if looking_up:
		return "look_up"
	# Com alguem nas costas o Mastim fica de pe.
	if not controllable and idle_wait_timer > SIT_DELAY and riders.is_empty():
		return "sit"
	return "idle"

## Toda agua da fase (rio, poca, esguicho, cachoeira) chama isto em quem ela molha.
## So o Mastim, que e quem cansa de verdade, se refresca.
func cool_off() -> void:
	if character_type == "character_2":
		voice.refresh()

## Troca a animacao pela versao ofegante, de lingua para fora, enquanto o cachorro arfa.
func tired_version(state: String) -> String:
	if not voice.panting or biting != null:
		return state
	var wanted := "pant" if state == "idle" else state + "_pant"
	# Quem esta sentando termina de sentar antes de arfar.
	if state == "sit" and not sprite.animation in ["sit_idle", "sit_pant"]:
		return state
	return wanted if sprite.sprite_frames.has_animation(wanted) else state

func restart_animation(anim: String) -> void:
	sprite.play(anim)
	sprite.set_frame_and_progress(0, 0.0)

func update_animation() -> void:
	var state := tired_version(pick_animation())
	var hold := state + "_idle"
	if sprite.sprite_frames.has_animation(hold):
		# Poses com transicao: entra uma vez e depois respira em ciclo.
		if sprite.animation == state + "_pant":
			sprite.play(hold)
		elif sprite.animation != state and sprite.animation != hold:
			sprite.play(state)
		elif sprite.animation == state and not sprite.is_playing():
			sprite.play(hold)
	elif sprite.animation != state:
		# Trocar entre andar e correr, ou comecar a arfar, mantem a fase das patas.
		var gaits := ["walk", "run", "walk_pant", "run_pant"]
		var keep: bool = (state in gaits and sprite.animation in gaits) or state.trim_suffix("_pant") == str(sprite.animation).trim_suffix("_pant")
		var phase := float(sprite.frame) / maxf(1.0, sprite.sprite_frames.get_frame_count(sprite.animation))
		sprite.play(state)
		if keep:
			sprite.frame = int(phase * sprite.sprite_frames.get_frame_count(state))

	match state:
		"walk", "walk_pant":
			sprite.speed_scale = clampf(absf(velocity.x) / walk_anim_speed, 0.5, 1.7)
		"run", "run_pant":
			sprite.speed_scale = clampf(absf(velocity.x) / (run_anim_speed * 1.25), 0.8, 1.6)
		"pant", "sit_pant":
			sprite.speed_scale = voice.pant_speed(sprite.sprite_frames.get_animation_speed(state))
		_:
			sprite.speed_scale = 1.0
	if biting != null and state == "push":
		# Puxando, as patas andam de re; parado, segura firme.
		sprite.speed_scale = signf(velocity.x) * bite_side if absf(velocity.x) > 15.0 else 0.0

	if cling_timer > 0.0:
		# Patas puxando o corpo para cima; parado, quase nao mexe.
		sprite.speed_scale = clampf(absf(minf(velocity.y, 0.0)) / 420.0, 0.12, 1.5)
		facing_right = cling_side > 0.0
	elif mount != null and not controllable:
		facing_right = mount.facing_right
	sprite.flip_h = not facing_right
	var width := sprite.sprite_frames.get_frame_texture(sprite.animation, 0).get_width()
	sprite.offset.x = foot_offset_x if facing_right else -(width + foot_offset_x)
	if is_dead:
		sprite.modulate = Color(0.55, 0.55, 0.6, 1.0 - 0.6 * dead_timer / DEATH_DURATION)
	elif blink_timer > 0.0 and fmod(blink_timer, 0.16) > 0.08:
		sprite.modulate = Color(1.0, 0.65, 0.65, 0.75)
	else:
		sprite.modulate = Color.WHITE

# ----- Poses: agarrado ao cipo e de carona no Mastim -----

## Altura das costas do Mastim em cada quadro, atras e na frente, em relacao ao apoio.
const BACK_LEVEL := -78.0
const BACK_SHAPE := {
	"idle": [[-74], [-77]],
	"walk": [[-73, -72, -73, -74, -75, -76, -76, -74, -73, -72, -73, -74, -75, -76, -76, -74], [-77, -77, -77, -77, -78, -78, -78, -77, -77, -77, -77, -77, -78, -78, -78, -77]],
	"run": [[-79, -77, -74, -73, -73, -74, -76, -77, -77, -77, -79, -79], [-79, -78, -78, -78, -80, -82, -82, -81, -79, -78, -78, -78]],
	"jump": [[-65, -66, -67, -68, -70, -70], [-79, -79, -78, -78, -78, -78]],
	"fall": [[-80], [-79]],
	"crouch": [[-74, -72, -69, -65, -63], [-77, -75, -70, -64, -62]],
	"crouch_idle": [[-63], [-62]],
	"push": [[-70], [-72]],
}

func check_mount(delta: float) -> void:
	for r in riders.keys():
		riders[r] -= delta
		if riders[r] <= 0.0:
			riders.erase(r)
	mount_timer -= delta
	if is_on_floor():
		for i in get_slide_collision_count():
			var under := get_slide_collision(i).get_collider()
			if under is AnimatableBody2D and "carrier" in under and under.carrier is CharacterBody2D:
				if mount == null:
					mount_speed = under.carrier.velocity.x
				mount = under.carrier
				mount_timer = 0.12
	if mount == null or mount_timer <= 0.0 or is_dead or velocity.y < -200.0:
		mount = null
		mount_timer = 0.0
		ride_pull = 0.0
	else:
		mount.riders[self] = 0.15

## De carona e sem comando, ajeita-se nas costas: sozinho no meio, em dupla lado a lado.
func seat_pull() -> float:
	if mount == null or not is_on_floor():
		return 0.0
	var seat := mount.global_position.x - (10.0 if mount.facing_right else -10.0)
	for other in mount.riders:
		if other != self:
			var left: bool = global_position.x < other.global_position.x or (global_position.x == other.global_position.x and character_type < other.character_type)
			seat += -20.0 if left else 20.0
	var gap := seat - global_position.x
	return clampf(gap * 7.0, -90.0, 90.0) if absf(gap) > 2.0 else 0.0

## x: quanto as costas estao acima (-) ou abaixo (+) do apoio; y: inclinacao.
func back_pose(side: float) -> Vector2:
	var state := str(sprite.animation).trim_suffix("_pant")
	var table: Array = BACK_SHAPE.get(state, BACK_SHAPE["idle"])
	var rear: float = table[0][mini(sprite.frame, table[0].size() - 1)]
	var front: float = table[1][mini(sprite.frame, table[1].size() - 1)]
	var forward := 1.0 if facing_right else -1.0
	var along := clampf(0.5 + side * forward / 60.0, 0.0, 1.0)
	return Vector2(lerpf(rear, front, along) - BACK_LEVEL, atan2(front - rear, 30.0) * forward)

func apply_pose(delta: float) -> void:
	cling_timer = maxf(0.0, cling_timer - delta)
	if is_on_floor() or is_dead or hurt_timer > 0.0 or absf(cling_wall_x - global_position.x) > 85.0:
		cling_timer = 0.0
	var angle := 0.0
	var shift := Vector2.ZERO
	var speed := 14.0
	if cling_timer > 0.0:
		# Corpo quase de pe, barriga para a parede e patas no cipo.
		angle = -cling_side * deg_to_rad(74.0)
		shift = Vector2(cling_wall_x - global_position.x + cling_side * 2.0, -32.0)
		speed = 26.0
		posing = true
	elif mount != null:
		var forward := 1.0 if mount.facing_right else -1.0
		var back: Vector2 = mount.back_pose(global_position.x - mount.global_position.x + forward * 10.0)
		var pace := clampf(absf(mount.velocity.x) / 440.0, 0.0, 1.0)
		# O corpo atrasa quando o Mastim arranca e avanca quando ele freia.
		var change := (mount.velocity.x - mount_speed) / maxf(delta, 0.001)
		mount_speed = mount.velocity.x
		ride_pull = lerpf(ride_pull, clampf(-change * 0.007, -9.0, 9.0), 1.0 - exp(-9.0 * delta))
		angle = back.y
		shift = Vector2(ride_pull, back.x)
		if move_input == 0.0 and (pace > 0.05 or not mount.is_on_floor()):
			# Abaixado e colado no pescoco, mais ainda na corrida.
			angle += forward * 0.13 * pace + ride_pull * 0.012
			shift += Vector2(forward * 5.0 * pace, 2.0 + 3.0 * pace)
			if not mount.is_on_floor():
				angle -= forward * clampf(mount.velocity.y / 900.0, -0.5, 0.5) * -0.35
				shift.y -= clampf(mount.velocity.y / 90.0, 0.0, 7.0)
		speed = 24.0
		posing = true
	elif biting != null:
		# Peso para tras, corda esticada; puxando, o corpo da trancos.
		var pull := clampf(-velocity.x * bite_side / 100.0, 0.0, 1.0)
		var tug := sin(Time.get_ticks_msec() / 70.0) * pull
		angle = -bite_side * (0.03 + 0.09 * pull + 0.015 * tug)
		shift = Vector2(-bite_side * ((BITE_LEAN[character_type].x if bite_side > 0.0 else BITE_LEAN[character_type].y) + 4.0 * pull + tug), 0.0)
		speed = 20.0
		posing = true
		if hanging > 0.0:
			# Corpo pendurado, com a boca para cima, na corda.
			angle = -bite_side * (0.42 if biting.on_edge() else 0.2)
	elif not posing:
		return
	var weight := 1.0 - exp(-speed * delta)
	sprite.rotation = lerp_angle(sprite.rotation, angle, weight)
	sprite.position = sprite.position.lerp(shift, weight)
	if cling_timer <= 0.0 and mount == null and biting == null and absf(sprite.rotation) < 0.02 and sprite.position.length() < 0.6:
		sprite.rotation = 0.0
		sprite.position = Vector2.ZERO
		posing = false
