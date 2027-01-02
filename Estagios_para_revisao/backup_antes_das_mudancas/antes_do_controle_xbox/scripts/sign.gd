extends Node2D
## Placa que mostra uma dica quando o cachorro ativo chega perto.

@export_multiline var message: String = ""
@export var radius: float = 190.0

@onready var bubble: PanelContainer = $Bubble

func _ready() -> void:
	$Bubble/Label.text = message
	bubble.modulate.a = 0.0

func _process(delta: float) -> void:
	var manager := get_tree().get_first_node_in_group("game_manager")
	if manager == null:
		return
	var dog: Node2D = manager.characters[manager.active_index]
	var gap := (dog.global_position - global_position).abs()
	var near := gap.x < radius and gap.y < 70.0
	bubble.modulate.a = move_toward(bubble.modulate.a, 1.0 if near else 0.0, delta * 5.0)
	bubble.position = Vector2(-bubble.size.x / 2.0, -150.0 - bubble.size.y)
