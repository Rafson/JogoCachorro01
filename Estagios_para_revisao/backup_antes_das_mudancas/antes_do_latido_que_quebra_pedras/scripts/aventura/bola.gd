extends RigidBody2D
## Pedra ou bola de neve que rola morro abaixo. O Mastim a quebra sem se ferir.

const Util := preload("res://scripts/aventura/util.gd")
const Sound := preload("res://scripts/sound.gd")

var neve: bool = false
var dano: float = 14.0
var raio: float = 38.0
var alcance: float = 1600.0
var start: Vector2
var stuck: float = 0.0
var life: float = 0.0
var area: Area2D
var ball: CircleShape2D
var hit_ball: CircleShape2D
var picture: Sprite2D
var noise: AudioStreamPlayer2D
var broken: bool = false

func _ready() -> void:
	start = global_position
	collision_layer = 0
	collision_mask = 1
	gravity_scale = 1.7
	mass = 4.0
	z_index = 3
	var m := PhysicsMaterial.new()
	m.friction = 0.9
	m.bounce = 0.18
	physics_material_override = m
	ball = CircleShape2D.new()
	ball.radius = raio
	var c := CollisionShape2D.new()
	c.shape = ball
	add_child(c)
	area = Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	hit_ball = CircleShape2D.new()
	hit_ball.radius = raio * 0.86
	var c2 := CollisionShape2D.new()
	c2.shape = hit_ball
	area.add_child(c2)
	add_child(area)
	picture = Sprite2D.new()
	picture.texture = load("res://assets/fase9/bola_neve.png" if neve else "res://assets/fase9/pedra_rolante.png")
	add_child(picture)
	noise = Sound.make_player(self)
	noise.stream = Util.looped("pedra_rolando")
	noise.volume_db = -9.0
	noise.play()
	resize()

func resize() -> void:
	picture.scale = Vector2.ONE * raio / 43.0
	ball.radius = raio
	hit_ball.radius = raio * 0.86

func _physics_process(delta: float) -> void:
	life += delta
	linear_velocity.x = clampf(linear_velocity.x, -400.0, 400.0)
	if neve and raio < 58.0:
		raio += absf(linear_velocity.x) * delta * 0.012
		resize()
	stuck = stuck + delta if linear_velocity.length() < 45.0 and life > 0.8 else 0.0
	if stuck > 0.35 or life > 14.0 or absf(global_position.x - start.x) > alcance:
		smash()
		return
	for body in area.get_overlapping_bodies():
		if not Util.is_target(body):
			continue
		if body.character_type == "character_2":
			smash()
		elif Util.hurt(body, dano, signf(linear_velocity.x) * 380.0):
			smash()
		return

func smash() -> void:
	if broken:
		return
	broken = true
	Util.burst(get_parent(), global_position, Color("e4f0fb") if neve else Color("8d7f7c"), 18, 330.0, 9.0)
	var p := Sound.make_player(get_parent())
	p.stream = Sound.pick("neve" if neve else "pedra_quebra")
	p.volume_db = -3.0
	p.global_position = global_position
	p.finished.connect(p.queue_free)
	p.play()
	queue_free()
