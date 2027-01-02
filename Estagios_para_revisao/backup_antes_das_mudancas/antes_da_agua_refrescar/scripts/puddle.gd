extends Area2D
## Poca d'agua: espirra e deixa o cachorro um pouco mais lento enquanto esta dentro.

const Sound := preload("res://scripts/sound.gd")
const DROP := preload("res://assets/fase2/gota.png")

@export var slowdown: float = 0.75
@export var splash_every: float = 0.16

var water: AudioStreamPlayer2D
var timers: Dictionary = {}
var clock: float = 0.0

@onready var picture: Sprite2D = $Sprite2D

func _ready() -> void:
	water = Sound.make_player(self, 3)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node2D) -> void:
	if "speed_multiplier" in body:
		body.speed_multiplier = slowdown
		timers[body] = splash_every
		splash(body, 14, 0.0)

func _on_body_exited(body: Node2D) -> void:
	if timers.erase(body):
		body.speed_multiplier = 1.0

func _process(delta: float) -> void:
	clock += delta
	picture.frame = int(clock * 4.0) % 3
	for body in timers:
		timers[body] -= delta
		if timers[body] <= 0.0 and absf(body.velocity.x) > 60.0:
			timers[body] = splash_every
			splash(body, 6, -8.0)

func splash(body: Node2D, amount: int, db: float) -> void:
	water.stream = Sound.pick("agua")
	water.volume_db = db - 4.0
	water.pitch_scale = randf_range(0.9, 1.15)
	water.play()
	var p := CPUParticles2D.new()
	p.texture = DROP
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = 0.5
	p.direction = Vector2(0, -1)
	p.spread = 55.0
	p.gravity = Vector2(0, 900)
	p.initial_velocity_min = 120.0
	p.initial_velocity_max = 280.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	p.z_index = 5
	p.position = Vector2(clampf(body.global_position.x - global_position.x, -70.0, 70.0), -4.0)
	add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true
