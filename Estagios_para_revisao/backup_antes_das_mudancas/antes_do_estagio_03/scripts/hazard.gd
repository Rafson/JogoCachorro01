extends Area2D
## Fogo, agua ou lancas: so o Mastim atravessa. Os outros voltam ao ultimo lugar seguro.

const Sound := preload("res://scripts/sound.gd")

@export_enum("fogo", "agua", "lancas", "queda") var tipo: int = 0
@export var dano: float = 10.0
## Largura do vao (so no tipo "queda", que e invisivel e devolve qualquer cachorro sem dano).
@export var largura: float = 0.0

var clock: float = 0.0

@onready var picture: Sprite2D = get_node_or_null("Sprite2D")

func _ready() -> void:
	add_to_group("perigos")
	clock = global_position.x * 0.013
	if tipo == 3:
		dano = 0.0
		var strip := RectangleShape2D.new()
		strip.size = Vector2(largura, 30.0)
		$CollisionShape2D.shape = strip
	if tipo == 1:
		body_entered.connect(_on_water_entered)
		body_exited.connect(_on_water_exited)

func _on_water_entered(body: Node2D) -> void:
	if "speed_multiplier" in body:
		body.speed_multiplier = 0.9
		Sound.play_ui("agua", -5.0)

func _on_water_exited(body: Node2D) -> void:
	if "speed_multiplier" in body:
		body.speed_multiplier = 1.0

## Verdadeiro se o ponto estiver encostado neste perigo.
func is_near(at: Vector2, margin: float) -> bool:
	var half: Vector2 = ($CollisionShape2D.shape as RectangleShape2D).size / 2.0
	var gap: Vector2 = (at - $CollisionShape2D.global_position).abs() - half
	return gap.x < margin and gap.y < margin

func _physics_process(delta: float) -> void:
	clock += delta
	match tipo:
		0:
			picture.frame = int(clock * 10.0) % 4
		1:
			picture.region_rect.position.x = fmod(floorf(clock * 14.0) * 2.0, 160.0)
	for body in get_overlapping_bodies():
		if "character_type" in body and (tipo == 3 or body.character_type != "character_2"):
			get_tree().call_group("game_manager", "hazard_hit", body, dano)
