extends AudioStreamPlayer

# La campana suena cuando el plato ya tiene comida


@export_category("Campana de emplatado")

# Saltar el silencio inicial del MP3.
@export_range(0.0, 2.0, 0.05)
var inicio_audio: float = 0.85


@onready var plato: Plato = get_parent() as Plato

@onready var selector_papel: SelectorPapel = (
	get_parent().get_parent().get_node_or_null(
		"SelectorPapel"
	) as SelectorPapel
)


var _contenido_anterior: String = ""
var _bloqueado: bool = false


func _ready() -> void:
	autoplay = false

	if plato == null:
		push_error(
			"[EMPLATADO] El audio debe ser hijo de Plato."
		)
		set_process(false)
		return

	if selector_papel == null:
		push_error(
			"[EMPLATADO] No se encontro SelectorPapel."
		)
		set_process(false)
		return

	if stream == null:
		push_warning(
			"[EMPLATADO] Falta asignar la campana."
		)

	Events.intento_iniciado.connect(_reiniciar)
	Events.apagon_iniciado.connect(_bloquear)
	Events.amanecer_iniciado.connect(_bloquear)

	print("[EMPLATADO] Campana preparada.")


func _process(_delta: float) -> void:
	if _bloqueado:
		return

	# Consultar los ingredientes que hay en el plato.
	var preparados: Array = plato.nombres().duplicate()

	# Ordenarlos para comparar las combinaciones.
	preparados.sort()

	var contenido_actual: String = str(preparados)

	# No volver a reproducir si el plato no cambio.
	if contenido_actual == _contenido_anterior:
		return

	_contenido_anterior = contenido_actual

	# Un plato vacio no produce sonido.
	if preparados.is_empty():
		return

	# Verificar si el plato completa algun pedido activo.
	if _coincide_con_pedido(preparados):
		_reproducir_campana()


func _coincide_con_pedido(preparados: Array) -> bool:
	# Buscar los clientes que tienen pedidos activos.
	for indice in selector_papel.ocupantes:

		# Ignorar posiciones sin cliente.
		if indice < 0:
			continue

		if indice >= Config.PEDIDOS.size():
			continue

		# Consultar la receta solicitada.
		var esperados: Array = (
			Config.PEDIDOS[indice].duplicate()
		)

		esperados.sort()

		# La cantidad y los ingredientes deben coincidir.
		if preparados == esperados:
			return true

	return false


func _reproducir_campana() -> void:
	if stream == null:
		return

	stop()
	play(inicio_audio)

	print(
		"[EMPLATADO] Pedido preparado. Campana reproducida."
	)


func _reiniciar() -> void:
	_bloqueado = false
	_contenido_anterior = ""

	stop()


func _bloquear() -> void:
	_bloqueado = true
	stop()
