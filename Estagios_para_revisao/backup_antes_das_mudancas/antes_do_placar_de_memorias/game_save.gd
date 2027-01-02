extends RefCounted
## Opcoes e jogos salvos, em arquivos JSON na pasta de dados do usuario.

const SLOTS := 6
const PHASES := 20
const OPTIONS_FILE := "user://opcoes.json"
# Peso de cada parte no progresso; a soma da 100.
const W_ITEMS := 40.0
const W_MEETING := 10.0
const W_STONE := 10.0
const W_FINISH := 30.0

## Jogo aberto agora (1 a 6). 0 = fase aberta direto, sem gravar nada.
static var slot: int = 0
static var data: Dictionary = {}
static var _options: Dictionary = {}
static var _options_loaded: bool = false

static func options() -> Dictionary:
	if not _options_loaded:
		_options = read_file(OPTIONS_FILE)
		_options_loaded = true
	return _options

static func set_option(key: String, value: Variant) -> void:
	options()[key] = value
	write_file(OPTIONS_FILE, _options)

static func slot_file(i: int) -> String:
	return "user://jogo_%d.json" % i

static func slot_exists(i: int) -> bool:
	return FileAccess.file_exists(slot_file(i)) or FileAccess.file_exists(slot_file(i) + ".bak")

## Vazio se o jogo nao existe ou se o arquivo nao pode ser lido.
static func read_slot(i: int) -> Dictionary:
	return read_file(slot_file(i))

static func create_slot(i: int) -> bool:
	slot = i
	data = {
		"versao": 1, "fase": 1, "tempo": 0.0, "itens": [], "total_itens": 0,
		"encontros": [true, false, false], "pedra": false, "concluida": false,
		"recorde": 0, "estado": null,
	}
	return save_slot()

static func open_slot(i: int) -> bool:
	var found := read_slot(i)
	if found.is_empty():
		return false
	slot = i
	data = found
	return true

static func close_slot() -> void:
	slot = 0
	data = {}

static func save_slot() -> bool:
	if slot == 0:
		return false
	data["salvo_em"] = Time.get_datetime_string_from_system(false, true)
	return write_file(slot_file(slot), data)

static func delete_slot(i: int) -> void:
	for path in [slot_file(i), slot_file(i) + ".bak", slot_file(i) + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

## Fase em que o jogo abre: a que esta em andamento ou, terminada a 1, a primeira que falta concluir.
static func current_phase(d: Dictionary) -> int:
	var saved := int(d.get("fase", 1))
	if saved >= 2 and saved <= PHASES:
		return saved
	if d.get("concluida", false) and d.get("estado") == null:
		for n in range(2, PHASES + 1):
			if not phase_finished(d, n):
				return n
	return 1

static func phase_finished(d: Dictionary, n: int) -> bool:
	if n == 1:
		return d.get("concluida", false)
	if n == 2:
		return d.get("fase2") is Dictionary and d["fase2"].get("concluida", false)
	return d.get("fases_concluidas") is Dictionary and d["fases_concluidas"].get(str(n), false)

## Marca a fase e deixa o jogo pronto para abrir na seguinte (depois da ultima, na 1).
static func finish_phase(n: int) -> void:
	if n >= 3:
		if not data.get("fases_concluidas") is Dictionary:
			data["fases_concluidas"] = {}
		data["fases_concluidas"][str(n)] = true
	data["fase"] = n + 1 if n < PHASES else 1

static func phase_scene(n: int) -> String:
	return "res://scenes/level_%02d.tscn" % n

static func progress(d: Dictionary) -> int:
	var total := float(d.get("total_itens", 0))
	var value := 0.0
	if total > 0.0:
		value += W_ITEMS * minf(1.0, (d.get("itens", []) as Array).size() / total)
	var met: Array = d.get("encontros", [])
	for i in range(1, met.size()):
		if met[i]:
			value += W_MEETING
	if d.get("pedra", false):
		value += W_STONE
	if d.get("concluida", false):
		value += W_FINISH
	return int(floorf(value + 0.001))

static func read_file(path: String) -> Dictionary:
	# O .bak cobre uma gravacao interrompida (queda de energia, por exemplo).
	for candidate in [path, path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(candidate)) == OK and json.data is Dictionary:
			return json.data
	return {}

static func write_file(path: String, content: Dictionary) -> bool:
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_warning("Nao foi possivel gravar %s" % path)
		return false
	file.store_string(JSON.stringify(content, "\t"))
	file.close()
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path + ".bak"):
			DirAccess.remove_absolute(path + ".bak")
		DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(tmp, path) == OK
