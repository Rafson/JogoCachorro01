extends "res://scripts/menu_panel.gd"
## Novo Jogo: seis espacos, cada um com o proprio progresso.

signal game_chosen

const HINT := "Setas escolhem     Enter: criar ou continuar     Delete: apagar jogo     Esc: voltar"
const CARD := Vector2(372, 284)

var selected: int = 0
var asking_delete: bool = false
var cards: Array[Panel] = []

func _ready() -> void:
	build_frame("Novo Jogo", HINT)
	for i in GameSave.SLOTS:
		var card := Panel.new()
		place(card, Rect2(Vector2(62 + (i % 3) * 392.0, 86 + floorf(i / 3.0) * 298.0), CARD))
		card.gui_input.connect(_on_card_input.bind(i))
		cards.append(card)
	# Comeca no ultimo jogo usado, se houver.
	var newest := ""
	for i in GameSave.SLOTS:
		var when := str(GameSave.read_slot(i + 1).get("salvo_em", ""))
		if when > newest:
			newest = when
			selected = i
	for i in GameSave.SLOTS:
		fill(i)

func centered(content: String, size_px: int, color: Color, y: float, card: Panel) -> void:
	var l := text(content, size_px, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place(l, Rect2(8, y, CARD.x - 16, size_px * 1.5), card)

func fill(i: int) -> void:
	var card := cards[i]
	for child in card.get_children():
		card.remove_child(child)
		child.queue_free()
	var on := i == selected
	card.add_theme_stylebox_override("panel", wood("painel", on))
	place(text("Jogo %d" % (i + 1), 24, Color("ffe07a")), Rect2(38, 10, 200, 34), card)

	if not GameSave.slot_exists(i + 1):
		centered("+", 74, GOLD if on else Color("b48a68"), 62, card)
		centered("Criar novo jogo", 22, Color.WHITE if on else Color("d8c0ab"), 184, card)
		return
	if on and asking_delete:
		centered("Apagar este jogo?", 25, Color("ff8574"), 84, card)
		centered("O progresso será perdido.", 17, Color.WHITE, 126, card)
		add_button("Apagar", Rect2(48, 186, 130, 46), card, Color(1.0, 0.45, 0.45), _delete_selected)
		add_button("Cancelar", Rect2(194, 186, 130, 46), card, Color.WHITE, _cancel_delete)
		return
	var d := GameSave.read_slot(i + 1)
	if d.is_empty():
		centered("Arquivo danificado", 23, Color("ff8574"), 96, card)
		centered("Delete apaga e libera o espaço", 16, Color.WHITE, 140, card)
	else:
		var done: int = GameSave.progress(d)
		var met: Array = d.get("encontros", [])
		for k in 3:
			var face := TextureRect.new()
			face.texture = Pelagens.portrait(k)
			face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			face.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if k >= met.size() or not met[k]:
				face.self_modulate = Color(0.05, 0.04, 0.08)
			place(face, Rect2(26 + k * 62, 56, 56, 56), card)
		var percent := text("%d%%" % done, 46, Color.WHITE)
		percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		place(percent, Rect2(204, 48, 140, 66), card)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.value = done
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_theme_stylebox_override("background", box(Color("2a1c22"), DARK, 2, 6, 0))
		bar.add_theme_stylebox_override("fill", box(Color("56cf6b") if done < 100 else GOLD, DARK, 2, 6, 0))
		place(bar, Rect2(26, 126, CARD.x - 52, 20), card)
		var phase: int = GameSave.current_phase(d)
		var status := "Fase 1 concluída" if d.get("concluida", false) else "Fase 1"
		if phase > 1:
			status = "Fase %d" % phase
		elif GameSave.phase_finished(d, GameSave.PHASES):
			status = "Todas concluídas"
		place(text("%s   ·   Itens %d/%d" % [status, (d.get("itens", []) as Array).size(), int(d.get("total_itens", 0))], 17), Rect2(28, 154, 330, 26), card)
		var secs := int(d.get("tempo", 0.0))
		place(text("Tempo %d:%02d:%02d" % [floori(secs / 3600.0), floori(secs / 60.0) % 60, secs % 60], 15, Color("d8c0ab")), Rect2(28, 182, 330, 24), card)
		place(text(when_text(str(d.get("salvo_em", ""))), 15, Color("d8c0ab")), Rect2(28, 204, 260, 24), card)
		if on:
			place(text("Enter: " + enter_text(d, phase), 16, GOLD), Rect2(40, 236, 200, 26), card)
	if on:
		add_button("Apagar", Rect2(248, 226, 92, 36), card, Color(1.0, 0.5, 0.5), _ask_delete, 14)

func enter_text(d: Dictionary, phase: int) -> String:
	if phase > 1:
		return "continuar" if int(d.get("fase", 1)) == phase else "ir para a fase %d" % phase
	return "jogar de novo" if d.get("estado") == null and d.get("concluida", false) else "continuar"

func when_text(iso: String) -> String:
	if iso.length() < 16:
		return ""
	return "Salvo em %s/%s/%s às %s" % [iso.substr(8, 2), iso.substr(5, 2), iso.substr(0, 4), iso.substr(11, 5)]

func add_button(caption: String, rect: Rect2, card: Panel, color: Color, action: Callable, size_px: int = 19) -> void:
	var b := Button.new()
	b.text = caption
	style_button(b, size_px, color)
	# Adiado: a acao refaz o cartao e apaga o proprio botao.
	b.pressed.connect(func(): action.call_deferred())
	place(b, rect, card)

func select(i: int) -> void:
	if i != selected:
		Sound.play_ui("menu_mover")
	var before := selected
	selected = i
	asking_delete = false
	fill(before)
	fill(selected)

func confirm() -> void:
	var i := selected + 1
	if not GameSave.slot_exists(i):
		if not GameSave.create_slot(i):
			GameSave.close_slot()
			hint.text = "Não foi possível gravar o jogo neste computador."
			return
	elif not GameSave.open_slot(i):
		return
	Sound.play_ui("menu_ok")
	game_chosen.emit()

func _ask_delete() -> void:
	if GameSave.slot_exists(selected + 1):
		Sound.play_ui("menu_mover")
		asking_delete = true
		hint.text = "Enter: apagar     Esc: cancelar"
		fill(selected)

func _cancel_delete() -> void:
	asking_delete = false
	hint.text = HINT
	fill(selected)

func _delete_selected() -> void:
	Sound.play_ui("menu_voltar")
	GameSave.delete_slot(selected + 1)
	_cancel_delete()

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed) or is_queued_for_deletion():
		return
	get_viewport().set_input_as_handled()
	var enter: bool = event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and not event.echo
	if asking_delete:
		if enter:
			_delete_selected()
		elif event.keycode == KEY_ESCAPE:
			_cancel_delete()
		return
	match event.keycode:
		KEY_LEFT, KEY_A:
			select(posmod(selected - 1, 6))
		KEY_RIGHT, KEY_D:
			select(posmod(selected + 1, 6))
		KEY_UP, KEY_W, KEY_DOWN, KEY_S:
			select(posmod(selected + 3, 6))
		KEY_DELETE:
			_ask_delete()
		KEY_ESCAPE:
			close()
		_:
			if enter:
				confirm()

func _on_card_input(event: InputEvent, i: int) -> void:
	if not is_left_click(event):
		return
	if i != selected:
		select.call_deferred(i)
	elif not asking_delete:
		confirm.call_deferred()
