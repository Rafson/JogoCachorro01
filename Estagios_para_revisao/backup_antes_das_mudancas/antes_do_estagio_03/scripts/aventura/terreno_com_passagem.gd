@tool
extends Node2D
## Montanha ou paredao macico com uma passagem baixa por baixo, onde so o Shih Tzu cabe.
## Edite "topo", "teto" e "piso" (pontos da esquerda para a direita) e ele se refaz.

## Superficie de cima, por onde os outros cachorros correm.
@export var topo: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(400, 0)]):
	set(value):
		topo = value
		refresh()
## Teto da passagem. Comeca e termina nos mesmos x do topo.
@export var teto: PackedVector2Array = PackedVector2Array([Vector2(0, 200), Vector2(400, 200)]):
	set(value):
		teto = value
		refresh()
## Chao elevado dentro da passagem (vazio: usa o chao da fase).
@export var piso: PackedVector2Array = PackedVector2Array():
	set(value):
		piso = value
		refresh()
## Altura (y) do chao da fase.
@export var base: float = 1360.0
## Largura das tabuas de subida nas duas pontas (0: sem tabua). O Shih Tzu passa por baixo delas.
@export var tabuas: float = 0.0
@export var textura: Texture2D
@export var borda: Texture2D
@export var borda_acima: float = 14.0
## Cor do fundo da passagem; com transparencia, a paisagem aparece atras.
@export var cor_passagem: Color = Color(0.36, 0.29, 0.34)

const DEPTHS := [0.0, 60.0, 220.0, 520.0, 4000.0]
const LIGHT := [1.0, 0.95, 0.8, 0.66, 0.6]
const SHADE := Color(0.34, 0.3, 0.42)
const OUTLINE := Color(0.12, 0.08, 0.12)

## Corpos das tabuas: a fase libera o Shih Tzu delas.
var ramps: Array[StaticBody2D] = []

func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	refresh()

func refresh() -> void:
	queue_redraw()
	if not is_inside_tree() or Engine.is_editor_hint():
		return
	for c in get_children():
		if c.has_meta("gerado"):
			c.free()
	ramps.clear()
	var body := new_body()
	var xs := breaks(topo, teto)
	for i in xs.size() - 1:
		add_shape(body, [at(topo, xs[i]), at(topo, xs[i + 1]), at(teto, xs[i + 1]), at(teto, xs[i])])
	for i in piso.size() - 1:
		add_shape(body, [piso[i], piso[i + 1], Vector2(piso[i + 1].x, base + 20.0), Vector2(piso[i].x, base + 20.0)])
	if tabuas > 0.0:
		for tri in ramp_triangles():
			var ramp := new_body()
			add_shape(ramp, tri)
			ramps.append(ramp)

func new_body() -> StaticBody2D:
	var body := StaticBody2D.new()
	body.set_meta("gerado", true)
	add_child(body)
	return body

func add_shape(body: StaticBody2D, points: Array) -> void:
	var shape := ConvexPolygonShape2D.new()
	shape.points = PackedVector2Array(points)
	var node := CollisionShape2D.new()
	node.shape = shape
	body.add_child(node)

func ramp_triangles() -> Array:
	var a := topo[0]
	var b := topo[topo.size() - 1]
	return [
		[Vector2(a.x - tabuas, base), a, Vector2(a.x, base)],
		[b, Vector2(b.x + tabuas, base), Vector2(b.x, base)],
	]

## Ponto de uma linha na posicao x.
func at(line: PackedVector2Array, x: float) -> Vector2:
	for i in line.size() - 1:
		if x <= line[i + 1].x:
			return Vector2(x, remap(x, line[i].x, line[i + 1].x, line[i].y, line[i + 1].y))
	return Vector2(x, line[line.size() - 1].y)

func breaks(a: PackedVector2Array, b: PackedVector2Array) -> Array[float]:
	var xs: Array[float] = []
	for p in a + b:
		if not xs.has(p.x):
			xs.append(p.x)
	xs.sort()
	return xs

func quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, top: Color, bottom: Color) -> void:
	var s := textura.get_size()
	draw_polygon(PackedVector2Array([a, b, c, d]), PackedColorArray([top, top, bottom, bottom]), PackedVector2Array([a / s, b / s, c / s, d / s]), textura)

func grass(line: PackedVector2Array, tint: Color) -> void:
	if borda == null:
		return
	var w := float(borda.get_width())
	var down := Vector2(0.0, borda.get_height())
	for i in line.size() - 1:
		var a := line[i] - Vector2(0.0, borda_acima)
		var b := line[i + 1] - Vector2(0.0, borda_acima)
		draw_polygon(PackedVector2Array([a, b, b + down, a + down]), PackedColorArray([tint, tint, tint, tint]), PackedVector2Array([Vector2(a.x / w, 0), Vector2(b.x / w, 0), Vector2(b.x / w, 1), Vector2(a.x / w, 1)]), borda)

func _draw() -> void:
	if textura == null or topo.size() < 2 or teto.size() < 2:
		return
	var floor_line := piso if piso.size() > 1 else PackedVector2Array([Vector2(topo[0].x, base), Vector2(topo[topo.size() - 1].x, base)])
	# Fundo escuro da passagem.
	var xs := breaks(teto, floor_line)
	for i in xs.size() - 1:
		quad(at(teto, xs[i]), at(teto, xs[i + 1]), at(floor_line, xs[i + 1]), at(floor_line, xs[i]), cor_passagem.darkened(0.35), cor_passagem)
	# Chao elevado da passagem, que some aos poucos no chao da fase.
	for i in piso.size() - 1:
		var a := piso[i]
		var b := piso[i + 1]
		if a.y >= base and b.y >= base:
			continue
		var low_a := Vector2(a.x, base + 26.0)
		var low_b := Vector2(b.x, base + 26.0)
		quad(a, b, low_b, low_a, Color.WHITE, Color(0.85, 0.85, 0.85))
		quad(low_a, low_b, low_b + Vector2(0, 50), low_a + Vector2(0, 50), Color(0.85, 0.85, 0.85), Color(0.85, 0.85, 0.85, 0.0))
	if piso.size() > 1:
		grass(piso, Color(0.72, 0.72, 0.78))
	# Massa de terra, mais escura conforme a profundidade.
	xs = breaks(topo, teto)
	for i in xs.size() - 1:
		var a := at(topo, xs[i])
		var b := at(topo, xs[i + 1])
		var end_a := at(teto, xs[i]).y
		var end_b := at(teto, xs[i + 1]).y
		for d in DEPTHS.size() - 1:
			var a0 := Vector2(a.x, minf(a.y + DEPTHS[d], end_a))
			var b0 := Vector2(b.x, minf(b.y + DEPTHS[d], end_b))
			var a1 := Vector2(a.x, minf(a.y + DEPTHS[d + 1], end_a))
			var b1 := Vector2(b.x, minf(b.y + DEPTHS[d + 1], end_b))
			if a1.y - a0.y < 0.5 and b1.y - b0.y < 0.5:
				continue
			if a1.y - a0.y < 0.5:
				a1.y = a0.y + 0.5
			if b1.y - b0.y < 0.5:
				b1.y = b0.y + 0.5
			quad(a0, b0, b1, a1, SHADE.lerp(Color.WHITE, LIGHT[d]), SHADE.lerp(Color.WHITE, LIGHT[d + 1]))
	# Contorno do teto e das paredes das pontas.
	var dark := Color(0.09, 0.06, 0.11, 0.55)
	var clear := Color(0.09, 0.06, 0.11, 0.0)
	for side in [1.0, -1.0]:
		var top := topo[0] if side > 0.0 else topo[topo.size() - 1]
		var low := teto[0] if side > 0.0 else teto[teto.size() - 1]
		var inside := Vector2(minf(34.0, (low.y - top.y)) * side, 0.0)
		draw_polygon(PackedVector2Array([top, low, low + inside, top + inside]), PackedColorArray([dark, dark, clear, clear]))
		draw_line(top, low, OUTLINE, 4.0)
	draw_polyline(teto, OUTLINE, 5.0)
	grass(topo, Color.WHITE)
	if tabuas > 0.0:
		for tri in ramp_triangles():
			plank(tri[0], tri[1])

func plank(a: Vector2, b: Vector2) -> void:
	var along := (b - a).normalized()
	var down := Vector2(-along.y, along.x) * 12.0
	draw_colored_polygon(PackedVector2Array([a, b, b + down, a + down]), Color("8a5a2e"))
	draw_line(a + down * 0.25, b + down * 0.25, Color("b98046"), 4.0)
	var steps := int(a.distance_to(b) / 22.0)
	for i in range(1, steps):
		var p := a.lerp(b, float(i) / steps)
		draw_line(p, p + down, Color("5a3719"), 3.0)
	draw_polyline(PackedVector2Array([a, b, b + down, a + down, a]), OUTLINE, 3.0)
