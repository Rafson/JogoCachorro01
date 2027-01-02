extends Node2D
## Pedaco de pedra ou de aco que cai do ceu depois de um foguete. Quebra no primeiro chao,
## plataforma ou teto que encontrar: quem esta embaixo de um fica protegido.

const Util := preload("res://scripts/aventura/util.gd")
const Sound := preload("res://scripts/sound.gd")
const SHAPES := [
	[Vector2(-15, 3), Vector2(-9, -12), Vector2(5, -14), Vector2(15, -4), Vector2(11, 11), Vector2(-5, 14)],
	[Vector2(-17, -5), Vector2(-3, -11), Vector2(14, -8), Vector2(17, 5), Vector2(3, 12), Vector2(-13, 9)],
	[Vector2(-19, -7), Vector2(13, -10), Vector2(19, 2), Vector2(8, 9), Vector2(-16, 7)],
	[Vector2(-9, -19), Vector2(8, -15), Vector2(6, 6), Vector2(11, 17), Vector2(-7, 19)],
]
const STONE := Color("8a7468")
const STEEL := Color("9aa6b8")
const OUTLINE := Color("1f1620")

var damage: float = 8.0
var kind: int = 0
var speed: float = 300.0
var spin: float = 2.0
## Ponto onde vai bater, para a sombra que avisa.
var landing: Vector2
var drop: float = 1.0

func _ready() -> void:
	z_index = 4
	kind = randi() % SHAPES.size()
	rotation = randf() * TAU
	spin = randf_range(2.0, 5.0) * (1.0 if randf() < 0.5 else -1.0)
	scale = Vector2.ONE * randf_range(0.8, 1.25)
	drop = maxf(1.0, landing.y - global_position.y)

func _physics_process(delta: float) -> void:
	speed = minf(speed + 520.0 * delta, 800.0)
	rotation += spin * delta
	var next := global_position + Vector2(0.0, speed * delta)
	# Plataformas moveis podem entrar no caminho: confere a cada passo.
	var hit := get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(global_position, next + Vector2(0.0, 12.0), 1))
	if not hit.is_empty():
		shatter(hit["position"])
		return
	global_position = next
	queue_redraw()
	var manager := get_tree().get_first_node_in_group("game_manager")
	if manager and manager.debris_hit(Rect2(global_position - Vector2(13, 13), Vector2(26, 26)), damage):
		shatter(global_position)

func shatter(at: Vector2) -> void:
	global_position = at
	Util.burst(get_parent(), at - Vector2(0.0, 4.0), STEEL if kind >= 2 else STONE, 7, 190.0, 5.0)
	var noise := Sound.make_player(get_parent())
	noise.global_position = at
	noise.stream = Sound.pick("pedra_quebra")
	noise.volume_db = -17.0
	noise.finished.connect(noise.queue_free)
	noise.play()
	queue_free()

func _draw() -> void:
	# A sombra cresce no chao enquanto o fragmento chega.
	var near := clampf(1.0 - (landing.y - global_position.y) / drop, 0.0, 1.0)
	draw_set_transform_matrix(global_transform.affine_inverse())
	draw_set_transform_matrix(global_transform.affine_inverse() * Transform2D(0.0, Vector2(1.0, 0.25), 0.0, landing))
	draw_circle(Vector2.ZERO, 10.0 + 14.0 * near, Color(0.05, 0.02, 0.08, 0.2 + 0.35 * near))
	# Rastro de poeira, sempre para cima.
	draw_set_transform_matrix(global_transform.affine_inverse() * Transform2D(0.0, global_position))
	draw_line(Vector2(0, -10), Vector2(0, -46), Color(1, 0.9, 0.75, 0.28), 7.0)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var points := PackedVector2Array(SHAPES[kind])
	var color := STEEL if kind >= 2 else STONE
	draw_colored_polygon(points, color)
	draw_colored_polygon(PackedVector2Array([points[0], points[1], points[2], Vector2.ZERO]), color.lightened(0.28))
	points.append(points[0])
	draw_polyline(points, OUTLINE, 3.0)
	if kind >= 2:
		for p in [points[1] * 0.55, points[3] * 0.5]:
			draw_circle(p, 2.2, OUTLINE)
