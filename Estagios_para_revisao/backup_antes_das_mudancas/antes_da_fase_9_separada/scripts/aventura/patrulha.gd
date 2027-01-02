@tool
extends Area2D
## Aspirador robo ou carrinho de bagagem que vai e volta. Pule por cima.

const Util := preload("res://scripts/aventura/util.gd")
const Sound := preload("res://scripts/sound.gd")
const PICTURES := ["aspirador", "carrinho_bagagem"]
const SIZES := [Vector2(68, 24), Vector2(128, 58)]
const NOISES := ["aspirador", "motor"]

@export_enum("aspirador", "carrinho de bagagem") var tipo: int = 0
## Ate onde vai, para a direita (negativo: para a esquerda).
@export var alcance: float = 400.0
@export var velocidade: float = 150.0
@export var dano: float = 10.0

var direction: float = 1.0
var clock: float = 0.0

@onready var picture: Sprite2D = $Sprite2D
@onready var home: float = position.x

func _ready() -> void:
	z_index = 3
	picture.texture = load("res://assets/fase9/%s.png" % PICTURES[tipo])
	picture.hframes = 2
	picture.position.y = -picture.texture.get_height() / 2.0 + 2.0
	if Engine.is_editor_hint():
		set_physics_process(false)
		return
	collision_layer = 0
	collision_mask = 2
	var r := RectangleShape2D.new()
	r.size = SIZES[tipo]
	$CollisionShape2D.shape = r
	$CollisionShape2D.position.y = -r.size.y / 2.0
	var noise := Sound.make_player(self)
	noise.stream = Util.looped(NOISES[tipo])
	noise.volume_db = -17.0
	noise.max_distance = 700.0
	noise.play()

func _physics_process(delta: float) -> void:
	clock += delta
	var low := minf(home, home + alcance)
	var high := maxf(home, home + alcance)
	position.x += direction * velocidade * delta
	if position.x >= high:
		direction = -1.0
	elif position.x <= low:
		direction = 1.0
	picture.flip_h = direction < 0.0
	picture.frame = int(clock * 8.0) % 2
	for body in get_overlapping_bodies():
		Util.hurt(body, dano, signf(body.global_position.x - global_position.x) * 340.0)
