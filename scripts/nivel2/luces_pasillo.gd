class_name LucesPasillo
extends Node3D
## Luces del pasillo de la noche 2. A medida que avanza la noche se van rompiendo
## una por una: parpadean, saltan chispas y quedan muertas. Sirven para distraer.

const CANTIDAD := 6
const Z_PRIMERA := -2.6
const SEPARACION := 2.3
const ALTURA := 2.6
const ENERGIA := 1.1

var _luces: Array[OmniLight3D] = []
var _tubos: Array[MeshInstance3D] = []
var _material_tubo: Array[StandardMaterial3D] = []
var _umbral: Array[float] = []
var _rotas: Array[bool] = []
var _parpadeo: Array[float] = []     # tiempo restante de parpadeo previo
var _progreso := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	for i in CANTIDAD:
		_crear_lampara(i)
	Events.reloj_cambio.connect(_on_reloj)
	Events.intento_iniciado.connect(reiniciar)
	reiniciar()


func _crear_lampara(i: int) -> void:
	var z := Z_PRIMERA - i * SEPARACION
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.8, 0.6)
	mat.emission_enabled = true
	mat.emission = Color(0.8, 0.9, 0.55)
	mat.emission_energy_multiplier = 1.6
	var malla := BoxMesh.new()
	malla.size = Vector3(0.12, 0.05, 0.9)
	malla.material = mat
	var tubo := MeshInstance3D.new()
	tubo.mesh = malla
	tubo.position = Vector3(0.0, ALTURA + 0.12, z)
	add_child(tubo)

	var luz := OmniLight3D.new()
	luz.position = Vector3(0.0, ALTURA, z)
	luz.light_color = Color(0.78, 0.9, 0.62)
	luz.omni_range = 5.5
	luz.light_energy = ENERGIA
	add_child(luz)

	_luces.append(luz)
	_tubos.append(tubo)
	_material_tubo.append(mat)
	_rotas.append(false)
	_parpadeo.append(0.0)
	# Se rompen de la más cercana a la más lejana, con un poco de azar.
	_umbral.append((0.10 + float(i) * 0.14 + _rng.randf_range(-0.03, 0.03)) * float(Niveles.dif().luces))


func reiniciar() -> void:
	_progreso = 0.0
	for i in CANTIDAD:
		_rotas[i] = false
		_parpadeo[i] = 0.0
		_poner(i, 1.0)


func _on_reloj(progreso: float) -> void:
	_progreso = progreso


func _process(delta: float) -> void:
	for i in CANTIDAD:
		if _rotas[i]:
			continue
		var falta := _umbral[i] - _progreso
		if falta <= 0.0:
			_romper(i)
		elif falta < 0.06:
			# Avisa antes de morir: parpadeos cada vez más seguidos.
			_parpadeo[i] -= delta
			if _parpadeo[i] <= 0.0:
				_parpadeo[i] = _rng.randf_range(0.05, 0.5) * (falta / 0.06 + 0.2)
				_poner(i, _rng.randf_range(0.0, 1.0) if _rng.randf() < 0.6 else 1.0)
		elif _rng.randf() < 0.0015:
			# Parpadeo suelto de vez en cuando.
			_poner(i, 0.25)
			get_tree().create_timer(0.07).timeout.connect(func() -> void:
				if not _rotas[i]:
					_poner(i, 1.0))


func _romper(i: int) -> void:
	_rotas[i] = true
	_chispas(i)
	var t := create_tween()
	t.tween_callback(_poner.bind(i, 0.0)).set_delay(0.0)
	t.tween_callback(_poner.bind(i, 1.0)).set_delay(0.06)
	t.tween_callback(_poner.bind(i, 0.0)).set_delay(0.08)
	t.tween_callback(_poner.bind(i, 0.5)).set_delay(0.05)
	t.tween_callback(_poner.bind(i, 0.0)).set_delay(0.1)


func _poner(i: int, valor: float) -> void:
	_luces[i].light_energy = ENERGIA * valor
	_material_tubo[i].emission_energy_multiplier = 1.6 * valor
	_material_tubo[i].albedo_color = Color(0.75, 0.8, 0.6) * (0.35 + 0.65 * valor)


func _chispas(i: int) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.8, 0.4)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.7, 0.2)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var punto := SphereMesh.new()
	punto.radius = 0.012
	punto.height = 0.024
	punto.material = mat
	var proc := ParticleProcessMaterial.new()
	proc.direction = Vector3.DOWN
	proc.spread = 70.0
	proc.initial_velocity_min = 0.8
	proc.initial_velocity_max = 2.0
	proc.gravity = Vector3(0, -6.0, 0)
	var p := GPUParticles3D.new()
	p.amount = 24
	p.lifetime = 0.6
	p.one_shot = true
	p.explosiveness = 1.0
	p.process_material = proc
	p.draw_pass_1 = punto
	p.position = _luces[i].position
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)
