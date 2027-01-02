extends CharacterBody2D

@export var gravity: float = 2340.0
@export var max_fall_speed: float = 1080.0
@export var push_detect_margin: float = 8.0
@export var push_speed: float = 85.0
@export var friction: float = 0.8

const Sound := preload("res://scripts/sound.gd")

## Caixa leve (de rodinhas): o Jack Russell e o Mastim empurram e puxam.
@export var leve: bool = false

var pusher: CharacterBody2D = null
var helper: CharacterBody2D = null
var was_pushed: Dictionary = {}
var rope_was_bitten: bool = false

const ROPE_HEIGHT := 47.0
## Rampa a partir da qual a caixa de rodinhas desce sozinha, e a maior velocidade dela ali.
const ROLL_ANGLE := deg_to_rad(25.0)
const ROLL_SPEED := 300.0
## Pendurado na corda, o cachorro arrasta a caixa ate esta velocidade.
const DRAG_SPEED := 300.0

## Lado para onde um cachorro pendurado esta puxando a caixa para fora da beirada; zero se ninguem.
var drag_side: float = 0.0
var drag_time: float = 0.0
var drag_top: float = 0.0

@onready var shape_node: CollisionShape2D = $CollisionShape2D

var drag: AudioStreamPlayer2D
var thud: AudioStreamPlayer2D

func _ready() -> void:
	thud = Sound.make_player(self)
	thud.stream = Sound.pick("pedra_queda")
	drag = Sound.make_player(self)
	var scrape: AudioStreamWAV = Sound.pick("pedra_arrasto")
	scrape.loop_mode = AudioStreamWAV.LOOP_FORWARD
	scrape.loop_end = int(scrape.get_length() * scrape.mix_rate)
	drag.stream = scrape
	drag.volume_db = -5.0
	for p in [thud, drag]:
		p.position = shape_node.position

func update_sound(fall_speed: float, was_on_floor: bool) -> void:
	if is_on_floor() and not was_on_floor and fall_speed > 200.0:
		thud.play()
	var dragging := is_on_floor() and absf(get_real_velocity().x) > 15.0
	if dragging != drag.playing:
		if dragging:
			drag.play()
		else:
			drag.stop()

func _physics_process(delta: float) -> void:
	var was_on_floor := is_on_floor()
	velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)
	var direction := 0.0
	var rolling := false
	var pace := push_speed
	for who in [pusher, helper]:
		if who == null:
			continue
		var push := get_push_direction(who)
		if "pushing" in who and (push != 0.0 or was_pushed.get(who, false)):
			# So quem estava sendo empurrada desliga a pose: pode haver varias pedras.
			who.pushing = push != 0.0
		was_pushed[who] = push != 0.0
		if push != 0.0:
			direction = push
			# Ninguem empurra mais depressa do que anda: senao a caixa foge e volta, aos trancos.
			pace = minf(push_speed, who.move_speed * 0.97) if leve else push_speed
	if leve and get_real_velocity().y > 60.0:
		# Torre caindo: as caixas que passam diante do cachorro nao levam empurrao.
		direction = 0.0
	velocity.x = direction * pace if direction != 0.0 else velocity.x * friction
	var dog := biter()
	if dog and dog.move_input != dog.bite_side:
		# Mordida: acompanha o cachorro, mantendo a mesma distancia.
		velocity.x = clampf(dog.get_real_velocity().x, -push_speed, push_speed) - dog.bite_side * (bite_gap(dog) - 2.0) * 12.0
	if leve and direction == 0.0 and dog == null and is_on_floor() and absf(get_floor_normal().angle_to(Vector2.UP)) > ROLL_ANGLE:
		# Ladeira: desce rolando em vez de encalhar.
		velocity.x = move_toward(get_real_velocity().x, signf(get_floor_normal().x) * ROLL_SPEED, 700.0 * delta)
		rolling = true
	if drag_side != 0.0:
		drag_time += delta
		# Enquanto houver chao ela escorrega; solta no ar, cai rente a beirada.
		velocity.x = drag_side * minf(DRAG_SPEED, 90.0 + 900.0 * drag_time) if is_on_floor() and drag_floor(was_on_floor) else 0.0
	var fall_speed := velocity.y
	# As caixas de cima vao junto: elas nao podem prender a de baixo.
	var load_above := boxes_above() if leve else []
	if leve and direction == 0.0 and not is_bitten() and not rolling:
		settle()
	for box in load_above:
		add_collision_exception_with(box)
	move_and_slide()
	for box in load_above:
		remove_collision_exception_with(box)
	update_sound(fall_speed, was_on_floor)

## O cachorro caiu da beirada mordendo a corda: a caixa vai atras dele.
func drag_over(side: float) -> void:
	drag_side = side
	drag_time = 0.0
	drag_top = global_position.y

## Ainda em cima da beirada, com o cachorro pendurado?
func on_edge() -> bool:
	return drag_side != 0.0 and is_on_floor() and global_position.y < drag_top + 10.0

func dragging_over() -> bool:
	return drag_side != 0.0

## Ja caiu e pousou? Entao o arrasto acabou.
func drag_floor(on_floor: bool) -> bool:
	if on_floor and global_position.y > drag_top + 30.0:
		drag_side = 0.0
		return false
	return true

## Em cima de outra caixa, acomoda-se no meio dela; no ar, cai reta.
func settle() -> void:
	platform_on_leave = CharacterBody2D.PLATFORM_ON_LEAVE_DO_NOTHING
	if not is_on_floor():
		velocity.x = 0.0
		return
	var gap := INF
	for other in get_tree().get_nodes_in_group("pedras"):
		if other != self and other.leve and absf(other.get_rect().position.y - get_rect().end.y) < 12.0:
			var away: float = other.global_position.x - global_position.x
			if absf(away) < absf(gap):
				gap = away
	if absf(gap) < 60.0:
		velocity.x = clampf(gap * 8.0, -90.0, 90.0)

## Caixas empilhadas em cima desta.
func boxes_above() -> Array:
	var mine := get_rect()
	return get_tree().get_nodes_in_group("pedras").filter(func(other):
		if other == self or not other.leve:
			return false
		var rect: Rect2 = other.get_rect()
		return absf(rect.end.y - mine.position.y) < 12.0 and rect.end.x > mine.position.x and rect.position.x < mine.end.x)

# ----- Corda para o Jack Russell e o Mastim morderem (so nas caixas leves) -----

## Quem esta mordendo esta caixa; null se ninguem.
func biter() -> CharacterBody2D:
	for dog in [pusher, helper]:
		if dog != null and dog.biting == self:
			return dog
	return null

func is_bitten() -> bool:
	return biter() != null

func side_of(dog: CharacterBody2D) -> float:
	return 1.0 if get_rect().get_center().x > body_rect(dog).get_center().x else -1.0

func bite_gap(dog: CharacterBody2D) -> float:
	var mine := get_rect()
	var other := body_rect(dog)
	return maxf(mine.position.x - other.end.x, other.position.x - mine.end.x)

## Lado a lado no mesmo chao, com a corda ao alcance da boca.
func within_bite(dog: CharacterBody2D, reach: float) -> bool:
	return is_on_floor() and absf(get_rect().end.y - body_rect(dog).end.y) < 24.0 and absf(bite_gap(dog)) <= reach

func _process(_delta: float) -> void:
	if leve and (is_bitten() or rope_was_bitten):
		rope_was_bitten = is_bitten()
		queue_redraw()

func _draw() -> void:
	if not leve:
		return
	var mine := get_rect()
	var bottom := mine.end.y - global_position.y
	var dog := biter()
	for side in [-1.0, 1.0]:
		var x: float = (mine.position.x if side < 0.0 else mine.end.x) - global_position.x - side * 2.0
		var knot := Vector2(x, bottom - ROPE_HEIGHT)
		var points := PackedVector2Array([knot, knot + Vector2(side * 8.0, 5.0), knot + Vector2(side * 9.0, 13.0), knot + Vector2(side * 2.0, 17.0)])
		if dog and side == -dog.bite_side:
			var at: Vector2 = dog.MOUTHS[dog.character_type]
			var mouth: Vector2 = dog.sprite.to_global(Vector2(at.x * dog.bite_side, at.y))
			points = PackedVector2Array([knot, to_local(mouth)])
		draw_polyline(points, Color("2b1712"), 7.0)
		draw_polyline(points, Color("e2b968"), 3.0)

func get_push_direction(dog: CharacterBody2D = pusher) -> float:
	if dog == null or not is_on_floor() or not dog.is_on_floor():
		return 0.0
	var mine := get_rect()
	var other := body_rect(dog)
	if other.end.y <= mine.position.y + 4.0 or other.position.y >= mine.end.y - 4.0:
		return 0.0
	if dog.move_input > 0.0 and absf(other.end.x - mine.position.x) <= push_detect_margin:
		return 1.0
	if dog.move_input < 0.0 and absf(other.position.x - mine.end.x) <= push_detect_margin:
		return -1.0
	return 0.0

func get_rect() -> Rect2:
	return body_rect(self)

func body_rect(body: Node2D) -> Rect2:
	var shape: CollisionShape2D = body.get_node("CollisionShape2D")
	var size: Vector2 = (shape.shape as RectangleShape2D).size
	return Rect2(body.global_position + shape.position - size / 2.0, size)
