extends Node2D
## Faz cair do ceu caixas de rodinhas, uma em cima da outra, neste ponto (o chao onde elas pousam).
## Cada aperto do botao do mesmo canal traz mais uma. O latido do Mastim (tecla C) quebra a
## caixa a frente dele, e outra cai no lugar de origem.

const Util := preload("res://scripts/aventura/util.gd")
const Sound := preload("res://scripts/sound.gd")
const CAIXA := preload("res://scenes/pecas/caixa_movel.tscn")
const SIZE := Vector2(100.0, 90.0)
const BARK_REACH := 130.0

## Botoes que pedem uma caixa nova. Vazio: so repoe a que quebrar.
@export var canal: String = ""
## Caixas que ja comecam empilhadas aqui.
@export var iniciais: int = 0
## Quantas caixas podem existir ao mesmo tempo.
@export var limite: int = 14
## De que altura elas caem.
@export var altura: float = 760.0

var boxes: Array = []
var was_pressed: bool = false
var shown: bool = false
var last_bark: float = 0.0
var near_hint: bool = false

func _ready() -> void:
	for i in iniciais:
		add_box(global_position.y - SIZE.y * (i + 1))

func manager() -> Node:
	return get_tree().get_first_node_in_group("game_manager")

func add_box(top: float) -> void:
	var box := CAIXA.instantiate()
	add_child(box)
	box.global_position = Vector2(global_position.x - SIZE.x / 2.0, top)
	box.reset_physics_interpolation()
	boxes.append(box)
	var game := manager()
	if game and game.is_node_ready():
		box.pusher = game.characters[1]
		box.helper = game.characters[0]

## Uma caixa nova cai do ceu, acima da pilha mais alta que estiver no caminho.
func drop_box() -> void:
	var top := global_position.y - altura
	for box in boxes:
		if absf(box.get_rect().get_center().x - global_position.x) < SIZE.x:
			top = minf(top, box.global_position.y - SIZE.y * 2.0)
	add_box(top)

func _physics_process(_delta: float) -> void:
	boxes = boxes.filter(func(b): return is_instance_valid(b) and not b.is_queued_for_deletion())
	var game := manager()
	if game == null:
		return
	var plates := get_tree().get_nodes_in_group("botoes").filter(func(p): return canal != "" and p.canal == canal)
	var pressed := plates.any(func(p): return p.pressed)
	if pressed and not was_pressed:
		order_box(game)
	was_pressed = pressed
	hear_bark(game)

func order_box(game: Node) -> void:
	if boxes.size() >= limite:
		game.hud.show_notice("Já há caixas demais! O Mastim pode quebrar uma com o latido (C)", 3.5)
		return
	drop_box()
	if not shown:
		shown = true
		game.gate_opened(self)

func hear_bark(game: Node) -> void:
	var mastiff: CharacterBody2D = game.characters[1]
	# So a tecla C: o latido do X troca de cachorro.
	var barked: bool = mastiff.bark_timer > last_bark and mastiff.controllable and not mastiff.bark_requested
	last_bark = mastiff.bark_timer
	var target := box_ahead(game.get_character_rect(mastiff), mastiff.facing_right)
	if target == null:
		near_hint = false if not mastiff.controllable else near_hint
		return
	if barked:
		shatter(target)
	elif mastiff.controllable and not near_hint:
		near_hint = true
		game.hud.show_notice("Aperte C: o latido do Mastim quebra a caixa, e cai outra", 3.0)

func box_ahead(dog: Rect2, right: bool) -> CharacterBody2D:
	var best: CharacterBody2D = null
	var nearest := BARK_REACH
	for box in boxes:
		var rect: Rect2 = box.get_rect()
		if rect.end.y <= dog.position.y + 4.0 or rect.position.y >= dog.end.y - 4.0:
			continue
		if (rect.get_center().x > dog.get_center().x) != right:
			continue
		var gap := maxf(0.0, maxf(rect.position.x - dog.end.x, dog.position.x - rect.end.x))
		if gap < nearest:
			nearest = gap
			best = box
	return best

func shatter(box: CharacterBody2D) -> void:
	var center: Vector2 = box.get_rect().get_center()
	for dog in [box.pusher, box.helper]:
		if dog:
			dog.pushing = false
			if dog.biting == box:
				dog.biting = null
	for side in [-25.0, 25.0]:
		Util.burst(self, center + Vector2(side, 0.0), Color("b98046"), 12, 320.0, 10.0)
	var noise := Sound.make_player(self)
	noise.global_position = center
	noise.stream = Sound.pick("pedra_quebra")
	noise.finished.connect(noise.queue_free)
	noise.play()
	boxes.erase(box)
	box.queue_free()
	await get_tree().create_timer(0.7, false).timeout
	drop_box()
