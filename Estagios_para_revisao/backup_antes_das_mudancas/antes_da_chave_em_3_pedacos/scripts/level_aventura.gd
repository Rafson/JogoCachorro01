extends "res://scripts/level_puzzle.gd"
## Fases 9 a 20: os outros dois cachorros e a galinha seguem quem o jogador controla.
## A fase termina quando o cachorro ativo chega ao fim (bandeira ou porta).

const HenScene := preload("res://scenes/pecas/galinha.tscn")
const HenOnHead := preload("res://scripts/galinha_na_cabeca.gd")

@export var nome_da_fase: String = ""
@export var texto_final: String = "Os três e a galinha chegaram juntos!"
## Distancia que cada companheiro guarda de quem esta na frente.
@export var follow_gaps: Vector2 = Vector2(125.0, 235.0)
@export var dano_queda: float = 10.0
## Ligado: ninguem segue ninguem. Cada um espera onde foi deixado (ou nas costas do Mastim)
## e a fase so termina com os tres na saida.
@export var separados: bool = false
## Ligado: a galinha sobe na cabeca do Mastim no comeco e nao desce mais.
@export var galinha_na_cabeca: bool = false

var has_key: bool = false
var trail: Array[Vector2] = []
var lost_time: Array[float] = [0.0, 0.0, 0.0]
var hen_picture: AnimatedSprite2D
var hen_body: Node2D
## Nas costas do Mastim, ou voando para la, por causa do chamado.
var hen_aboard: bool = false
var finishing: bool = false
var door_told: float = 0.0

func _ready() -> void:
	super()
	for c in characters:
		c.scripted = true
		c.floor_max_angle = deg_to_rad(52.0)
		c.floor_constant_speed = true
	make_hen()
	hud.show_title("FASE %d" % phase, nome_da_fase)
	hud.notice_tween.kill()
	hud.meeting_label.modulate.a = 0.0

func tell(message: String) -> void:
	hud.show_notice(message)

func bump(power: float) -> void:
	shake = maxf(shake, power)

# ----- Camera: olha um pouco mais para cima e para a frente -----

func update_camera(weight: float) -> void:
	if look_at_point != null:
		super(weight)
		return
	var dog := characters[active_index]
	var rect := get_character_rect(dog)
	var target := Vector2(rect.get_center().x + WIDTH * (0.1 if dog.facing_right else -0.02), rect.end.y - HEIGHT * 0.2)
	target.x = clampf(target.x, WIDTH / 2.0, maxf(WIDTH / 2.0, level_width - WIDTH / 2.0))
	target.y = clampf(target.y, HEIGHT / 2.0, maxf(HEIGHT / 2.0, level_height - HEIGHT / 2.0))
	camera.position = camera.position.lerp(target, weight)

func _on_line_started(dog: int) -> void:
	if dog >= characters.size():
		look_at_point = hen_body.global_position
		if galinha_na_cabeca:
			hen_body.flap(0.9)
		Sound.play_ui("cacarejo", -4.0)
		return
	super(dog)

func play_dialogue(conversa: String, wait: float) -> void:
	await super(conversa, wait)
	if separados and conversa == "inicio":
		tell("Aqui ninguém segue: leve um de cada vez\nou nas costas do Mastim")

## Com a galinha na cabeca, a plaquinha do Mastim vai para o corpo dele.
func update_markers() -> void:
	super()
	if galinha_na_cabeca:
		tags[1].position.y = get_character_rect(characters[1]).get_center().y - 2.0

# ----- Companheiros -----

func _physics_process(delta: float) -> void:
	super(delta)
	if active_index != 1 and not separados:
		# Os outros seguem quem esta no controle: ninguem fica esperando nas costas do Mastim.
		for i in aboard.size():
			if aboard[i] and i != active_index:
				step_down(i)
		dismiss_hen()
	record_trail()
	if not finishing and not separados:
		follow_leader(delta)
	move_hen(delta)

func tilt_on_slope(c: CharacterBody2D, delta: float) -> void:
	if c.posing:
		return
	var angle := 0.0
	if c.is_on_floor():
		angle = clampf(c.get_floor_normal().angle() + PI / 2.0, -0.78, 0.78)
	c.sprite.rotation = lerp_angle(c.sprite.rotation, angle, 1.0 - exp(-16.0 * delta))
	c.sprite.position.y = absf(tan(c.sprite.rotation)) * get_character_rect(c).size.x * 0.42

func record_trail() -> void:
	var at := characters[active_index].global_position
	if trail.is_empty() or trail[-1].distance_to(at) > 10.0:
		trail.append(at)
		if trail.size() > 260:
			trail.remove_at(0)

## Ao trocar de cachorro, o caminho dos outros passa a terminar em quem assumiu.
func switch_to(i: int) -> void:
	super(i)
	var at := characters[i].global_position
	var nearest := 0
	for k in trail.size():
		if trail[k].distance_to(at) < trail[nearest].distance_to(at):
			nearest = k
	if not trail.is_empty():
		trail.resize(nearest + 1)
	trail.append(at)

## Ponto do caminho ja andado, a uma distancia (px) atras do lider.
func trail_point(back: float) -> Vector2:
	var walked := 0.0
	for i in range(trail.size() - 1, 0, -1):
		walked += trail[i].distance_to(trail[i - 1])
		if walked >= back:
			# Um salto grande e uma volta ao lugar seguro, nao um caminho andado.
			return trail[i] if trail[i].distance_to(trail[i - 1]) > 150.0 else trail[i - 1]
	return trail[0]

func follow_leader(delta: float) -> void:
	var leader := characters[active_index]
	leader.script_velocity = 0.0
	var others: Array[int] = []
	for i in characters.size():
		characters[i].scripted = true
		lost_time[i] = lost_time[i] if not on_call(i) else 0.0
		if i != active_index and not on_call(i):
			others.append(i)
	others.sort_custom(func(a, b): return characters[a].global_position.distance_to(leader.global_position) < characters[b].global_position.distance_to(leader.global_position))
	for k in others.size():
		var i := others[k]
		var c := characters[i]
		if c.is_dead or returning[i]:
			continue
		var gap := leader.global_position - c.global_position
		var extra := absf(gap.x) - follow_gaps[k]
		if extra > 40.0 or (extra > 4.0 and c.script_velocity != 0.0):
			var pace := clampf(absf(leader.velocity.x) + extra * 1.6, 80.0, maxf(c.run_speed, 520.0))
			c.script_velocity = signf(gap.x) * pace
			jump_if_needed(c)
		else:
			c.script_velocity = 0.0
			if gap.y < -90.0 and c.is_on_floor() and leader.is_on_floor():
				var from := c.global_position - Vector2(0.0, 6.0)
				if not get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from, from - Vector2(0.0, 122.0), 1)).is_empty():
					c.do_jump()
		# Perdeu-se: reaparece no caminho por onde o lider passou.
		var lost := gap.length() > 760.0 or absf(gap.y) > 420.0 or (gap.length() > follow_gaps[k] + 170.0 and absf(c.velocity.x) < 40.0)
		lost_time[i] = lost_time[i] + delta if lost else 0.0
		if lost_time[i] > 0.55 and leader.is_on_floor() and not leader.is_dead:
			bring(i, follow_gaps[k])

func jump_if_needed(c: CharacterBody2D) -> void:
	if not c.is_on_floor() or c.jump_prepare_timer > 0.0:
		return
	var rect := get_character_rect(c)
	var side := signf(c.script_velocity)
	var space := get_world_2d().direct_space_state
	var reach := rect.size.x / 2.0 + 24.0 + absf(c.velocity.x) * 0.12
	var from := Vector2(rect.get_center().x, rect.end.y - 8.0)
	var hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(from, from + Vector2(side * reach, 0.0), 1))
	if not hit.is_empty() and absf(hit["normal"].x) > 0.8:
		c.do_jump()
		return
	# Vao logo a frente.
	var edge := Vector2(rect.get_center().x + side * (rect.size.x / 2.0 + 26.0), rect.end.y - 30.0)
	if space.intersect_ray(PhysicsRayQueryParameters2D.create(edge, edge + Vector2(0.0, 260.0), 1)).is_empty():
		c.velocity.x = side * maxf(absf(c.velocity.x), 380.0)
		c.do_jump()

func fits(c: CharacterBody2D, at: Vector2) -> bool:
	var node: CollisionShape2D = c.get_node("CollisionShape2D")
	var q := PhysicsShapeQueryParameters2D.new()
	var r := RectangleShape2D.new()
	r.size = (node.shape as RectangleShape2D).size - Vector2(6.0, 10.0)
	q.shape = r
	q.transform = Transform2D(0.0, at + node.position - Vector2(0.0, 6.0))
	q.collision_mask = 1
	return get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()

func bring(i: int, back: float) -> bool:
	var c := characters[i]
	for extra in [0.0, 70.0, 140.0, 220.0, -60.0, -115.0]:
		var at := trail_point(maxf(0.0, back + extra)) - Vector2(0.0, 26.0)
		if fits(c, at) and not near_hazard(at):
			c.global_position = at
			c.velocity = Vector2.ZERO
			c.reset_physics_interpolation()
			var ride := c.get_node_or_null("BackPlatform")
			if ride:
				ride.global_position = at + ride.local_offset
			safe_spots[i] = at
			lost_time[i] = 0.0
			spawn_effect("spark", at - Vector2(0.0, 30.0), false)
			return true
	return false

## Cair num vao tambem machuca; companheiro que cai volta sem dano.
func hazard_hit(c: CharacterBody2D, damage: float) -> void:
	if c == characters[active_index] and not finishing:
		super(c, maxf(damage, dano_queda))
	else:
		super(c, 0.0)

# ----- Galinha: vem no fim da fila, batendo as asas nos saltos -----

func make_hen() -> void:
	var original := HenScene.instantiate()
	hen_body = Node2D.new()
	hen_body.z_index = 2
	hen_picture = original.get_node("AnimatedSprite2D")
	original.remove_child(hen_picture)
	original.free()
	hen_picture.owner = null
	if galinha_na_cabeca:
		hen_body.free()
		hen_body = HenOnHead.new()
		hen_body.setup(characters[1], hen_picture, characters[1].global_position - Vector2(95.0, 0.0))
		trail.append(characters[active_index].global_position)
		return
	hen_picture.scale = Vector2.ONE * 0.62
	hen_picture.position = Vector2(0.0, -45.0)
	hen_body.add_child(hen_picture)
	add_child(hen_body)
	hen_body.global_position = characters[active_index].global_position - Vector2(330.0 if characters[active_index].global_position.x > 420.0 else 130.0, 0.0)
	trail.append(hen_body.global_position)

func call_hen() -> int:
	if galinha_na_cabeca:
		return 0
	if hen_aboard:
		return 2
	var gap := (hen_body.global_position - characters[1].global_position).abs()
	if gap.x > CALL_REACH.x or gap.y > CALL_REACH.y:
		return 0
	hen_aboard = true
	Sound.play_ui("cacarejo", -4.0)
	return 1

func dismiss_hen() -> void:
	if galinha_na_cabeca:
		return
	hen_aboard = false
	hen_body.z_index = 2

## Voa ate a garupa do Mastim e viaja pousada ali.
func seat_hen(delta: float) -> void:
	var mastiff := characters[1]
	var back := -1.0 if mastiff.facing_right else 1.0
	var seat := mastiff.global_position + Vector2(back * 46.0, mastiff.BACK_LEVEL + mastiff.back_pose(back * 30.0).x + 6.0)
	var gap := seat - hen_body.global_position
	var flying := gap.length() > 40.0
	hen_body.global_position += gap if not flying else gap.limit_length(maxf(700.0, absf(mastiff.velocity.x) + 400.0) * delta)
	hen_body.z_index = 4
	hen_picture.flip_h = gap.x < 0.0 if flying else not mastiff.facing_right
	var anim := "asas" if flying or not mastiff.is_on_floor() else "sentada"
	if hen_picture.animation != anim:
		hen_picture.play(anim)

func move_hen(delta: float) -> void:
	if galinha_na_cabeca:
		return
	if hen_aboard:
		seat_hen(delta)
		return
	var want := trail_point(330.0)
	var old := hen_body.global_position
	var gap := want - old
	if gap.length() > 1100.0:
		hen_body.global_position = want
	elif gap.length() > 14.0:
		hen_body.global_position = old + gap.limit_length(clampf(gap.length() * 5.0, 120.0, 900.0) * delta)
	var speed := (hen_body.global_position - old) / maxf(delta, 0.001)
	var anim := "parada"
	if absf(speed.x) > 30.0 or absf(speed.y) > 60.0:
		anim = "asas" if speed.y < -260.0 or speed.y > 330.0 else "andar"
		if absf(speed.x) > 12.0:
			hen_picture.flip_h = speed.x < 0.0
	if hen_picture.animation != anim:
		hen_picture.play(anim)

# ----- Fim -----

func update_level_end() -> void:
	if finishing:
		return
	door_told -= get_process_delta_time()
	var dog := characters[active_index]
	var gap := (dog.global_position - level_end.global_position).abs()
	if dog.is_dead or gap.x > 62.0 or gap.y > 100.0 or not dog.is_on_floor():
		return
	if "precisa_chave" in level_end and level_end.precisa_chave and not has_key:
		if door_told <= 0.0:
			door_told = 4.0
			tell("Trancada! A chave deve estar em outro andar")
			Sound.play_ui("estalo", -4.0)
		return
	if separados:
		var missing: Array[String] = []
		for i in characters.size():
			var far := (characters[i].global_position - level_end.global_position).abs()
			if characters[i].is_dead or far.x > GOAL_RADIUS or far.y > 120.0:
				missing.append(hud.NAMES[i])
		if not missing.is_empty():
			if door_told <= 0.0:
				door_told = 4.0
				tell("Falta chegar: " + " e ".join(missing))
			return
	arrive()

func arrive() -> void:
	finishing = true
	lock()
	for k in characters.size():
		characters[k].script_velocity = 0.0
		if k != active_index and characters[k].global_position.distance_to(characters[active_index].global_position) > 330.0:
			bring(k, 90.0 + 70.0 * k)
	if level_end.has_method("open"):
		level_end.open()
		look_at_point = level_end.global_position
		await get_tree().create_timer(2.3 if level_end.tipo == 1 else 1.1, false).timeout
	for c in characters:
		c.start_bark()
	Sound.play_ui("cacarejo", -6.0)
	finish()

func story_text() -> String:
	return texto_final

func phase_name() -> String:
	return nome_da_fase
