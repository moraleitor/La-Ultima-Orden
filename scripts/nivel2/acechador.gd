class_name Acechador
extends Node3D
## Mini espanto de la noche 2. Es pequeño, negro y se queda quieto en algún rincón
## de la cocina: debajo de la estufa, sobre la mesa, en el piso o en la pared.
## Si el jugador lo mira sin parar durante 20 segundos aparece el screamer y pierde.
## No hay avisos: la mirada se detecta con un raycast desde el centro de la cámara,
## así que hay que apuntarle de verdad.

# Segundos seguidos de mirada para perder; depende de la dificultad (20 en NORMAL).
const TOLERANCIA := 0.3          # s que se perdona al perder el punto de mira por un instante
const RADIO_COLISION := 0.12
const PRIMERA_APARICION := Vector2(14.0, 24.0)
const ENTRE_APARICIONES := Vector2(14.0, 28.0)
const DURACION := Vector2(24.0, 38.0)
const ALCANCE := 12.0

# Rincones donde puede salir (posiciones del mundo).
const SITIOS: Array[Vector3] = [
	Vector3(1.2, 0.46, 0.30),     # debajo de la estufa
	Vector3(-0.2, 0.48, 0.40),    # debajo de la mesa, al centro
	Vector3(-1.6, 0.935, -0.25),  # sobre la mesa, atrás de los ingredientes
	Vector3(0.9, 0.935, -0.30),   # sobre la mesa, cerca de la estufa
	Vector3(-0.9, 0.04, 0.80),    # en el piso, frente a la mesa
	Vector3(2.4, 0.05, 0.75),     # en el piso, junto al fregadero
	Vector3(3.4, 1.15, -1.0),     # pegado a la pared de la derecha
	Vector3(-3.4, 1.0, -1.4),     # pegado a la pared de la izquierda
]

var activo := false              # el turno está en marcha
var presente := false
var tiempo_mirando := 0.0        # segundos seguidos que lleva mirándolo
var _sin_mirar := 0.0
var _espera := 0.0
var _vida := 0.0
var _jugando_susto := false
var _rng := RandomNumberGenerator.new()
var _cuerpo: StaticBody3D
var _modelo: Node3D
var _patas: Array[Node3D] = []
var _ojos: Array[MeshInstance3D] = []
var _t := 0.0
var _tween: Tween
var _camara: Camera3D
var _rojo: ColorRect
var _mirando := false
var _intensidad := 0.0           # 0 a 1: cuánto se nota que lo estás mirando
var _vineta: Control
var _latido: AudioStreamPlayer


func _ready() -> void:
	_rng.randomize()
	_construir_modelo()
	_construir_pistas()
	_ocultar()
	Events.turno_iniciado.connect(_on_turno)
	Events.intento_iniciado.connect(_on_intento)
	Events.apagon_iniciado.connect(_on_fin)
	Events.amanecer_iniciado.connect(_on_fin)


func segundos_mirada() -> float:
	return float(Niveles.dif().ac_mirada)


func _f_espera() -> float:
	return float(Niveles.dif().ac_espera)


func _on_turno() -> void:
	activo = true
	_espera = _rng.randf_range(PRIMERA_APARICION.x, PRIMERA_APARICION.y) * _f_espera()


func _on_intento() -> void:
	activo = false
	_jugando_susto = false
	Niveles.derrota_por_acechador = false
	if _tween:
		_tween.kill()
	if is_instance_valid(_rojo):
		_rojo.color.a = 0.0
	_ocultar()


func _on_fin() -> void:
	activo = false
	if not _jugando_susto:
		_ocultar()


func _process(delta: float) -> void:
	_t += delta
	_actualizar_pistas(delta)
	if _jugando_susto:
		return
	if not activo or get_tree().paused:
		return

	if not presente:
		_espera -= delta
		if _espera <= 0.0:
			_aparecer()
		return

	_animar(delta)
	_vida -= delta
	if _vida <= 0.0:
		_ocultar()
		_espera = _rng.randf_range(ENTRE_APARICIONES.x, ENTRE_APARICIONES.y) * _f_espera()
		return

	_mirando = _lo_estoy_mirando()
	if _mirando:
		_sin_mirar = 0.0
		tiempo_mirando += delta
		if tiempo_mirando >= segundos_mirada():
			_derrota()
	else:
		_sin_mirar += delta
		if _sin_mirar > TOLERANCIA:
			tiempo_mirando = 0.0


func _lo_estoy_mirando() -> bool:
	if _camara == null or not is_instance_valid(_camara):
		_camara = get_viewport().get_camera_3d()
		if _camara == null:
			return false
	# Un solo rayo desde el centro de la pantalla. Solo cuenta si lo primero que
	# toca es el cuerpo del acechador: si algo tapa la vista, no lo está mirando.
	var desde := _camara.global_position
	var hasta := desde - _camara.global_transform.basis.z * ALCANCE
	var q := PhysicsRayQueryParameters3D.create(desde, hasta)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and hit.get("collider") == _cuerpo


func _aparecer() -> void:
	var sitio := SITIOS[_rng.randi() % SITIOS.size()]
	global_position = sitio
	# Mira hacia donde está el jugador (la cámara empieza en z = 1).
	_mirar_a(Vector3(0.0, sitio.y, 1.0) if absf(sitio.x) < 3.0 else Vector3(sitio.x * 0.3, sitio.y, 1.0))
	presente = true
	tiempo_mirando = 0.0
	_sin_mirar = 0.0
	_vida = _rng.randf_range(DURACION.x, DURACION.y)
	_cuerpo.collision_layer = 1
	show()
	_modelo.scale = Vector3.ZERO
	if _tween:
		_tween.kill()
	_tween = create_tween()
	# Aparece de golpe, sin avisos.
	_tween.tween_property(_modelo, "scale", Vector3.ONE, 0.12)


func _mirar_a(punto: Vector3) -> void:
	# La cara del modelo apunta a +Z, así que se gira para que dé hacia el punto.
	var plano := Vector3(punto.x, global_position.y, punto.z)
	if plano.distance_to(global_position) < 0.01:
		return
	look_at(plano, Vector3.UP)
	rotate_object_local(Vector3.UP, PI)


func _ocultar() -> void:
	presente = false
	_mirando = false
	tiempo_mirando = 0.0
	_sin_mirar = 0.0
	if _cuerpo != null:
		_cuerpo.collision_layer = 0
	hide()


func _animar(delta: float) -> void:
	# Tiembla un poco y mueve las patas, como un bicho nervioso.
	var temblor := Vector3(sin(_t * 31.0), cos(_t * 27.0), sin(_t * 23.0)) * 0.0025
	_modelo.position = temblor
	for i in _patas.size():
		var base := float(i) * 1.3
		_patas[i].rotation.z = sin(_t * 9.0 + base) * 0.12 * (1.0 if i % 2 == 0 else -1.0)
	var brillo := (2.4 if not _mirando else 5.5) + sin(_t * (5.0 if not _mirando else 14.0)) * 0.8
	for o in _ojos:
		(o.material_override as StandardMaterial3D).emission_energy_multiplier = brillo


func _derrota() -> void:
	if _jugando_susto:
		return
	_jugando_susto = true
	Niveles.derrota_por_acechador = true
	presente = false
	_camara = get_viewport().get_camera_3d()
	Events.entradas_bloqueadas.emit(true)

	# Salta a la cara del jugador: de frente a la cámara y con la cara justo delante de ella.
	_mirar_a(_camara.global_position)
	var cara_local := Vector3(0.0, 0.09, 0.12) * 7.0
	var cara_mundo := global_transform.basis * cara_local
	var destino := _camara.global_position - _camara.global_transform.basis.z * 0.42 - cara_mundo
	var capa := CanvasLayer.new()
	capa.layer = 6
	add_child(capa)
	_rojo = ColorRect.new()
	_rojo.color = Color(0.5, 0.0, 0.0, 0.0)
	_rojo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rojo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(_rojo)

	var ojos_mat: Array = []
	for o in _ojos:
		ojos_mat.append(o.material_override)
	for m in ojos_mat:
		(m as StandardMaterial3D).emission_energy_multiplier = 3.2

	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel(false)
	_tween.tween_property(self, "global_position", destino, 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(_modelo, "scale", Vector3.ONE * 7.0, 0.16)
	_tween.tween_callback(_sacudir_y_perder)
	_tween.tween_property(_rojo, "color:a", 0.5, 0.2)


func _sacudir_y_perder() -> void:
	# Ya está encima de la cámara: pasa el estado a derrota con el flujo normal del juego.
	Events.tension_cambio.emit(Config.TENSION_MAX)
	var t := create_tween()
	for i in 14:
		t.tween_callback(func() -> void:
			if is_instance_valid(_camara):
				_camara.h_offset = _rng.randf_range(-0.03, 0.03)
				_camara.v_offset = _rng.randf_range(-0.03, 0.03)
		)
		t.tween_interval(0.035)
	t.tween_callback(func() -> void:
		if is_instance_valid(_camara):
			_camara.h_offset = 0.0
			_camara.v_offset = 0.0
	)


func _construir_modelo() -> void:
	_cuerpo = StaticBody3D.new()
	_cuerpo.collision_layer = 0
	add_child(_cuerpo)
	var forma := CollisionShape3D.new()
	var esfera := SphereShape3D.new()
	esfera.radius = RADIO_COLISION
	forma.shape = esfera
	_cuerpo.add_child(forma)

	_modelo = Node3D.new()
	add_child(_modelo)

	var negro := StandardMaterial3D.new()
	negro.albedo_color = Color(0.015, 0.012, 0.014)
	negro.roughness = 0.35
	negro.metallic_specular = 0.9
	negro.emission_enabled = true
	negro.emission = Color(0.03, 0.02, 0.025)

	# Cuerpo: una masa baja y alargada.
	var cuerpo := SphereMesh.new()
	cuerpo.radius = 0.07
	cuerpo.height = 0.1
	cuerpo.material = negro
	var mc := MeshInstance3D.new()
	mc.mesh = cuerpo
	mc.scale = Vector3(1.0, 0.8, 1.3)
	mc.position.y = 0.06
	_modelo.add_child(mc)

	# Cabeza pálida y chueca con la boca abierta.
	var cabeza := SphereMesh.new()
	cabeza.radius = 0.045
	cabeza.height = 0.09
	cabeza.material = negro
	var mh := MeshInstance3D.new()
	mh.mesh = cabeza
	mh.position = Vector3(0.0, 0.085, 0.085)
	mh.scale = Vector3(1.1, 0.9, 1.0)
	_modelo.add_child(mh)

	var boca_mat := StandardMaterial3D.new()
	boca_mat.albedo_color = Color(0.35, 0.0, 0.02)
	boca_mat.emission_enabled = true
	boca_mat.emission = Color(0.3, 0.0, 0.01)
	var boca := BoxMesh.new()
	boca.size = Vector3(0.055, 0.012, 0.01)
	boca.material = boca_mat
	var mb := MeshInstance3D.new()
	mb.mesh = boca
	mb.position = Vector3(0.0, 0.07, 0.127)
	_modelo.add_child(mb)

	# Dientes finos arriba y abajo de la boca.
	var hueso := StandardMaterial3D.new()
	hueso.albedo_color = Color(0.8, 0.78, 0.68)
	hueso.roughness = 0.6
	var diente := BoxMesh.new()
	diente.size = Vector3(0.0045, 0.014, 0.004)
	diente.material = hueso
	for k in 9:
		for arriba in [true, false]:
			var md := MeshInstance3D.new()
			md.mesh = diente
			md.position = Vector3(-0.026 + k * 0.0065, 0.0765 if arriba else 0.0635, 0.131)
			md.rotation.z = PI if arriba else 0.0
			_modelo.add_child(md)

	# Ojos rojos que se ven en la oscuridad.
	for lado in [-1.0, 1.0]:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.05, 0.03)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.05, 0.02)
		mat.emission_energy_multiplier = 2.4
		var ojo := SphereMesh.new()
		ojo.radius = 0.011
		ojo.height = 0.022
		ojo.material = mat
		var mo := MeshInstance3D.new()
		mo.mesh = ojo
		mo.material_override = mat
		mo.position = Vector3(lado * 0.022, 0.098, 0.124)
		_modelo.add_child(mo)
		_ojos.append(mo)
		var pupila := BoxMesh.new()
		pupila.size = Vector3(0.003, 0.02, 0.003)
		pupila.material = negro
		var mpu := MeshInstance3D.new()
		mpu.mesh = pupila
		mpu.position = Vector3(lado * 0.022, 0.098, 0.1345)
		_modelo.add_child(mpu)

	# Patas largas y flacas, tres a cada lado.
	var pata := CylinderMesh.new()
	pata.top_radius = 0.004
	pata.bottom_radius = 0.003
	pata.height = 0.16
	pata.material = negro
	for lado in [-1.0, 1.0]:
		for k in 3:
			var p := Node3D.new()
			p.position = Vector3(lado * 0.05, 0.06, -0.04 + k * 0.05)
			_modelo.add_child(p)
			var mp := MeshInstance3D.new()
			mp.mesh = pata
			mp.position = Vector3(lado * 0.07, -0.0, 0.0)
			mp.rotation.z = lado * deg_to_rad(-62.0)
			p.add_child(mp)
			_patas.append(p)


# Pistas para saber si lo estás mirando: latido que se acelera, bordes rojos que se cierran
# y ojos más brillantes. No se muestra ningún contador ni aviso cuando no lo miras.
func _construir_pistas() -> void:
	var capa := CanvasLayer.new()
	capa.layer = 5
	add_child(capa)
	_vineta = Control.new()
	_vineta.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vineta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vineta.draw.connect(_dibujar_vineta)
	capa.add_child(_vineta)
	var ruta := "res://Audios/acechador/latido.wav"
	if ResourceLoader.exists(ruta):
		var wav := load(ruta) as AudioStreamWAV
		if wav != null:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_end = wav.data.size() / 2
			_latido = AudioStreamPlayer.new()
			_latido.name = "LatidoAcechador"
			_latido.stream = wav
			_latido.volume_db = -40.0
			add_child(_latido)


func _actualizar_pistas(delta: float) -> void:
	var objetivo := 0.0
	if _mirando and presente and not _jugando_susto:
		objetivo = 0.3 + 0.7 * clampf(tiempo_mirando / segundos_mirada(), 0.0, 1.0)
	_intensidad = move_toward(_intensidad, objetivo, delta * (1.6 if objetivo > _intensidad else 0.9))
	_vineta.queue_redraw()
	if _latido != null:
		if _intensidad > 0.02:
			if not _latido.playing:
				_latido.play()
			_latido.volume_db = lerpf(-26.0, -2.0, _intensidad)
			_latido.pitch_scale = 0.9 + 0.9 * _intensidad
		elif _latido.playing:
			_latido.stop()


func _dibujar_vineta() -> void:
	if _intensidad <= 0.01:
		return
	var tam := _vineta.size
	# Latido: el borde "respira" al ritmo del corazón.
	var pulso := 0.75 + 0.25 * maxf(0.0, sin(_t * (6.0 + 6.0 * _intensidad)))
	for i in 8:
		var grosor := tam.y * 0.045 * (1.0 + i * 0.5)
		var a := 0.11 * _intensidad * pulso * (1.0 - float(i) / 9.0)
		_vineta.draw_rect(Rect2(Vector2.ZERO, tam).grow(-i * 14.0), Color(0.55, 0.0, 0.02, a), false, grosor)
