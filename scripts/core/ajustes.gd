extends Node
## Ajustes de audio del jugador (autoload "Ajustes").
## Crea dos buses (Ambiente y Efectos) y manda cada reproductor al que le toca,
## así el volumen se controla por grupos sin tocar las escenas de cada sonido.

const ARCHIVO := "user://ajustes.cfg"
const BUS_AMBIENTE := "Ambiente"
const BUS_EFECTOS := "Efectos"
const NOMBRES_AMBIENTE := ["ambiente", "ansiedad", "musica", "música", "viento", "fondo"]

# Volumen de 0 a 1 de cada grupo.
var volumen := {"Master": 1.0, BUS_AMBIENTE: 1.0, BUS_EFECTOS: 1.0}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_crear_bus(BUS_AMBIENTE)
	_crear_bus(BUS_EFECTOS)
	cargar()
	for b in volumen:
		_aplicar(b)
	get_tree().node_added.connect(_on_nodo)


func _crear_bus(nombre: String) -> void:
	if AudioServer.get_bus_index(nombre) != -1:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, nombre)
	AudioServer.set_bus_send(i, "Master")


func _on_nodo(n: Node) -> void:
	# Solo se reasignan los reproductores que siguen en el bus por defecto.
	if n is AudioStreamPlayer or n is AudioStreamPlayer3D:
		if n.bus != &"Master":
			return
		var nombre := String(n.name).to_lower()
		n.bus = BUS_AMBIENTE if _es_ambiente(nombre) else BUS_EFECTOS


func _es_ambiente(nombre: String) -> bool:
	for clave in NOMBRES_AMBIENTE:
		if clave in nombre:
			return true
	return false


func poner(bus: String, valor: float) -> void:
	volumen[bus] = clampf(valor, 0.0, 1.0)
	_aplicar(bus)
	guardar()


func obtener(bus: String) -> float:
	return volumen.get(bus, 1.0)


func _aplicar(bus: String) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i == -1:
		return
	var v: float = volumen[bus]
	AudioServer.set_bus_mute(i, v <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))


func guardar() -> void:
	var cfg := ConfigFile.new()
	for b in volumen:
		cfg.set_value("audio", b, volumen[b])
	cfg.save(ARCHIVO)


func cargar() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(ARCHIVO) != OK:
		return
	for b in volumen:
		volumen[b] = clampf(float(cfg.get_value("audio", b, 1.0)), 0.0, 1.0)
