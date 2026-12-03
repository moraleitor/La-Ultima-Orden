class_name ClienteView
extends Node3D
## Un cliente en pantalla: 3 apariencias reutilizables y 3 expresiones.

enum Expresion { ESPERA, ALERTA, REACCION_BUENA, REACCION_MALA }

const ALTURA_PUNO := 0.065

@export var posicion: int = 0        # 0 a 3 (las cuatro posiciones de cliente)
@export var punto_golpe := Vector3(0.24, 0.94, 0.92)

var indice := -1

var _partes_cara: Array[Node3D] = []
var _poses_reposo: Array[Transform3D] = []
var _inclinacion_reposo := 0.0
var _intensidad_actual := 0.0
var _tween_expresion: Tween

var _en_golpe := false
var _cejas_v: Array[MeshInstance3D] = []
var _brazo: Node3D
var _manga: MeshInstance3D
var _antebrazo: MeshInstance3D
var _puno: MeshInstance3D

# Una sola sacudida compartida entre los clientes.
static var _tween_sacudida: Tween
static var _camara_sacudida: Camera3D
static var _offset_base := Vector2.ZERO

@onready var _modelo: Node3D = $Modelo
@onready var _hombros: MeshInstance3D = $Modelo/Hombros


func _ready() -> void:
	add_to_group("cliente")
	visible = false
	_inclinacion_reposo = _modelo.rotation.x

	for nombre in ["Cabeza", "Ceja", "OjoIzq", "OjoDer"]:
		var parte := _modelo.get_node_or_null(nombre) as Node3D
		if parte != null:
			_partes_cara.append(parte)
			_poses_reposo.append(parte.transform)

	_preparar_cejas_v()
	_preparar_brazo()

	Events.cliente_llego.connect(_on_llego)
	Events.pedido_en_alerta.connect(_on_alerta)
	Events.pedido_vencido.connect(_on_vencido)
	Events.reaccion_terminada.connect(_on_reaccion_terminada)
	Events.pedido_entregado.connect(_on_entregado)
	Events.intento_iniciado.connect(_ocultar)


func _on_llego(i: int, _ingredientes: Array, pos: int) -> void:
	if pos != posicion:
		return
	indice = i
	visible = true
	set_expresion(Expresion.ESPERA)
	# TODO: elegir una de las 3 apariencias (indice % 3) y dejar el papel con siluetas.


func _on_alerta(i: int) -> void:
	if i == indice:
		set_expresion(Expresion.ALERTA)


func _on_vencido(i: int) -> void:
	if i != indice or not is_visible_in_tree() or _en_golpe:
		return

	_detener_animacion()
	_en_golpe = true
	_aplicar_enojo(1.0)

	var contacto := punto_golpe + Vector3.UP * ALTURA_PUNO * 0.5
	var inicio := contacto + Vector3(-0.03, 0.20, -0.52)
	var arriba := contacto + Vector3(-0.04, 0.58, -0.33)
	var retirada := contacto + Vector3(-0.03, 0.13, -0.32)

	_colocar_puno(inicio)
	_brazo.show()

	_tween_expresion = create_tween()
	_tween_expresion.tween_method(
		_colocar_puno, inicio, arriba, 0.20
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween_expresion.tween_method(
		_colocar_puno, arriba, contacto, 0.10
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween_expresion.tween_callback(_sacudir_camara)
	_tween_expresion.tween_interval(0.13)
	_tween_expresion.tween_method(
		_colocar_puno, contacto, retirada, 0.24
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween_expresion.tween_callback(_brazo.hide)


func _on_reaccion_terminada(i: int, _correcto: bool) -> void:
	if i == indice:
		_irse()


func _ocultar() -> void:
	_detener_sacudida()
	_irse()


func _on_entregado(i: int, correcto: bool) -> void:
	if i != indice:
		return

	if not correcto:
		_on_vencido(i)
		return

	# El gestor de pedidos controla cuánto dura la reacción antes de irse.
	set_expresion(Expresion.REACCION_BUENA)


func set_expresion(e: Expresion) -> void:
	_detener_animacion()
	if e != Expresion.ALERTA:
		_aplicar_enojo(0.0)
		return

	_tween_expresion = create_tween()
	_tween_expresion.tween_method(
		_aplicar_enojo, _intensidad_actual, 1.0, 0.18
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween_expresion.tween_method(
		_aplicar_enojo, 1.0, 0.72, 0.30
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _aplicar_enojo(intensidad: float) -> void:
	_intensidad_actual = intensidad

	# La entrada mueve Modelo en Z. El gesto solo cambia su inclinación.
	if not _en_golpe:
		_modelo.rotation.x = _inclinacion_reposo + deg_to_rad(8.0) * intensidad

	for i in range(_partes_cara.size()):
		var parte := _partes_cara[i]
		var pose := _poses_reposo[i]

		match parte.name:
			&"Ceja":
				parte.visible = not _en_golpe or _cejas_v.is_empty()
				pose.origin.y -= 0.022 * intensidad
				pose.origin.z += 0.008 * intensidad
				pose.basis = pose.basis.scaled_local(
					Vector3(1.0, 1.0 + 0.30 * intensidad, 1.0)
				)
			&"OjoIzq", &"OjoDer":
				pose.basis = pose.basis.scaled_local(
					Vector3(1.0, 1.0 - 0.50 * intensidad, 1.0)
				)

		parte.transform = pose

	for ceja in _cejas_v:
		ceja.visible = _en_golpe


func _preparar_cejas_v() -> void:
	var ceja := _modelo.get_node_or_null("Ceja") as MeshInstance3D
	if ceja == null or ceja.mesh == null:
		return

	var limites := ceja.get_aabb()
	var centro_malla := limites.get_center()
	var pose := ceja.transform
	var base_mitad := pose.basis.scaled_local(Vector3(0.5, 1.0, 1.0))

	for i in range(2):
		var lado := -1.0 if i == 0 else 1.0
		var mitad := ceja.duplicate(0) as MeshInstance3D
		var centro := pose * (
			centro_malla + Vector3.RIGHT * limites.size.x * 0.25 * lado
		)
		var giro := Basis(Vector3.BACK, deg_to_rad(36.0) * lado)
		var base := giro * base_mitad
		var ajuste := Vector3(0.0, 0.005, 0.008)
		mitad.transform = Transform3D(base, centro + ajuste - base * centro_malla)
		mitad.hide()
		_modelo.add_child(mitad)
		_cejas_v.append(mitad)


func _preparar_brazo() -> void:
	_brazo = Node3D.new()
	_brazo.name = "BrazoGolpe"
	add_child(_brazo)

	var cabeza := $Modelo/Cabeza as MeshInstance3D
	var piel := cabeza.get_active_material(0)
	var ropa := _hombros.get_active_material(0)

	_manga = _crear_caja(_brazo, Vector3(0.092, 1.0, 0.092), ropa)
	_antebrazo = _crear_caja(_brazo, Vector3(0.061, 1.0, 0.063), piel)
	_puno = _crear_caja(_brazo, Vector3(0.089, ALTURA_PUNO, 0.074), piel)

	# Los nudillos y el pulgar le dan al extremo la forma de un puño cerrado.
	for i in range(4):
		var nudillo := _crear_caja(_puno, Vector3(0.018, 0.038, 0.014), piel)
		nudillo.position = Vector3((float(i) - 1.5) * 0.019, 0.003, 0.035)

	var pulgar := _crear_caja(_puno, Vector3(0.024, 0.023, 0.043), piel)
	pulgar.position = Vector3(-0.034, -0.012, 0.014)
	_brazo.hide()


func _colocar_puno(posicion_puno: Vector3) -> void:
	_puno.position = posicion_puno

	# Usa el hombro existente como anclaje del brazo.
	var anclaje := Vector3(0.24, -0.02, 0.03)
	var hombro := _modelo.transform * (_hombros.transform * anclaje)
	var codo := hombro.lerp(posicion_puno, 0.47) + Vector3(0.10, -0.12, -0.07)
	_alinear_segmento(_manga, hombro, codo)
	_alinear_segmento(_antebrazo, codo, posicion_puno)


func _crear_caja(padre: Node3D, tamano: Vector3, material: Material) -> MeshInstance3D:
	var malla := BoxMesh.new()
	malla.size = tamano
	malla.material = material

	var pieza := MeshInstance3D.new()
	pieza.mesh = malla
	padre.add_child(pieza)
	return pieza


func _alinear_segmento(segmento: MeshInstance3D, inicio: Vector3, fin: Vector3) -> void:
	var recorrido := fin - inicio
	var largo := recorrido.length()
	if largo < 0.001:
		return

	var giro := Basis(Quaternion(Vector3.UP, recorrido / largo))
	var base := giro.scaled_local(Vector3(1.0, largo + 0.025, 1.0))
	segmento.transform = Transform3D(base, inicio.lerp(fin, 0.5))


func _sacudir_camara() -> void:
	var camara := get_viewport().get_camera_3d()
	if camara == null:
		return

	_detener_sacudida()
	_camara_sacudida = camara
	_offset_base = Vector2(camara.h_offset, camara.v_offset)

	# Desplaza la imagen durante el golpe sin tocar la rotación del jugador.
	_tween_sacudida = camara.create_tween()
	_tween_sacudida.tween_method(
		_aplicar_offset, Vector2(0.018, -0.032), Vector2(-0.016, 0.019), 0.055
	)
	_tween_sacudida.tween_method(
		_aplicar_offset, Vector2(-0.016, 0.019), Vector2(0.008, -0.008), 0.055
	)
	_tween_sacudida.tween_method(
		_aplicar_offset, Vector2(0.008, -0.008), Vector2.ZERO, 0.09
	)
	_tween_sacudida.tween_callback(_restaurar_camara)


static func _aplicar_offset(desplazamiento: Vector2) -> void:
	if is_instance_valid(_camara_sacudida):
		_camara_sacudida.h_offset = _offset_base.x + desplazamiento.x
		_camara_sacudida.v_offset = _offset_base.y + desplazamiento.y


static func _restaurar_camara() -> void:
	_aplicar_offset(Vector2.ZERO)
	_camara_sacudida = null
	_tween_sacudida = null


static func _detener_sacudida() -> void:
	if _tween_sacudida != null:
		_tween_sacudida.kill()
	_restaurar_camara()


func _detener_animacion() -> void:
	if _tween_expresion != null:
		_tween_expresion.kill()
		_tween_expresion = null

	_en_golpe = false
	_brazo.hide()


func _irse() -> void:
	_detener_animacion()
	_aplicar_enojo(0.0)
	visible = false
	indice = -1
