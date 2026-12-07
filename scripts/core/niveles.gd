extends Node
## Ajustes de cada noche y progreso del jugador.
## Cada nivel tiene su propio diccionario: lo que cambia en una noche no toca a la otra.
## Los números del nivel 1 salen de Config (siguen siendo los de siempre).
## Autoload: "Niveles". La escena de cada nivel llama a seleccionar(n) al entrar.

const ARCHIVO := "user://progreso.cfg"
const MENU := "res://scenes/ui/menu_niveles.tscn"

const PACIENCIA_EXTRA_DOBLE := 15.0

var nivel := 1                      # noche que se está jugando
var completados: Dictionary = {}    # nivel -> true cuando se ganó esa noche
var derrota_por_acechador := false  # el mini espanto del nivel 2 causó la derrota

var _niveles: Dictionary = {}


func _ready() -> void:
	_niveles = {
		1: {
			"nombre": "NOCHE 1",
			"subtitulo": "La primera guardia",
			"escena": "res://scenes/main.tscn",
			"intro_segundos": Config.INTRO_SEGUNDOS,
			"turno_segundos": Config.TURNO_SEGUNDOS,
			"llegadas": Config.LLEGADAS,
			"pedidos": Config.PEDIDOS,
			"plazo_primeros": Config.PLAZO_PRIMEROS,
			"plazo_resto": Config.PLAZO_RESTO,
			"clientes_plazo_largo": Config.CLIENTES_CON_PLAZO_LARGO,
			"recetas": {},
		},
		2: {
			"nombre": "NOCHE 2",
			"subtitulo": "Algo se mueve en la cocina",
			"escena": "res://scenes/nivel2/nivel2.tscn",
			"intro_segundos": Config.INTRO_SEGUNDOS,
			"turno_segundos": 360.0,
			# Un poco más de aire entre clientes que en la noche 1 (25 s en vez de 20 s).
			"llegadas": [0, 40, 80, 110, 135, 160, 185, 210, 235, 260, 285, 305],
			"pedidos": [
				["tomate"], ["hongo"], ["pimiento"],
				["tomate", "papa"], ["hongo", "cebolla"], ["pimiento", "zanahoria"],
				["tomate", "hongo"], ["papa", "pimiento"], ["tomate", "cebolla"],
				["hongo", "papa"], ["pimiento", "cebolla"], ["tomate", "pimiento"],
			],
			"plazo_primeros": 60.0,
			"plazo_resto": 40.0,
			"clientes_plazo_largo": 3,
			# Platillo que se muestra para cada combinación (ingredientes ordenados y unidos con "+").
			"recetas": {
				"tomate": ["tomato-slice", 0.9],
				"hongo": ["mushroom-half", 0.9],
				"pimiento": ["paprika-slice", 0.9],
				"papa+tomate": ["tajine", 0.40],
				"cebolla+hongo": ["pot-stew", 0.36],
				"pimiento+zanahoria": ["skewer-vegetables", 0.40],
				"hongo+tomate": ["pizza", 0.40],
				"papa+pimiento": ["pan-stew", 0.40],
				"cebolla+tomate": ["bowl-broth", 0.50],
				"hongo+papa": ["pie", 0.40],
				"cebolla+pimiento": ["taco", 0.45],
				"pimiento+tomate": ["sub", 0.45],
			},
		},
	}
	cargar()
	Events.amanecer_iniciado.connect(_on_amanecer)


func seleccionar(n: int) -> void:
	nivel = n if _niveles.has(n) else 1
	derrota_por_acechador = false


func datos(n: int = -1) -> Dictionary:
	return _niveles[nivel if n < 0 else n]


func cantidad() -> int:
	return _niveles.size()


# --- Accesos usados por el núcleo (siempre del nivel actual) ---
func llegadas() -> Array:
	return datos().llegadas

func pedidos() -> Array:
	return datos().pedidos

func turno_segundos() -> float:
	return datos().turno_segundos

func intro_segundos() -> float:
	return datos().intro_segundos

func plazo_primeros() -> float:
	return datos().plazo_primeros

func plazo_resto() -> float:
	return datos().plazo_resto

func clientes_plazo_largo() -> int:
	return datos().clientes_plazo_largo


# Segundos extra de paciencia para un cliente que pide dos o más ingredientes.
func paciencia_extra_doble() -> float:
	return datos().get("paciencia_extra_doble", PACIENCIA_EXTRA_DOBLE)


# Plazo total del cliente: el de su turno de llegada más la paciencia extra si pidió varias cosas.
func plazo_para(indice: int) -> float:
	var base := plazo_primeros() if indice < clientes_plazo_largo() else plazo_resto()
	var lista: Array = pedidos()[indice]
	if lista.size() >= 2:
		base += paciencia_extra_doble()
	return base

func receta(clave: String) -> Array:
	return datos().recetas.get(clave, [])


# --- Progreso ---
func desbloqueado(n: int) -> bool:
	return n <= 1 or completados.get(n - 1, false)


func ir_a(n: int) -> void:
	if not desbloqueado(n):
		return
	seleccionar(n)
	get_tree().paused = false
	get_tree().change_scene_to_file(datos(n).escena)


func ir_al_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU)


func _on_amanecer() -> void:
	completados[nivel] = true
	guardar()


func guardar() -> void:
	var cfg := ConfigFile.new()
	for n in _niveles:
		cfg.set_value("progreso", "nivel_%d" % n, completados.get(n, false))
	cfg.save(ARCHIVO)


func cargar() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(ARCHIVO) != OK:
		return
	for n in _niveles:
		completados[n] = bool(cfg.get_value("progreso", "nivel_%d" % n, false))
