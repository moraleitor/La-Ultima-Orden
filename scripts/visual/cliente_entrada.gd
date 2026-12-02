extends Node
## El cliente sale caminando de la oscuridad del pasillo hasta la mesa.

const DISTANCIA := 9.0     # m que recorre desde el fondo oscuro
const DURACION := 3.0      # s

@onready var modelo: Node3D = get_parent().get_node("Modelo")
var _tween: Tween


func _ready() -> void:
	Events.cliente_llego.connect(_on_llego)
	Events.intento_iniciado.connect(_cancelar_entrada)
	Events.entradas_bloqueadas.connect(_on_bloqueo)


func _on_llego(i: int, ingredientes: Array, pos: int) -> void:
	if pos != get_parent().posicion:
		return
	_cancelar_entrada()
	modelo.position.z = -DISTANCIA
	_tween = create_tween()
	_tween.tween_property(
		modelo, "position:z", 0.0, DURACION
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(_avisar_llegada.bind(i, ingredientes, pos))


func _avisar_llegada(i: int, ingredientes: Array, pos: int) -> void:
	var cliente := get_parent() as ClienteView
	_tween = null
	if cliente.indice == i and cliente.is_visible_in_tree():
		Events.cliente_en_mesa.emit(i, ingredientes, pos)


func _cancelar_entrada() -> void:
	if _tween:
		_tween.kill()
		_tween = null


func _on_bloqueo(valor: bool) -> void:
	if valor:
		_cancelar_entrada()
