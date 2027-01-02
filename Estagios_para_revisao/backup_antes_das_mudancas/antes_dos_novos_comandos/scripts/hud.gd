extends CanvasLayer

const NAMES := ["Jack Russell", "Mastim", "Shih Tzu"]
const COLORS := [Color("4aa3ff"), Color("ff6257"), Color("56cf6b")]
const Pelagens := preload("res://scripts/pelagens.gd")
const Tela := preload("res://scripts/tela.gd")
const Controle := preload("res://scripts/controle.gd")
const DebugMenu := preload("res://scripts/debug_menu.gd")

var cards: Array[PanelContainer] = []
var bars: Array[ProgressBar] = []
var score_label: Label
var score_panel: PanelContainer
## Linha menor do placar: quantas memorias desta fase ja foram achadas.
var phase_label: Label
var shown_total: int = -1
var end_panel: Control
var end_title: Label
var end_text: Label
var hint_label: Label
var meeting_label: Label
var titles: Array[Label] = []
var faces: Array[TextureRect] = []
var slot_label: Label
var notice_tween: Tween
var title_card: VBoxContainer

func box(bg: Color, border: Color, width: int = 2, radius: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 8.0
	s.content_margin_right = 10.0
	s.content_margin_top = 5.0
	s.content_margin_bottom = 5.0
	return s

func text(size: int, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color("1a1016"))
	l.add_theme_constant_override("outline_size", 5)
	return l

func _ready() -> void:
	var row := HBoxContainer.new()
	row.position = Vector2(16, 14)
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	for i in 3:
		var card := PanelContainer.new()
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		var face := TextureRect.new()
		face.texture = Pelagens.portrait(i)
		face.custom_minimum_size = Vector2(48, 48)
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		line.add_child(face)
		var column := VBoxContainer.new()
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		var title := text(15)
		title.text = NAMES[i]
		column.add_child(title)
		titles.append(title)
		faces.append(face)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(112, 13)
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.step = 0.001
		bar.value = 1.0
		var back := box(Color("2a1c22"), Color("1a1016"), 2, 5)
		var fill := box(COLORS[i], COLORS[i].lightened(0.35), 0, 4)
		fill.border_width_top = 3
		bar.add_theme_stylebox_override("background", back)
		bar.add_theme_stylebox_override("fill", fill)
		column.add_child(bar)
		line.add_child(column)
		card.add_child(line)
		row.add_child(card)
		cards.append(card)
		bars.append(bar)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", box(Color(0.24, 0.13, 0.09, 0.88), Color("c98d52")))
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.offset_right = -16.0
	panel.offset_left = -16.0
	panel.offset_top = 14.0
	var score_row := HBoxContainer.new()
	var coin := TextureRect.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = load("res://assets/fase1/lembrancas.png")
	atlas.region = Rect2(0, 0, 28, 28)
	coin.texture = atlas
	coin.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	score_row.add_child(coin)
	var score_lines := VBoxContainer.new()
	score_lines.add_theme_constant_override("separation", -4)
	score_label = text(22, Color("ffe07a"))
	score_lines.add_child(score_label)
	phase_label = text(14, Color(1, 1, 1, 0.9))
	score_lines.add_child(phase_label)
	score_row.add_child(score_lines)
	panel.add_child(score_row)
	add_child(panel)
	score_panel = panel

	slot_label = text(15, Color("ffe07a"))
	slot_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	slot_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	slot_label.offset_right = -20.0
	slot_label.offset_left = -20.0
	slot_label.offset_top = 80.0
	add_child(slot_label)

	hint_label = text(14, Color(1, 1, 1, 0.9))
	hint_label.text = "Setas andar    Espaço pular    X latir e trocar    C latir    1 2 3 escolher cão    R reiniciar    Esc menu"
	hint_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint_label.offset_top = -30.0
	hint_label.offset_bottom = -8.0
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(hint_label)

	meeting_label = text(26, Color("ffe07a"))
	meeting_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	meeting_label.offset_top = 96.0
	meeting_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meeting_label.modulate.a = 0.0
	add_child(meeting_label)

	make_phase_badge()
	DebugMenu.attach(get_parent())
	Controle.ensure()
	Tela.ensure()
	Controle.watch(hint_label)
	Controle.watch(meeting_label)

	end_panel = ColorRect.new()
	(end_panel as ColorRect).color = Color(0.05, 0.04, 0.1, 0.6)
	end_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := PanelContainer.new()
	var style := box(Color("5a2f1a"), Color("f0c84a"), 5, 14)
	style.set_content_margin_all(34)
	frame.add_theme_stylebox_override("panel", style)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 14)
	end_title = text(42, Color("ffe07a"))
	end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_text = text(20)
	end_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(end_title)
	list.add_child(end_text)
	Controle.watch(end_text)
	frame.add_child(list)
	center.add_child(frame)
	end_panel.add_child(center)
	end_panel.visible = false
	add_child(end_panel)

## total_memories: o placar do jogo inteiro; collected e total: so desta fase.
func update_state(characters: Array, active: int, total_memories: int, collected: int, total: int, in_group: Array) -> void:
	for i in cards.size():
		# Quem ainda nao foi encontrado aparece como silhueta.
		titles[i].text = "%d  %s" % [i + 1, NAMES[i] if in_group[i] else "???"]
		faces[i].self_modulate = Color.WHITE if in_group[i] else Color(0.05, 0.04, 0.08)
		var on := i == active
		cards[i].add_theme_stylebox_override("panel", box(Color(0.35, 0.19, 0.11, 0.95) if on else Color(0.16, 0.12, 0.15, 0.72), Color("f0c84a") if on else Color("5a4648"), 3 if on else 2))
		cards[i].modulate = Color.WHITE if on else Color(0.86, 0.86, 0.9, 0.92)
		bars[i].value = lerpf(bars[i].value, clampf(characters[i].health / characters[i].max_health, 0.0, 1.0), 0.2)
	score_label.text = "Memórias  %d" % total_memories
	phase_label.text = "Nesta fase  %d de %d" % [collected, total]
	if shown_total >= 0 and total_memories > shown_total:
		# O placar brilha a cada memoria nova.
		score_label.modulate = Color(1.8, 1.8, 1.8)
		create_tween().tween_property(score_label, "modulate", Color.WHITE, 0.35)
	shown_total = total_memories

## Numero da fase sempre a vista, no alto. Vem do nome da cena (level_07.tscn = 7).
func make_phase_badge() -> void:
	var number := get_parent().scene_file_path.get_file().trim_prefix("level_").trim_suffix(".tscn")
	if not number.is_valid_int():
		return
	var badge := PanelContainer.new()
	badge.name = "NumeroDaFase"
	badge.add_theme_stylebox_override("panel", box(Color(0.24, 0.13, 0.09, 0.88), Color("f0c84a"), 3))
	badge.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	badge.grow_horizontal = Control.GROW_DIRECTION_BOTH
	badge.offset_top = 14.0
	badge.offset_left = 80.0
	badge.offset_right = 80.0
	var l := text(22, Color("ffe07a"))
	l.text = "Fase %d" % number.to_int()
	badge.add_child(l)
	add_child(badge)

## Abertura das fases novas: numero grande e nome.
func show_title(big: String, small: String) -> void:
	title_card = VBoxContainer.new()
	title_card.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title_card.offset_top = 170.0
	for part in [[big, 74, Color("ffe07a")], [small, 32, Color.WHITE]]:
		var l := text(part[1], part[2])
		l.text = part[0]
		l.add_theme_constant_override("outline_size", 16)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_card.add_child(l)
	title_card.modulate.a = 0.0
	add_child(title_card)
	var tw := create_tween()
	tw.tween_property(title_card, "modulate:a", 1.0, 0.4)
	tw.tween_interval(1.9)
	tw.tween_property(title_card, "modulate:a", 0.0, 0.6)
	tw.tween_callback(title_card.queue_free)

func show_meeting(i: int) -> void:
	show_notice("%s entrou no grupo! Aperte X ou %d para trocar" % [NAMES[i], i + 1])

func show_notice(message: String, seconds: float = 2.6) -> void:
	meeting_label.text = message
	if notice_tween:
		notice_tween.kill()
	notice_tween = create_tween()
	notice_tween.tween_property(meeting_label, "modulate:a", 1.0, 0.25)
	notice_tween.tween_interval(seconds)
	notice_tween.tween_property(meeting_label, "modulate:a", 0.0, 0.5)

## Mostra o jogo aberto e o progresso ja gravado nele.
func show_slot(slot: int, percent: int) -> void:
	slot_label.text = "Jogo %d   ·   %d%%" % [slot, percent]

func show_end(total_memories: int, collected: int, total: int) -> void:
	var extra := "Você achou todas as memórias desta fase!" if collected >= total else "Memórias nesta fase: %d de %d" % [collected, total]
	show_end_message("Fase concluída!", "%s\nTotal de memórias: %d\n\nEnter: ir para a fase 2     R: jogar de novo     Esc: menu" % [extra, total_memories])

func show_end_message(title: String, body: String) -> void:
	end_title.text = title
	end_text.text = body
	end_panel.visible = true
	end_panel.modulate.a = 0.0
	create_tween().tween_property(end_panel, "modulate:a", 1.0, 0.5)
