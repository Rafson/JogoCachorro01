extends Area2D

@export var points: int = 1
@export var add_points_enabled: bool = false
@export var add_points: int = 0
@export var remove_points_enabled: bool = false
@export var remove_points: int = 0
@export var add_health_enabled: bool = false
@export var add_health: float = 0.0
@export var remove_health_enabled: bool = false
@export var remove_health: float = 0.0
@export var consumable: bool = true
@export var is_spike: bool = false
@export var reapply_interval_ms: int = 1200
@export var float_height: float = 4.0

var _touch_state: Dictionary = {}
var _game_manager: Node = null
var _consumed: bool = false
var _visual: AnimatedSprite2D = null
var _base_y: float = 0.0

func _ready() -> void:
	add_to_group("items")
	if is_collectible():
		add_to_group("collectibles")
	_visual = get_node_or_null("AnimatedSprite2D")
	if _visual:
		_base_y = _visual.position.y
		_visual.play()
		_visual.set_frame_and_progress(int(global_position.x / 37.0) % _visual.sprite_frames.get_frame_count(_visual.animation), 0.0)
		# Lembrancas das familias: cada uma mostra um objeto, sempre o mesmo.
		if _visual.animation == &"coin":
			_visual.pause()

## Lembrancas e ossos; espinhos e sujeira nao contam para completar a fase.
func is_collectible() -> bool:
	return consumable and not remove_health_enabled and not is_spike

func _process(_delta: float) -> void:
	if _visual and is_collectible():
		_visual.position.y = _base_y + sin(Time.get_ticks_msec() / 320.0 + global_position.x * 0.02) * float_height
		if _visual.animation == &"coin":
			_visual.rotation = sin(Time.get_ticks_msec() / 450.0 + global_position.x * 0.013) * 0.16

func _physics_process(_delta: float) -> void:
	if _consumed:
		return
	if _game_manager == null:
		_game_manager = get_tree().get_first_node_in_group("game_manager")
		if _game_manager == null:
			return

	var now := Time.get_ticks_msec()
	var overlapping := get_overlapping_bodies()

	for character in _game_manager.characters:
		if (is_spike and character.character_type == "character_2") or character.is_dead:
			continue
		# Quem so acompanha o grupo (fase 2) nao se machuca: o jogador nao o controla.
		if remove_health_enabled and character.scripted and not character.controllable:
			continue

		if not _touch_state.has(character):
			_touch_state[character] = {"was_touching": false, "last_effect_time": -reapply_interval_ms}
		var state: Dictionary = _touch_state[character]

		var touching: bool = overlapping.has(character)
		var can_apply: bool = touching and (consumable or now - state["last_effect_time"] >= reapply_interval_ms)

		if can_apply:
			apply_effect(character)
			if consumable:
				_consumed = true
				queue_free()
				return
			state["last_effect_time"] = now

		state["was_touching"] = touching

func apply_effect(character: CharacterBody2D) -> void:
	var gained: int = 0
	if add_points_enabled:
		gained = add_points
	elif is_collectible():
		gained = points
	_game_manager.score += gained
	if remove_points_enabled:
		_game_manager.score = maxi(0, _game_manager.score - remove_points)
	if add_health_enabled:
		character.heal(add_health)
	if remove_health_enabled:
		character.take_damage(remove_health)
	if gained > 0 and _game_manager.has_method("show_pickup"):
		var shape: CollisionShape2D = $CollisionShape2D
		_game_manager.show_pickup(shape.global_position, gained, add_health if add_health_enabled else 0.0)
