extends Node3D
## Mesa de la noche 2. Gestiona los platos: cada entrega gasta un plato limpio,
## el cliente que se va deja el plato sucio y hay que lavarlo en el fregadero.

const PLATOS_RESERVA := 2        # platos limpios extra además del que está en uso
const MAX_VISIBLES := 5
const ESPERA_PLATO_NUEVO := 0.9
const Z_SUCIO := -0.2
const POS_PILA := Vector3(2.05, 0.9, 0.5)
const LOZA: PackedScene = preload("res://assets/modelos/Cooking Assets/GLB/Plates/plate_001.glb")

var limpios := PLATOS_RESERVA     # platos listos en la pila
var _servidos := {}                # indice de cliente -> true si recibió un plato
var _pila: Node3D
var _plato_en_uso_listo := true

@onready var plato: Plato = $Plato as Plato
@onready var fregadero: Fregadero = $Fregadero as Fregadero


func _ready() -> void:
	_pila = Node3D.new()
	_pila.name = "PilaLimpios"
	_pila.position = POS_PILA
	add_child(_pila)
	Events.entrega_intentada.connect(_on_entrega)
	Events.pedido_entregado.connect(_on_entregado)
	Events.cliente_empieza_salida.connect(_on_cliente_sale)
	Events.plato_lavado.connect(_on_plato_lavado)
	Events.intento_iniciado.connect(_reiniciar)
	_actualizar_pila()


func total_limpios() -> int:
	return limpios + (1 if plato.disponible else 0)


func _on_entrega(_indice: int, _ingredientes: Array) -> void:
	# El plato se va con el cliente. Hasta que haya otro limpio, la mesa queda sin plato.
	plato.disponible = false
	get_tree().create_timer(ESPERA_PLATO_NUEVO).timeout.connect(_sacar_plato_nuevo)


func _sacar_plato_nuevo() -> void:
	if plato.disponible:
		return
	if limpios > 0:
		limpios -= 1
		plato.disponible = true
		_actualizar_pila()


func _on_entregado(indice: int, _correcto: bool) -> void:
	_servidos[indice] = true


func _on_cliente_sale(indice: int, posicion: int) -> void:
	if not _servidos.has(indice):
		return
	_servidos.erase(indice)
	_dejar_plato_sucio(posicion)


func _dejar_plato_sucio(posicion: int) -> void:
	var cliente := _cliente_en(posicion)
	var x := cliente.global_position.x - global_position.x if cliente != null else 0.0
	var apilados := 0
	for p in get_tree().get_nodes_in_group("plato_sucio"):
		if absf((p as Node3D).position.x - x) < 0.15 and p.get_parent() == self:
			apilados += 1
	var sucio := PlatoSucio.new()
	sucio.name = "PlatoSucio"
	sucio.posicion_mesa = Vector3(x, 0.9 + apilados * 0.025, Z_SUCIO)
	add_child(sucio)
	sucio.position = sucio.posicion_mesa
	sucio.poner_limpieza(0.0)


func _cliente_en(posicion: int) -> Node3D:
	for c in get_tree().get_nodes_in_group("cliente"):
		if c is ClienteView and (c as ClienteView).posicion == posicion:
			return c as Node3D
	return null


func _on_plato_lavado() -> void:
	if not plato.disponible:
		plato.disponible = true
	else:
		limpios += 1
	_actualizar_pila()
	Events.platos_limpios_cambio.emit(total_limpios())


func _actualizar_pila() -> void:
	for h in _pila.get_children():
		h.queue_free()
	for i in mini(limpios, MAX_VISIBLES):
		var loza := LOZA.instantiate() as Node3D
		loza.scale = Vector3.ONE * 0.05
		loza.position.y = i * 0.022
		_pila.add_child(loza)
	Events.platos_limpios_cambio.emit(total_limpios())


func _reiniciar() -> void:
	for p in get_tree().get_nodes_in_group("plato_sucio"):
		p.queue_free()
	_servidos.clear()
	limpios = PLATOS_RESERVA
	plato.disponible = true
	_actualizar_pila()
