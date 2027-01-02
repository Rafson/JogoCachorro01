extends Area2D
## Agua ou lancas: so o Mastim atravessa. Os outros voltam ao ultimo lugar seguro.
## Fogo: ninguem atravessa, nem o Mastim. Ele apaga com os botoes do mesmo canal,
## e embaixo dele sempre ha lancas.

const Sound := preload("res://scripts/sound.gd")
const Util := preload("res://scripts/aventura/util.gd")

@export_enum("fogo", "agua", "lancas", "queda") var tipo: int = 0
@export var dano: float = 10.0
## Largura do vao (so no tipo "queda", que e invisivel e devolve qualquer cachorro sem dano).
@export var largura: float = 0.0

## So no fogo: botoes que o apagam de vez.
@export var canal: String = ""

var clock: float = 0.0
## Fogo ja apagado.
var out: bool = false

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
	if out:
		return false
	var half: Vector2 = ($CollisionShape2D.shape as RectangleShape2D).size / 2.0
	var gap: Vector2 = (at - $CollisionShape2D.global_position).abs() - half
	return gap.x < margin and gap.y < margin

func switched_off() -> bool:
	var plates := get_tree().get_nodes_in_group("botoes").filter(func(p): return p.canal == canal)
	return not plates.is_empty() and plates.all(func(p): return p.pressed)

func put_out() -> void:
	out = true
	Util.burst(get_parent(), global_position + Vector2(0.0, -24.0), Color(0.75, 0.76, 0.8), 10, 260.0, 12.0)
	var fade := create_tween().set_parallel()
	fade.tween_property(picture, "scale:y", 0.0, 0.9)
	fade.tween_property(picture, "position:y", 0.0, 0.9)
	fade.tween_property(picture, "modulate:a", 0.0, 0.9)
	# A chama do meio mostra para a camera que o caminho abriu.
	var flames := get_tree().get_nodes_in_group("perigos").filter(func(h): return h.tipo == 0 and h.canal == canal)
	if flames[flames.size() / 2] == self:
		Sound.play_ui("agua", -2.0)
		get_tree().call_group("game_manager", "gate_opened", self)

func _physics_process(delta: float) -> void:
	clock += delta
	if tipo == 0 and canal != "" and not out and switched_off():
		put_out()
	if out:
		picture.frame = int(clock * 10.0) % 4
		return
	match tipo:
		0:
			picture.frame = int(clock * 10.0) % 4
		1:
			picture.region_rect.position.x = fmod(floorf(clock * 14.0) * 2.0, 160.0)
	for body in get_overlapping_bodies():
		if "character_type" in body and (tipo == 3 or tipo == 0 or body.character_type != "character_2"):
			get_tree().call_group("game_manager", "hazard_hit", body, dano)
