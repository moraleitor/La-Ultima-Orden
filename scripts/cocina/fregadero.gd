class_name Fregadero
extends Node3D
## Zona de lavado del nivel 2. Se suelta un plato sucio y se mantiene el clic
## unos segundos sobre el fregadero para dejarlo limpio.

const SEGUNDOS_LAVADO := 3.0

var plato: PlatoSucio = null
var progreso := 0.0           # 0 a 1 del plato actual
var lavando := false
var _sonido: AudioStreamPlayer
var _agua: MeshInstance3D
var _espuma: GPUParticles3D
var guia := 0                  # 0 nada, 1 llevas un plato sucio, 2 además estás apuntando aquí
var _marco: Array[MeshInstance3D] = []
var _mat_marco: StandardMaterial3D
var _brillo := 0.0


func _ready() -> void:
	_construir()
	Events.intento_iniciado.connect(reiniciar)


func _process(delta: float) -> void:
	# El marco brilla cuando llevas un plato sucio y más fuerte si apuntas al fregadero.
	var objetivo := 0.0
	if guia == 1:
		objetivo = 0.35 + 0.2 * sin(Time.get_ticks_msec() * 0.006)
	elif guia == 2:
		objetivo = 1.0
	elif tiene_plato() and not lavando:
		objetivo = 0.25 + 0.15 * sin(Time.get_ticks_msec() * 0.005)
	_brillo = move_toward(_brillo, objetivo, delta * 4.0)
	_mat_marco.albedo_color.a = _brillo * 0.9
	_mat_marco.emission_energy_multiplier = 0.5 + _brillo * 3.0
	for m in _marco:
		m.visible = _brillo > 0.02


func tiene_plato() -> bool:
	return plato != null and is_instance_valid(plato)


func recibir(p: PlatoSucio) -> bool:
	if tiene_plato():
		return false
	plato = p
	progreso = p.limpieza
	if p.get_parent() != self:
		p.reparent(self, false)
	p.position = Vector3(0.0, 0.1, 0.0)
	p.rotation = Vector3.ZERO
	return true


func frotar(delta: float) -> void:
	if not tiene_plato():
		pausar()
		return
	lavando = true
	progreso = minf(progreso + delta / SEGUNDOS_LAVADO, 1.0)
	plato.poner_limpieza(progreso)
	plato.rotation.y += delta * 5.0
	plato.position.y = 0.1 + sin(Time.get_ticks_msec() * 0.02) * 0.004
	if _sonido != null and not _sonido.playing:
		_sonido.play()
	_espuma.emitting = true
	if progreso >= 1.0:
		_terminar()


func pausar() -> void:
	lavando = false
	if _sonido != null and _sonido.playing:
		_sonido.stop()
	if _espuma != null:
		_espuma.emitting = false


func retirar() -> PlatoSucio:
	var p := plato
	plato = null
	progreso = 0.0
	pausar()
	return p


func reiniciar() -> void:
	plato = null
	progreso = 0.0
	pausar()


func _terminar() -> void:
	var p := plato
	plato = null
	progreso = 0.0
	pausar()
	if is_instance_valid(p):
		p.queue_free()
	Events.plato_lavado.emit()


func _construir() -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.32, 0.34, 0.34)
	metal.metallic = 0.6
	metal.roughness = 0.45
	metal.emission_enabled = true
	metal.emission = Color(0.05, 0.055, 0.055)

	# Cuenco: fondo y cuatro paredes.
	var piezas := [
		[Vector3(0.6, 0.03, 0.44), Vector3(0.0, 0.015, 0.0)],
		[Vector3(0.6, 0.16, 0.03), Vector3(0.0, 0.08, 0.215)],
		[Vector3(0.6, 0.16, 0.03), Vector3(0.0, 0.08, -0.215)],
		[Vector3(0.03, 0.16, 0.44), Vector3(0.285, 0.08, 0.0)],
		[Vector3(0.03, 0.16, 0.44), Vector3(-0.285, 0.08, 0.0)],
	]
	for p in piezas:
		var malla := BoxMesh.new()
		malla.size = p[0]
		malla.material = metal
		var mi := MeshInstance3D.new()
		mi.mesh = malla
		mi.position = p[1]
		add_child(mi)

	# Agua oscura dentro del cuenco.
	var mat_agua := StandardMaterial3D.new()
	mat_agua.albedo_color = Color(0.06, 0.12, 0.14, 0.8)
	mat_agua.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_agua.roughness = 0.1
	mat_agua.metallic_specular = 0.9
	var plano := BoxMesh.new()
	plano.size = Vector3(0.54, 0.004, 0.38)
	plano.material = mat_agua
	_agua = MeshInstance3D.new()
	_agua.mesh = plano
	_agua.position = Vector3(0.0, 0.09, 0.0)
	add_child(_agua)

	# Grifo.
	var tubo := CylinderMesh.new()
	tubo.top_radius = 0.012
	tubo.bottom_radius = 0.012
	tubo.height = 0.26
	tubo.material = metal
	var grifo := MeshInstance3D.new()
	grifo.mesh = tubo
	grifo.position = Vector3(0.0, 0.13, -0.19)
	add_child(grifo)
	var pico := BoxMesh.new()
	pico.size = Vector3(0.025, 0.025, 0.14)
	pico.material = metal
	var boca := MeshInstance3D.new()
	boca.mesh = pico
	boca.position = Vector3(0.0, 0.26, -0.12)
	add_child(boca)

	# Marco luminoso alrededor del cuenco: guía para soltar y lavar.
	_mat_marco = StandardMaterial3D.new()
	_mat_marco.albedo_color = Color(0.45, 0.85, 0.95, 0.0)
	_mat_marco.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_marco.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_marco.emission_enabled = true
	_mat_marco.emission = Color(0.4, 0.85, 0.95)
	for lado in [Vector3(0.0, 0.0, 0.3), Vector3(0.0, 0.0, -0.3), Vector3(0.4, 0.0, 0.0), Vector3(-0.4, 0.0, 0.0)]:
		var tira := BoxMesh.new()
		tira.size = Vector3(0.82 if lado.z != 0.0 else 0.022, 0.012, 0.022 if lado.z != 0.0 else 0.62)
		tira.material = _mat_marco
		var mt := MeshInstance3D.new()
		mt.mesh = tira
		mt.position = lado + Vector3(0.0, 0.215, 0.0)
		mt.visible = false
		add_child(mt)
		_marco.append(mt)

	# Espuma al lavar.
	var mat_e := StandardMaterial3D.new()
	mat_e.albedo_color = Color(0.8, 0.85, 0.85, 0.7)
	mat_e.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_e.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var burbuja := SphereMesh.new()
	burbuja.radius = 0.012
	burbuja.height = 0.024
	burbuja.material = mat_e
	var proc := ParticleProcessMaterial.new()
	proc.direction = Vector3.UP
	proc.spread = 50.0
	proc.initial_velocity_min = 0.1
	proc.initial_velocity_max = 0.25
	proc.gravity = Vector3(0, -0.2, 0)
	_espuma = GPUParticles3D.new()
	_espuma.amount = 24
	_espuma.lifetime = 0.7
	_espuma.process_material = proc
	_espuma.draw_pass_1 = burbuja
	_espuma.position = Vector3(0.0, 0.1, 0.0)
	_espuma.emitting = false
	add_child(_espuma)

	var ruta := "res://Audios/lavar/agua.wav"
	if ResourceLoader.exists(ruta):
		_sonido = AudioStreamPlayer.new()
		_sonido.stream = load(ruta)
		_sonido.volume_db = -14.0
		add_child(_sonido)
