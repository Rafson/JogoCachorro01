extends CharacterBody2D

@export var gravity: float = 2340.0
@export var max_fall_speed: float = 1080.0
@export var push_detect_margin: float = 8.0
@export var push_speed: float = 85.0
@export var friction: float = 0.8

const Sound := preload("res://scripts/sound.gd")

## Caixa leve: o Jack Russell tambem consegue empurrar.
@export var leve: bool = false

var pusher: CharacterBody2D = null
var helper: CharacterBody2D = null
var was_pushed: Dictionary = {}
var rope_was_bitten: bool = false

const ROPE_HEIGHT := 47.0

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
	for dog in [pusher, helper]:
		if dog == null:
			continue
		var push := get_push_direction(dog)
		if "pushing" in dog and (push != 0.0 or was_pushed.get(dog, false)):
			# So quem estava sendo empurrada desliga a pose: pode haver varias pedras.
			dog.pushing = push != 0.0
		was_pushed[dog] = push != 0.0
		if push != 0.0:
			direction = push
	velocity.x = direction * push_speed if direction != 0.0 else velocity.x * friction
	if is_bitten() and helper.move_input != helper.bite_side:
		# Mordida: acompanha o Jack Russell, mantendo a mesma distancia.
		velocity.x = helper.get_real_velocity().x - helper.bite_side * (bite_gap(helper) - 2.0) * 12.0
	var fall_speed := velocity.y
	move_and_slide()
	update_sound(fall_speed, was_on_floor)

# ----- Corda para o Jack Russell morder (so nas caixas leves) -----

func is_bitten() -> bool:
	return helper != null and helper.biting == self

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
	for side in [-1.0, 1.0]:
		var x: float = (mine.position.x if side < 0.0 else mine.end.x) - global_position.x - side * 2.0
		var knot := Vector2(x, bottom - ROPE_HEIGHT)
		var points := PackedVector2Array([knot, knot + Vector2(side * 8.0, 5.0), knot + Vector2(side * 9.0, 13.0), knot + Vector2(side * 2.0, 17.0)])
		if is_bitten() and side == -helper.bite_side:
			var mouth: Vector2 = helper.sprite.to_global(Vector2(helper.MOUTH.x * helper.bite_side, helper.MOUTH.y))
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
