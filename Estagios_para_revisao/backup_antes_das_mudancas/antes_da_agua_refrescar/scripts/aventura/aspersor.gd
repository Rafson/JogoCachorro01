@tool
extends Area2D
## Regador de jardim: esguicha por um tempo e para. Molha e empurra.

const Util := preload("res://scripts/aventura/util.gd")
const Sound := preload("res://scripts/sound.gd")

@export var ligado: float = 1.3
@export var desligado: float = 1.7
@export var atraso: float = 0.0
@export var dano: float = 5.0

var clock: float = 0.0
var on: bool = false
var noise: AudioStreamPlayer2D
var jets: Array[CPUParticles2D] = []

func _ready() -> void:
	if Engine.is_editor_hint():
		set_physics_process(false)
		return
	clock = atraso
	noise = Sound.make_player(self)
	noise.stream = Sound.pick("jato_agua")
	noise.volume_db = -10.0
	for side in [-1.0, 0.0, 1.0]:
		var p := CPUParticles2D.new()
		p.texture = load("res://assets/fase2/gota.png")
		p.position = Vector2(side * 10.0, -28.0)
		p.amount = 34
		p.lifetime = 0.8
		p.direction = Vector2(side * 0.75, -1.0)
		p.spread = 7.0
		p.gravity = Vector2(0, 760)
		p.initial_velocity_min = 260.0
		p.initial_velocity_max = 330.0
		p.scale_amount_min = 0.8
		p.scale_amount_max = 1.5
		p.emitting = false
		p.z_index = 4
		add_child(p)
		jets.append(p)

func _physics_process(delta: float) -> void:
	clock = fmod(clock + delta, ligado + desligado)
	var now := clock < ligado
	if now != on:
		on = now
		for j in jets:
			j.emitting = on
		if on and Util.near_camera(self, 100.0):
			noise.play()
	if on and clock > 0.15:
		for body in get_overlapping_bodies():
			Util.hurt(body, dano, signf(body.global_position.x - global_position.x + 0.1) * 330.0)
