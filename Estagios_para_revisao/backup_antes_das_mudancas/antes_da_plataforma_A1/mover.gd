extends AnimatableBody2D
## Plataforma que vai e volta entre a posicao inicial e "destino".
## Com um canal, so funciona enquanto os botoes daquele canal valem; sem, nunca para.

## Ate onde vai, em relacao a posicao inicial.
@export var destino: Vector2 = Vector2(0.0, -300.0)
@export var velocidade: float = 160.0
## Espera em cada ponta, para dar tempo de subir.
@export var pausa: float = 2.2
@export var canal: String = ""
@export var cor: Color = Color("ffd84a")

var progress: float = 0.0
var direction: float = 1.0
var waiting: float = 0.0
var was_on: bool = false
var shown: bool = false

@onready var home: Vector2 = position
@onready var trip: float = maxf(0.1, destino.length() * 1.25 / velocidade)

func _ready() -> void:
	add_to_group("plataformas_moveis")
	waiting = pausa
	$Luz.modulate = cor if canal != "" else Color("7dff9a")
	# O trilho fica parado enquanto a plataforma anda.
	var rail := Line2D.new()
	rail.points = [Vector2(0.0, 12.0), destino + Vector2(0.0, 12.0)]
	rail.width = 6.0
	rail.default_color = Color(0.2, 0.22, 0.3, 0.75)
	rail.z_index = -2
	rail.position = position
	get_parent().add_child.call_deferred(rail)

func is_on() -> bool:
	if canal == "":
		return true
	var plates := get_tree().get_nodes_in_group("botoes").filter(func(p): return p.canal == canal)
	return not plates.is_empty() and plates.all(func(p): return p.pressed)

func _physics_process(delta: float) -> void:
	var on := is_on()
	if on and not was_on:
		waiting = 0.6
		if canal != "" and not shown:
			shown = true
			get_tree().call_group("game_manager", "gate_opened", self)
	was_on = on
	$Luz.modulate.a = 1.0 if on else 0.25
	if not on:
		# Sem energia, volta devagar ao comeco.
		direction = 1.0
		progress = move_toward(progress, 0.0, delta / trip)
	elif waiting > 0.0:
		waiting -= delta
	else:
		progress = clampf(progress + direction * delta / trip, 0.0, 1.0)
		if progress == 0.0 or progress == 1.0:
			direction = 1.0 if progress == 0.0 else -1.0
			waiting = pausa
	position = home + destino * smoothstep(0.0, 1.0, progress)
