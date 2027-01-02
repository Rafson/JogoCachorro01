@tool
extends Node2D
## Algo pendurado que treme e cai quando o cachorro passa embaixo; depois volta.

const Util := preload("res://scripts/aventura/util.gd")
const Sound := preload("res://scripts/sound.gd")
const PICTURES := ["estalactite", "pedra_caindo", "vaso_caindo"]
## De onde cada coisa pende: beiral de neve, beiral de terra ou prateleira.
const HOLDERS := ["saliencia_neve", "saliencia_terra", "saliencia_madeira"]
const COLORS := [Color("bfe6fb"), Color("86706a"), Color("3f78b8")]
const BREAK := ["gelo_quebra", "pedra_quebra", "gelo_quebra"]

@export_enum("gelo", "pedra", "vaso") var tipo: int = 0:
	set(value):
		tipo = value
		if is_inside_tree():
			$Sprite2D.texture = load("res://assets/fase9/%s.png" % PICTURES[tipo])
## Largura da faixa, embaixo, que dispara a queda.
@export var faixa: float = 150.0
@export var dano: float = 12.0
@export var volta: float = 4.0

var state: int = 0
var timer: float = 0.0
var speed: float = 0.0
var ground: float = NAN
var noise: AudioStreamPlayer2D

@onready var picture: Sprite2D = $Sprite2D
@onready var home: Vector2 = $Sprite2D.position

func _ready() -> void:
	picture.texture = load("res://assets/fase9/%s.png" % PICTURES[tipo])
	$Suporte.texture = load("res://assets/fase9/%s.png" % HOLDERS[tipo])
	if tipo == 2:
		# O vaso fica em cima da prateleira.
		$Suporte.position.y = 72.0
		$Suporte.z_index = -1
	if Engine.is_editor_hint():
		set_physics_process(false)
		return
	noise = Sound.make_player(self)

func _physics_process(delta: float) -> void:
	if state == 0 and not Util.near_camera(self, 100.0):
		return
	if is_nan(ground):
		ground = Util.ground_y(self, global_position + Vector2(0, 70), 1200.0)
		if is_nan(ground):
			ground = global_position.y + 900.0
	var dog := leader()
	match state:
		0:
			if dog and absf(dog.global_position.x - global_position.x) < faixa / 2.0 and dog.global_position.y > global_position.y + 40.0 and dog.global_position.y < ground + 40.0:
				state = 1
				timer = 0.5
				noise.stream = Sound.pick("estalo")
				noise.volume_db = -4.0
				noise.play()
		1:
			timer -= delta
			picture.position.x = home.x + sin(timer * 90.0) * 4.0
			if timer <= 0.0:
				state = 2
				speed = 60.0
		2:
			speed = minf(speed + 1900.0 * delta, 1000.0)
			picture.position.y += speed * delta
			var tip := picture.global_position.y + picture.texture.get_height() / 2.0
			if dog:
				var body: Rect2 = manager().get_character_rect(dog)
				var mine := Rect2(picture.global_position - Vector2(16, 30), Vector2(32, 60))
				if body.intersects(mine) and Util.hurt(dog, dano, 0.0):
					tip = ground
			if tip >= ground:
				Util.burst(self, picture.global_position, COLORS[tipo], 14, 280.0, 7.0)
				noise.position = picture.position
				noise.stream = Sound.pick(BREAK[tipo])
				noise.volume_db = -5.0
				noise.play()
				picture.visible = false
				state = 3
				timer = volta
		3:
			timer -= delta
			if timer <= 0.0:
				state = 0
				picture.visible = true
				picture.position = home
				picture.modulate.a = 0.0
				create_tween().tween_property(picture, "modulate:a", 1.0, 0.5)

func manager() -> Node:
	return get_tree().get_first_node_in_group("game_manager")

func leader() -> CharacterBody2D:
	var m := manager()
	return null if m == null or m.characters[m.active_index].is_dead else m.characters[m.active_index]
