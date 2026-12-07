class_name DragController
extends Node3D
## Gabriela - Interaccion de cocina y entrega de platos.
## Usa la mira central de la camara para detectar las estaciones.

const ALCANCE := 4.0
const DISTANCIA_MANO := 0.72

var arrastrando: Ingrediente = null
var origen: Node3D = null
var bloqueado := false
var tiempo_al_retirar := 0.0
var arrastrando_plato := false
var arrastrando_sucio: PlatoSucio = null   # nivel 2
var _origen_sucio := Vector3.ZERO

@onready var camara: Camera3D = get_viewport().get_camera_3d()
@onready var tabla: Tabla = get_parent().get_node("Tabla") as Tabla
@onready var hornilla: Hornilla = get_parent().get_node("Hornilla") as Hornilla
@onready var plato: Plato = get_parent().get_node("Plato") as Plato
@onready var fregadero: Fregadero = get_parent().get_node_or_null("Fregadero") as Fregadero
@onready var selector_papel: SelectorPapel = get_parent().get_node("SelectorPapel") as SelectorPapel
@onready var transform_original_plato: Transform3D = plato.transform


func _ready() -> void:
	Events.entradas_bloqueadas.connect(_cambiar_bloqueo)
	Events.intento_iniciado.connect(_reiniciar)
	Events.pedido_entregado.connect(_resultado_entrega)


func _physics_process(_delta: float) -> void:
	if bloqueado or camara == null:
		return

	if arrastrando != null and is_instance_valid(arrastrando):
		arrastrando.global_position = (
			camara.global_position
			- camara.global_transform.basis.z * DISTANCIA_MANO
			- camara.global_transform.basis.y * 0.15
		)

	# El plato permanece en su escena y solo cambia su posicion temporalmente.
	if arrastrando_plato:
		plato.global_position = (
			camara.global_position
			- camara.global_transform.basis.z * 0.85
			- camara.global_transform.basis.y * 0.15
		)

	# Nivel 2: el plato sucio también va frente a la cámara.
	if arrastrando_sucio != null and is_instance_valid(arrastrando_sucio):
		arrastrando_sucio.global_position = (
			camara.global_position
			- camara.global_transform.basis.z * 0.85
			- camara.global_transform.basis.y * 0.15
		)

	_actualizar_guia_fregadero()
	_atender_lavado(_delta)

	# Consultar un papel detiene solo las manipulaciones, no los relojes.
	if not selector_papel.puede_manipular_comida():
		return

	# Clic derecho: desechar ingrediente o vaciar el plato.
	if Input.is_action_just_pressed("descartar"):
		_descartar()
		return

	if Input.is_action_just_pressed("seleccionar"):
		if arrastrando == null and not arrastrando_plato and arrastrando_sucio == null:
			# El papel se selecciona sin tomar ni mover ingredientes.
			var objetivo := estacion_apuntada()
			if objetivo is PapelView:
				selector_papel.seleccionar_papel(objetivo as PapelView)
				return
			_comenzar_arrastre()

	if Input.is_action_just_released("seleccionar"):
		if arrastrando_sucio != null:
			_soltar_sucio()
		elif arrastrando_plato:
			_soltar_plato()
		elif arrastrando != null:
			_soltar_ingrediente()


func estacion_apuntada() -> Node3D:
	if camara == null:
		return null

	var desde := camara.global_position
	var hasta := desde - camara.global_transform.basis.z * ALCANCE
	var excluidos: Array[RID] = []

	# Los rayos atraviesan colisiones decorativas y el plato transportado.
	for _intento in range(24):
		var consulta := PhysicsRayQueryParameters3D.create(desde, hasta)
		consulta.exclude = excluidos
		var resultado := get_world_3d().direct_space_state.intersect_ray(consulta)
		if resultado.is_empty():
			return null

		var cuerpo := resultado.get("collider") as CollisionObject3D
		if cuerpo == null:
			return null

		var nodo: Node = cuerpo
		while nodo != null:
			if nodo is Plato and arrastrando_plato:
				break
			if nodo == arrastrando_sucio and arrastrando_sucio != null:
				break

			if nodo is ClienteView:
				var cliente := nodo as ClienteView
				if cliente.visible and cliente.indice >= 0:
					return cliente
				break

			# Un plato metido en el fregadero cuenta como el fregadero.
			if nodo is PlatoSucio and nodo.get_parent() is Fregadero:
				return nodo.get_parent() as Node3D

			if (nodo is FuenteIngredientes or nodo is Tabla
					or nodo is Hornilla or nodo is Plato or nodo is PapelView
					or nodo is PlatoSucio or nodo is Fregadero):
				return nodo as Node3D

			nodo = nodo.get_parent()

		excluidos.append(cuerpo.get_rid())

	return null


func _tomar_de_fuente() -> void:
	var objetivo := estacion_apuntada()
	if not (objetivo is FuenteIngredientes):
		return

	var fuente := objetivo as FuenteIngredientes
	var nuevo: Ingrediente = fuente.sacar_unidad()
	if nuevo == null:
		push_warning("No se pudo crear el ingrediente.")
		return

	add_child(nuevo)
	arrastrando = nuevo
	origen = fuente
	print("Gabriela: tomaste ", nuevo.nombre)


func _comenzar_arrastre() -> void:
	var objetivo := estacion_apuntada()

	if objetivo is PlatoSucio:
		var sucio := objetivo as PlatoSucio
		if fregadero != null and sucio.get_parent() == fregadero:
			# Se saca del fregadero para cambiarlo de lugar.
			fregadero.retirar()
			sucio.reparent(get_parent(), true)
		arrastrando_sucio = sucio
		_origen_sucio = sucio.posicion_mesa
		return

	if fregadero != null and objetivo == fregadero and fregadero.tiene_plato():
		return

	if objetivo is FuenteIngredientes:
		_tomar_de_fuente()
		return

	if objetivo == tabla:
		var ing: Ingrediente = tabla.ingrediente
		if ing == null or not is_instance_valid(ing):
			return
		if ing.estado != Ingrediente.Estado.CORTADO:
			print("Gabriela: primero debes cortar el ingrediente.")
			return

		arrastrando = ing
		origen = tabla
		arrastrando.reparent(self, true)
		print("Gabriela: recogiste ", ing.nombre, " cortada.")
		return

	if objetivo == hornilla:
		if hornilla.ingrediente == null:
			print("Gabriela: la hornilla esta vacia.")
			return
		if not hornilla.puede_retirar():
			print("Gabriela: todavia se esta cocinando.")
			return
		if hornilla.ingrediente.estado != Ingrediente.Estado.COCIDO:
			print("Gabriela: el ingrediente esta quemado.")
			return

		tiempo_al_retirar = hornilla.tiempo
		var ing_cocido: Ingrediente = hornilla.retirar()
		if ing_cocido == null:
			return
		arrastrando = ing_cocido
		origen = hornilla
		arrastrando.reparent(self, true)
		print("Gabriela: recogiste ", ing_cocido.nombre, " cocida.")
		return

	if objetivo == plato:
		if plato.contenido.is_empty():
			print("Gabriela: el plato esta vacio.")
			return
		arrastrando_plato = true
		print("Gabriela: recogiste el plato preparado.")
		return


func _soltar_ingrediente() -> void:
	if arrastrando == null:
		return

	var destino := estacion_apuntada()
	var aceptado := false

	if origen is FuenteIngredientes and destino == tabla:
		aceptado = tabla.recibir(arrastrando)

	elif origen == tabla and destino == hornilla:
		aceptado = hornilla.recibir(arrastrando)
		if aceptado:
			tabla.retirar()

	elif origen == hornilla and destino == plato:
		aceptado = plato.recibir(arrastrando)
		if aceptado:
			arrastrando.reparent(plato, false)
			var indice := plato.contenido.size() - 1
			arrastrando.position = Vector3(-0.07 + indice * 0.14, 0.06, 0.0)
			print("PLATO ACTUAL: ", plato.nombres())

	if aceptado:
		print("Gabriela: transferencia correcta.")
	else:
		print("Gabriela: destino invalido; el ingrediente vuelve al origen.")
		_devolver_ingrediente()

	arrastrando = null
	origen = null
	tiempo_al_retirar = 0.0


func _devolver_ingrediente() -> void:
	if arrastrando == null or not is_instance_valid(arrastrando):
		return

	if origen is FuenteIngredientes:
		arrastrando.queue_free()
	elif origen == tabla:
		arrastrando.reparent(tabla, false)
		arrastrando.position = Vector3(0.0, 0.12, 0.0)
	elif origen == hornilla:
		arrastrando.reparent(hornilla, false)
		arrastrando.position = Vector3(0.0, 0.18, 0.0)
		hornilla.ingrediente = arrastrando
		hornilla.tiempo = tiempo_al_retirar


func _soltar_plato() -> void:
	var destino := estacion_apuntada()
	if destino is ClienteView:
		var cliente := destino as ClienteView
		if cliente.visible and cliente.indice >= 0:
			print("Gabriela: entregando al cliente ", cliente.indice + 1)
			plato.entregar(cliente.indice)
		else:
			print("Gabriela: no hay un pedido activo.")
	else:
		print("Gabriela: debes soltar el plato sobre un cliente.")

	_devolver_plato()


func _soltar_sucio() -> void:
	var sucio := arrastrando_sucio
	arrastrando_sucio = null
	if sucio == null or not is_instance_valid(sucio):
		return
	if fregadero != null and apunta_al_fregadero() and fregadero.recibir(sucio):
		return
	# En cualquier otro lugar vuelve a la mesa, donde la dejó el cliente.
	sucio.reparent(get_parent(), false)
	sucio.position = _origen_sucio


# Apuntar al fregadero es más permisivo que a las demás estaciones: vale el rayo directo
# o que la mira pase a menos de 0,5 m del cuenco (mejor puntería con el plato en la mano).
func apunta_al_fregadero() -> bool:
	if fregadero == null or camara == null:
		return false
	if estacion_apuntada() == fregadero:
		return true
	var centro := fregadero.global_position + Vector3(0.0, 0.12, 0.0)
	var origen := camara.global_position
	var dir := -camara.global_transform.basis.z
	var v := centro - origen
	var t := v.dot(dir)
	if t <= 0.0 or t > 5.0:
		return false
	return (v - dir * t).length() < 0.5


func _actualizar_guia_fregadero() -> void:
	if fregadero == null:
		return
	if arrastrando_sucio != null:
		fregadero.guia = 2 if apunta_al_fregadero() else 1
	elif fregadero.tiene_plato() and apunta_al_fregadero():
		fregadero.guia = 2
	else:
		fregadero.guia = 0


func _atender_lavado(delta: float) -> void:
	if fregadero == null:
		return
	if (
		fregadero.tiene_plato() and arrastrando == null and not arrastrando_plato
		and arrastrando_sucio == null and Input.is_action_pressed("seleccionar")
		and apunta_al_fregadero()
	):
		fregadero.frotar(delta)
	else:
		fregadero.pausar()


func _devolver_plato() -> void:
	if not arrastrando_plato:
		return
	plato.transform = transform_original_plato
	arrastrando_plato = false


func _descartar() -> void:
	# 1. Si estamos transportando el plato, vaciarlo y devolverlo.
	if arrastrando_plato:
		var cantidad: int = plato.contenido.size()
		plato.vaciar()
		_devolver_plato()
		for _i in range(cantidad):
			Events.ingrediente_descartado.emit()
		print("Gabriela: plato descartado; ingredientes: ", cantidad)
		return

	# 2. Si tenemos un ingrediente en la mano, desecharlo.
	if arrastrando != null and is_instance_valid(arrastrando):
		var ing: Ingrediente = arrastrando
		if origen == tabla:
			tabla.retirar()  # Limpiar la referencia de la tabla.
		ing.queue_free()
		arrastrando = null
		origen = null
		tiempo_al_retirar = 0.0
		Events.ingrediente_descartado.emit()
		print("Gabriela: descartaste el ingrediente que llevabas.")
		return

	# 3. Si no llevamos nada, descartar lo que apunta la mira.
	var objetivo: Node3D = estacion_apuntada()

	if objetivo == hornilla:
		var ing_hornilla: Ingrediente = hornilla.ingrediente
		if ing_hornilla == null or not is_instance_valid(ing_hornilla):
			print("Gabriela: la hornilla esta vacia.")
			return
		# vaciar() libera la estacion y reinicia su temporizador;
		# en el proyecto original no libera el nodo del ingrediente.
		hornilla.vaciar()
		if is_instance_valid(ing_hornilla) and not ing_hornilla.is_queued_for_deletion():
			ing_hornilla.queue_free()
		Events.ingrediente_descartado.emit()
		print("Gabriela: ingrediente descartado; hornilla libre.")
		return

	if objetivo == tabla:
		var ing_tabla: Ingrediente = tabla.retirar()
		if ing_tabla == null or not is_instance_valid(ing_tabla):
			print("Gabriela: la tabla esta vacia.")
			return
		ing_tabla.queue_free()
		Events.ingrediente_descartado.emit()
		print("Gabriela: ingrediente descartado; tabla libre.")
		return

	if objetivo == plato:
		var cantidad_plato: int = plato.contenido.size()
		if cantidad_plato == 0:
			print("Gabriela: el plato esta vacio.")
			return
		plato.vaciar()
		for _j in range(cantidad_plato):
			Events.ingrediente_descartado.emit()
		print("Gabriela: vaciaste el plato; ingredientes: ", cantidad_plato)
		return

	print("Gabriela: apunta a la tabla, hornilla o plato para descartar.")


func _resultado_entrega(indice: int, correcto: bool) -> void:
	if correcto:
		print("Gabriela: pedido ", indice + 1, " CORRECTO.")
	else:
		print("Gabriela: pedido ", indice + 1, " INCORRECTO.")


func _cambiar_bloqueo(valor: bool) -> void:
	bloqueado = valor
	if bloqueado:
		_cancelar_arrastre()


func _cancelar_arrastre() -> void:
	if arrastrando_sucio != null:
		_soltar_sucio()
	_devolver_plato()
	if arrastrando != null:
		_devolver_ingrediente()
	arrastrando = null
	origen = null
	tiempo_al_retirar = 0.0


func _reiniciar() -> void:
	_cancelar_arrastre()
	bloqueado = false
