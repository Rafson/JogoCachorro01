@tool
extends Area2D
## Lama ou neve fofa: o cachorro afunda aos poucos. Pular varias vezes tira ele de la.
## O Mastim, pesado, afunda depressa; o Shih Tzu, leve, quase nao afunda.

const Util := preload("res://scripts/aventura/util.gd")
const Sound := preload("res://scripts/sound.gd")
const SINK := {"character_1": 42.0, "character_2": 60.0, "character_3": 19.0}
const BODY := {"character_1": 68.0, "character_2": 96.0, "character_3": 40.0}

@export_enum("lama", "neve fofa") var tipo: int = 0
@export var largura: float = 300.0:
	set(value):
		largura = value
		queue_redraw()
@export var profundidade: float = 120.0:
	set(value):
		profundidade = value
		queue_redraw()
@export var dano: float = 12.0

var clock: float = 0.0
var buried: Dictionary = {}
var step_wait: float = 0.0
var told: bool = false
var bubbles: Array[Vector3] = []
var noise: AudioStreamPlayer2D

func _ready() -> void:
	z_index = 4
	if Engine.is_editor_hint():
		set_physics_process(false)
		return
	add_to_group("perigos")
	collision_layer = 0
	collision_mask = 2
	process_physics_priority = 1
	var r := RectangleShape2D.new()
	r.size = Vector2(largura, profundidade)
	$CollisionShape2D.shape = r
	$CollisionShape2D.position = Vector2(largura, profundidade) / 2.0
	noise = Sound.make_player(self, 2)
	noise.position.x = largura / 2.0
	for i in int(largura / 45.0):
		bubbles.append(Vector3(randf_range(14.0, largura - 14.0), randf() * 3.0, randf_range(3.0, 8.0)))

func is_near(at: Vector2, margin: float) -> bool:
	return at.x > global_position.x - margin * 0.6 and at.x < global_position.x + largura + margin * 0.6 and absf(at.y - global_position.y) < profundidade + 60.0

func _physics_process(delta: float) -> void:
	clock += delta
	step_wait -= delta
	if Util.near_camera(self, 300.0):
		queue_redraw()
	for body in get_overlapping_bodies():
		if not "character_type" in body or body.is_dead:
			continue
		var depth: float = body.global_position.y - global_position.y
		if depth < 4.0:
			continue
		var kind: String = body.character_type
		if not body.controllable:
			# Os companheiros passam por cima, sem afundar.
			if depth > 12.0:
				body.velocity.y = -130.0
			continue
		body.velocity.y = clampf(body.velocity.y, -580.0, SINK[kind])
		body.velocity.x = clampf(body.velocity.x, -125.0, 125.0)
		body.dash_timer = 0.0
		body.coyote_timer = 0.1
		body.jumps_used = 0
		if step_wait <= 0.0 and (absf(body.velocity.x) > 30.0 or body.velocity.y < -200.0):
			step_wait = 0.34
			noise.stream = Sound.pick("neve" if tipo == 1 else "lama")
			noise.volume_db = -7.0
			noise.play()
			Util.burst(self, Vector2(body.global_position.x, global_position.y), Color("eef6fd") if tipo == 1 else Color("6a4028"), 6, 190.0, 6.0)
		if not told and depth > 25.0:
			told = true
			get_tree().call_group("game_manager", "tell", "Afundando! Pule várias vezes para sair")
		buried[body] = buried.get(body, 0.0) + delta if depth > BODY[kind] * 0.9 else 0.0
		if buried[body] > 0.9:
			buried[body] = 0.0
			get_tree().call_group("game_manager", "hazard_hit", body, dano)

func _draw() -> void:
	var snow := tipo == 1
	var top := Color("f4f9ff") if snow else Color("8a5a36")
	var body := Color("cfe0f1") if snow else Color("6b4027")
	var deep := Color("8fadd0") if snow else Color("3d2218")
	var line := PackedVector2Array()
	var n := maxi(4, int(largura / 12.0))
	for i in n + 1:
		var x := largura * i / n
		var wave := sin(x * 0.035 + clock * (0.0 if snow else 1.6)) * 4.0 + sin(x * 0.09 + 1.0) * 2.0
		line.append(Vector2(x, snappedf(wave * minf(1.0, minf(x, largura - x) / 30.0), 2.0)))
	for i in n:
		var a := line[i]
		var b := line[i + 1]
		draw_polygon(PackedVector2Array([a, b, Vector2(b.x, profundidade), Vector2(a.x, profundidade)]), PackedColorArray([body, body, deep, deep]))
		draw_polygon(PackedVector2Array([a, b, b + Vector2(0, 9), a + Vector2(0, 9)]), PackedColorArray([top, top, top, top]))
	draw_polyline(line, Color.WHITE if snow else Color("b98452"), 3.0)
	for i in int(largura / 26.0):
		var at := Vector2(fmod(i * 137.0, largura - 12.0) + 4.0, 20.0 + fmod(i * 71.0, maxf(8.0, profundidade - 36.0)))
		draw_rect(Rect2(at.snapped(Vector2(2, 2)), Vector2(8, 3)), Color(top, 0.35))
	for b in bubbles:
		var t := fmod(clock * 0.6 + b.y, 3.0) / 3.0
		if snow:
			if t < 0.25:
				draw_rect(Rect2(b.x, b.z * 2.0, 3, 3), Color.WHITE)
		elif t < 0.5:
			draw_circle(Vector2(b.x, 6.0 - t * 8.0), b.z * t * 2.0, Color("9c6a42"))
			draw_circle(Vector2(b.x - 1.0, 5.0 - t * 8.0), b.z * t * 0.8, Color("c99868"))
