extends Node
## Ajustes de cada noche y progreso del jugador.
## Cada nivel tiene su propio diccionario: lo que cambia en una noche no toca a la otra.
## Los números del nivel 1 salen de Config (siguen siendo los de siempre).
## Autoload: "Niveles". La escena de cada nivel llama a seleccionar(n) al entrar.

const ARCHIVO := "user://progreso.cfg"
const MENU := "res://scenes/ui/menu_niveles.tscn"

const PACIENCIA_EXTRA_DOBLE := 15.0

# Cada dificultad ajusta los tiempos y la intensidad de la noche. NORMAL es el juego tal como estaba.
#  plazo: multiplica los segundos que espera cada cliente
#  llegada: multiplica el espacio entre clientes (y la duración de la noche, para que cuadre)
#  margen_quemado: multiplica el tiempo entre "a punto" y "quemado"
#  racha: aciertos seguidos para recuperar una vida
#  oscuridad: cuánto se apaga la luz al fallar
#  ac_espera: multiplica el tiempo entre apariciones del acechador (menos = más seguido)
#  ac_mirada: segundos de mirada fija para perder contra el acechador
#  luces: multiplica cuándo empiezan a romperse las luces del pasillo (menos = antes)
#  platos: platos limpios de reserva en la noche 2
const DIFICULTADES := [
	{"nombre": "FÁCIL", "desc": "Clientes pacientes\ny más tiempo para todo", "plazo": 1.3, "llegada": 1.2,
		"margen_quemado": 1.5, "racha": 3, "oscuridad": 0.7, "ac_espera": 1.6, "ac_mirada": 26.0, "luces": 1.3, "platos": 3},
	{"nombre": "NORMAL", "desc": "La noche como\nfue pensada", "plazo": 1.0, "llegada": 1.0,
		"margen_quemado": 1.0, "racha": 4, "oscuridad": 1.0, "ac_espera": 1.0, "ac_mirada": 20.0, "luces": 1.0, "platos": 2},
	{"nombre": "DIFÍCIL", "desc": "Menos paciencia,\nmás oscuridad", "plazo": 0.8, "llegada": 0.85,
		"margen_quemado": 0.8, "racha": 5, "oscuridad": 1.15, "ac_espera": 0.7, "ac_mirada": 17.0, "luces": 0.8, "platos": 2},
	{"nombre": "NIGHTMARE", "desc": "Sin piedad.\nTodo pasa más rápido", "plazo": 0.65, "llegada": 0.72,
		"margen_quemado": 0.6, "racha": 7, "oscuridad": 1.3, "ac_espera": 0.45, "ac_mirada": 14.0, "luces": 0.6, "platos": 1},
]

var nivel := 1                      # noche que se está jugando
var dificultad := 1                 # 0 fácil, 1 normal, 2 difícil, 3 nightmare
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
func dif() -> Dictionary:
	return DIFICULTADES[clampi(dificultad, 0, DIFICULTADES.size() - 1)]


func nombre_dificultad() -> String:
	return dif().nombre


func llegadas() -> Array:
	var f: float = dif().llegada
	var res: Array = []
	for t in datos().llegadas:
		res.append(float(t) * f)
	return res

func pedidos() -> Array:
	return datos().pedidos

func turno_segundos() -> float:
	# La noche se estira o se acorta con el ritmo de los clientes (y con su paciencia, para que el último alcance a irse).
	return datos().turno_segundos * maxf(float(dif().llegada), float(dif().plazo))

func intro_segundos() -> float:
	return datos().intro_segundos

func plazo_primeros() -> float:
	return datos().plazo_primeros * float(dif().plazo)

func plazo_resto() -> float:
	return datos().plazo_resto * float(dif().plazo)

func clientes_plazo_largo() -> int:
	return datos().clientes_plazo_largo


# Segundos extra de paciencia para un cliente que pide dos o más ingredientes.
func paciencia_extra_doble() -> float:
	return float(datos().get("paciencia_extra_doble", PACIENCIA_EXTRA_DOBLE)) * float(dif().plazo)


# Plazo total del cliente: el de su turno de llegada más la paciencia extra si pidió varias cosas.
func plazo_para(indice: int) -> float:
	var base := plazo_primeros() if indice < clientes_plazo_largo() else plazo_resto()
	var lista: Array = pedidos()[indice]
	if lista.size() >= 2:
		base += paciencia_extra_doble()
	return base

func quemado_segundos() -> float:
	return Config.COCCION_SEGUNDOS + (Config.QUEMADO_SEGUNDOS - Config.COCCION_SEGUNDOS) * float(dif().margen_quemado)


func racha_para_recuperar() -> int:
	return int(dif().racha)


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
	cfg.set_value("progreso", "dificultad", dificultad)
	cfg.save(ARCHIVO)


func cargar() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(ARCHIVO) != OK:
		return
	for n in _niveles:
		completados[n] = bool(cfg.get_value("progreso", "nivel_%d" % n, false))
	dificultad = clampi(int(cfg.get_value("progreso", "dificultad", 1)), 0, DIFICULTADES.size() - 1)
