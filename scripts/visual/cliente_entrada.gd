extends Node
## El cliente sale caminando de la oscuridad del pasillo hasta la mesa.

const DISTANCIA := 9.0     # m que recorre desde el fondo oscuro
const DURACION := 3.0      # s

@onready var cliente := get_parent() as ClienteView
@onready var modelo: Node3D = cliente.get_node("Modelo")
@onready var colision := cliente.get_node_or_null("Colision") as CollisionObject3D

var _tween: Tween
var _capa_colision := 0
var _giro_frente := 0.0

func _ready() -> void:
	_giro_frente = modelo.rotation.y
	if colision != null:
		_capa_colision = colision.collision_layer

	Events.cliente_llego.connect(_on_llego)
	Events.cliente_empieza_salida.connect(_on_salida)
	Events.intento_iniciado.connect(_cancelar_movimiento)
	Events.entradas_bloqueadas.connect(_on_bloqueo)


func _on_llego(i: int, ingredientes: Array, pos: int) -> void:
	if pos != cliente.posicion:
		return

	_cancelar_movimiento()
	modelo.rotation.y = _giro_frente
	modelo.position.z = -DISTANCIA

	_tween = create_tween()
	_tween.tween_property(
		modelo, "position:z", 0.0, DURACION
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(_avisar_llegada.bind(i, ingredientes, pos))


func _avisar_llegada(i: int, ingredientes: Array, pos: int) -> void:
	_tween = null
	if cliente.indice == i and cliente.is_visible_in_tree():
		Events.cliente_en_mesa.emit(i, ingredientes, pos)


func _on_salida(i: int, pos: int) -> void:
	if pos != cliente.posicion or i != cliente.indice:
		return

	_cancelar_movimiento()
	if colision != null:
		colision.collision_layer = 0

	var distancia_restante := absf(modelo.position.z + DISTANCIA)
	var duracion := DURACION * clampf(distancia_restante / DISTANCIA, 0.0, 1.0)

	_tween = create_tween()

	# Se da la vuelta para mirar hacia el fondo del pasillo.
	_tween.tween_property(
		modelo, "rotation:y", _giro_frente + PI, 0.25
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# Recorre el mismo camino de entrada en sentido inverso.
	_tween.tween_property(
		modelo, "position:z", -DISTANCIA, duracion
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	_tween.tween_callback(_avisar_salida.bind(i, pos))


func _avisar_salida(i: int, pos: int) -> void:
	_tween = null
	if cliente.indice == i:
		Events.cliente_termina_salida.emit(i, pos)


func _cancelar_movimiento() -> void:
	if _tween:
		_tween.kill()
		_tween = null
	if colision != null:
		colision.collision_layer = _capa_colision


func _on_bloqueo(valor: bool) -> void:
	if valor:
		_cancelar_movimiento()
