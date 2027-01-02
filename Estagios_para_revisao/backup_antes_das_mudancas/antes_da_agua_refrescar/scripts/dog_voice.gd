extends Node2D
## Voz, passos e folego de um cachorro.

const Sound := preload("res://scripts/sound.gd")
const NAMES := {"character_1": "jack", "character_2": "mastim", "character_3": "shih"}
const STEP_DB := {"jack": -7.0, "mastim": -3.0, "shih": -8.0}
## Segundos entre um arfar e outro, descansado e exausto.
const PANT_PERIOD := {"jack": Vector2(0.36, 0.26), "mastim": Vector2(0.74, 0.52), "shih": Vector2(0.30, 0.21)}
## Quadros em que uma pata toca o chao em cada animacao.
const TROT := {"walk": [0, 8], "run": [0, 5], "push": [0, 4, 8, 12]}
const HEAVY := {"walk": [0, 4, 8, 12], "run": [0, 5], "push": [0, 4, 8, 12]}

## Quadros de uma respiracao completa nas animacoes de arfar parado.
const BREATH_FRAMES := 8

## O folego vai de 0 (descansado) a 1 (exausto).
const TIRED_AT := 0.8
const RESTED_AT := 0.45
## Quanto cada esforco cansa: "andar" e "empurrar" por segundo, "pular" por pulo.
## "limite" e ate onde so andar ou correr cansa; dai em diante, so pulando sem parar.
const EFFORT := {
	"jack": {"andar": 0.012, "pular": 0.03, "empurrar": 0.0, "limite": 0.4},
	"mastim": {"andar": 0.027, "pular": 0.0, "empurrar": 0.42, "limite": 1.0},
	"shih": {"andar": 0.012, "pular": 0.03, "empurrar": 0.0, "limite": 0.4},
}
## Segundos depois de um pulo em que correr ainda conta como esforco seguido.
const STREAK_SECONDS := 2.5
const RECOVERY := 0.09
const SLOW_RECOVERY := 0.03

var breed: String = "jack"
var fatigue: float = 0.0
var panting: bool = false
var streak: float = 0.0
var pant_timer: float = 0.0
var last_step: String = ""
var voice: AudioStreamPlayer2D
var breath: AudioStreamPlayer2D
var feet: AudioStreamPlayer2D

func setup(character_type: String) -> void:
	breed = NAMES.get(character_type, "jack")
	voice = Sound.make_player(self)
	breath = Sound.make_player(self)
	feet = Sound.make_player(self, 4)

func say(sound: String, db: float = 0.0) -> void:
	breath.stop()
	voice.stream = Sound.pick("%s_%s" % [sound, breed])
	voice.volume_db = db
	voice.pitch_scale = randf_range(0.96, 1.04)
	voice.play()

func bark() -> void:
	say("latido")

func hurt() -> void:
	say("grunhido", 1.0)

func jumped() -> void:
	fatigue = minf(1.0, fatigue + EFFORT[breed]["pular"])
	streak = STREAK_SECONDS
	step(-2.0)

func landed(fall_speed: float) -> void:
	step(clampf(remap(fall_speed, 420.0, 1080.0, 1.0, 5.0), 1.0, 5.0))

func step(extra_db: float = 0.0) -> void:
	feet.stream = Sound.pick("passo_" + breed)
	feet.volume_db = STEP_DB[breed] + extra_db
	feet.pitch_scale = randf_range(0.92, 1.08)
	feet.play()

func effort() -> float:
	return clampf(inverse_lerp(RESTED_AT, 1.0, fatigue), 0.0, 1.0)

func pant_period() -> float:
	var period: Vector2 = PANT_PERIOD[breed]
	return lerpf(period.x, period.y, effort())

## Ritmo da animacao parada para cada respiracao durar o mesmo que o som.
func pant_speed(fps: float) -> float:
	return BREATH_FRAMES / (fps * pant_period())

func pant() -> void:
	pant_timer = pant_period() * randf_range(0.94, 1.06)
	if voice.playing:
		return
	breath.stream = Sound.pick("arfar_" + breed)
	breath.volume_db = lerpf(-13.0, -3.0, effort())
	breath.pitch_scale = randf_range(0.95, 1.05)
	breath.play()

## Chamado a cada quadro de fisica com a situacao do cachorro.
func update(delta: float, anim: String, frame: int, grounded: bool, speed: float, running: bool, pushing: bool, alive: bool) -> void:
	var contacts: Dictionary = HEAVY if breed == "mastim" else TROT
	var gait := anim.trim_suffix("_pant")
	var now := "%s%d" % [gait, frame]
	var new_frame := now != last_step
	if grounded and new_frame and contacts.has(gait) and frame in contacts[gait]:
		step(2.0 if running else 0.0)
	last_step = now

	var cost: Dictionary = EFFORT[breed]
	streak = maxf(0.0, streak - delta)
	if not alive:
		fatigue = 0.0
	elif pushing:
		fatigue += cost["empurrar"] * delta
	elif grounded and speed > 25.0:
		if fatigue < cost["limite"] or streak > 0.0:
			fatigue += cost["andar"] * delta
		else:
			fatigue = maxf(cost["limite"], fatigue - SLOW_RECOVERY * delta)
	elif grounded:
		fatigue -= RECOVERY * delta
	fatigue = clampf(fatigue, 0.0, 1.0)
	if fatigue >= TIRED_AT:
		panting = true
	elif fatigue <= RESTED_AT:
		panting = false
	pant_timer -= delta
	if not panting:
		return
	if anim == "pant" or anim == "sit_pant":
		# Parado, o som sai junto com o movimento do peito e da lingua.
		if new_frame and frame % BREATH_FRAMES == 0:
			pant()
	elif pant_timer <= 0.0:
		pant()
