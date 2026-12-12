extends VehicleBody3D
# Crimson Streets - veículo completo (Godot 4)
# Funciona sozinho: se o nó estiver vazio, ele monta chassi, rodas, câmera,
# faróis e HUD por código. Escolha o modelo em "Preset" no Inspetor.
# Entrar/sair: E (teclado) ou Y (controle) perto do veículo.

signal entered(who: Node3D)
signal exited(who: Node3D)

enum Preset { SEDAN, SPORTS, TRUCK }

# Se o veículo andar de ré ao acelerar, troque FRONT_Z para 1.0
const FRONT_Z := -1.0
const WHEEL_RADIUS := 0.35
const GRIP := 9.0
const HANDBRAKE_GRIP := 3.0

const PRESETS := {
	Preset.SEDAN: {"mass": 1200.0, "accel": 5.5, "decel": 9.0, "steer": 0.45, "max_kmh": 150.0, "size": Vector3(1.8, 0.5, 4.2), "color": Color(0.72, 0.1, 0.1)},
	Preset.SPORTS: {"mass": 1000.0, "accel": 8.5, "decel": 11.0, "steer": 0.40, "max_kmh": 230.0, "size": Vector3(1.9, 0.4, 4.3), "color": Color(0.1, 0.3, 0.85)},
	Preset.TRUCK: {"mass": 3500.0, "accel": 3.5, "decel": 7.0, "steer": 0.35, "max_kmh": 100.0, "size": Vector3(2.4, 1.2, 6.0), "color": Color(0.9, 0.7, 0.1)},
}

@export var preset: Preset = Preset.SEDAN
@export var enter_distance := 3.5
@export var steer_speed := 3.5
@export var mouse_sensitivity := 0.003
@export var pad_look_speed := 2.5
@export var camera_distance := 6.5

var accel := 5.5
var decel := 9.0
var max_steer := 0.45
var max_speed_kmh := 150.0
var engine_force_n := 0.0
var brake_force_n := 0.0
var speed_kmh := 0.0
var driver: CollisionObject3D = null
var lights_on := false

var _wheels: Array[VehicleWheel3D] = []
var _traction_wheels: Array[VehicleWheel3D] = []
var _lights: Array[SpotLight3D] = []
var _cam_rig: Node3D
var _cam_arm: SpringArm3D
var _cam: Camera3D
var _hud: Label
var _cam_yaw_offset := 0.0
var _cam_pitch := deg_to_rad(-15.0)
var _orbit_idle := 0.0
var _saved_layer := 1
var _saved_mask := 1


func _ready() -> void:
	add_to_group("vehicles")
	can_sleep = false
	var cfg: Dictionary = PRESETS[preset]
	mass = cfg["mass"]
	accel = cfg["accel"]
	decel = cfg["decel"]
	max_steer = cfg["steer"]
	max_speed_kmh = cfg["max_kmh"]
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, 0.3, 0.0)

	_setup_inputs()
	_build_if_needed(cfg["size"], cfg["color"])
	_collect_wheels()
	_build_lights(cfg["size"])
	_build_camera()
	_build_hud()


# ---------- CONTROLES ----------
func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


func _pad_button(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	return e


func _pad_axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	return e


func _add_action(action: String, events: Array, deadzone := 0.2) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, deadzone)
	for e in events:
		InputMap.action_add_event(action, e)


func _setup_inputs() -> void:
	# Acelerar / frear (ré): W/S, setas ou gatilhos RT/LT
	_add_action("veh_accelerate", [_key(KEY_W), _key(KEY_UP), _pad_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)])
	_add_action("veh_brake", [_key(KEY_S), _key(KEY_DOWN), _pad_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)])
	# Direção: A/D, setas ou analógico esquerdo
	_add_action("veh_left", [_key(KEY_A), _key(KEY_LEFT), _pad_axis(JOY_AXIS_LEFT_X, -1.0)])
	_add_action("veh_right", [_key(KEY_D), _key(KEY_RIGHT), _pad_axis(JOY_AXIS_LEFT_X, 1.0)])
	# Freio de mão: Espaço ou X (Xbox) / Quadrado (PlayStation)
	_add_action("veh_handbrake", [_key(KEY_SPACE), _pad_button(JOY_BUTTON_X)])
	# Desvirar o carro: R ou botão Back/Select
	_add_action("veh_reset", [_key(KEY_R), _pad_button(JOY_BUTTON_BACK)])
	# Faróis: L ou apertar o analógico direito (R3)
	_add_action("veh_lights", [_key(KEY_L), _pad_button(JOY_BUTTON_RIGHT_STICK)])
	# Entrar / sair: E ou Y (Xbox) / Triângulo (PlayStation)
	_add_action("interact", [_key(KEY_E), _pad_button(JOY_BUTTON_Y)])
	# Câmera no controle: analógico direito (caso o jogador ainda não tenha criado)
	_add_action("look_left", [_pad_axis(JOY_AXIS_RIGHT_X, -1.0)])
	_add_action("look_right", [_pad_axis(JOY_AXIS_RIGHT_X, 1.0)])
	_add_action("look_up", [_pad_axis(JOY_AXIS_RIGHT_Y, -1.0)])
	_add_action("look_down", [_pad_axis(JOY_AXIS_RIGHT_Y, 1.0)])


# ---------- MONTAGEM AUTOMÁTICA ----------
func _make_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.3
	mat.roughness = 0.5
	return mat


func _make_wheel(wheel_name: String, pos: Vector3, steer: bool, traction: bool) -> VehicleWheel3D:
	var w := VehicleWheel3D.new()
	w.name = wheel_name
	w.position = pos
	w.use_as_steering = steer
	w.use_as_traction = traction
	w.wheel_radius = WHEEL_RADIUS
	w.wheel_rest_length = 0.2
	w.suspension_travel = 0.3
	w.suspension_stiffness = 45.0
	w.damping_compression = 1.5
	w.damping_relaxation = 2.0
	w.wheel_roll_influence = 0.2
	w.wheel_friction_slip = GRIP

	var mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = WHEEL_RADIUS
	cyl.bottom_radius = WHEEL_RADIUS
	cyl.height = 0.26
	mesh.mesh = cyl
	mesh.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	mesh.material_override = _make_material(Color(0.08, 0.08, 0.08))
	w.add_child(mesh)
	return w


func _build_if_needed(size: Vector3, color: Color) -> void:
	var base_y := 0.45 + size.y * 0.5

	if find_children("*", "CollisionShape3D", false, false).is_empty():
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(size.x, size.y + 0.5, size.z)
		col.shape = box
		col.position = Vector3(0.0, 0.45 + (size.y + 0.5) * 0.5, 0.0)
		add_child(col)

	if find_children("*", "MeshInstance3D", false, false).is_empty():
		var body := MeshInstance3D.new()
		body.name = "Body"
		var body_mesh := BoxMesh.new()
		body_mesh.size = size
		body.mesh = body_mesh
		body.position = Vector3(0.0, base_y, 0.0)
		body.material_override = _make_material(color)
		add_child(body)

		var cabin := MeshInstance3D.new()
		cabin.name = "Cabin"
		var cabin_mesh := BoxMesh.new()
		cabin_mesh.size = Vector3(size.x * 0.85, 0.45, size.z * 0.5)
		cabin.mesh = cabin_mesh
		cabin.position = Vector3(0.0, 0.45 + size.y + 0.22, -FRONT_Z * size.z * 0.05)
		cabin.material_override = _make_material(Color(0.15, 0.2, 0.25))
		add_child(cabin)

	if find_children("*", "VehicleWheel3D", false, false).is_empty():
		var x := size.x * 0.5 - 0.05
		var z_front := FRONT_Z * (size.z * 0.5 - 0.8)
		var z_rear := -z_front
		add_child(_make_wheel("WheelFL", Vector3(-x, 0.5, z_front), true, false))
		add_child(_make_wheel("WheelFR", Vector3(x, 0.5, z_front), true, false))
		add_child(_make_wheel("WheelRL", Vector3(-x, 0.5, z_rear), false, true))
		add_child(_make_wheel("WheelRR", Vector3(x, 0.5, z_rear), false, true))


func _collect_wheels() -> void:
	_wheels.clear()
	_traction_wheels.clear()
	for n in find_children("*", "VehicleWheel3D", false, false):
		var w := n as VehicleWheel3D
		_wheels.append(w)
		w.suspension_max_force = mass * 6.0
		if w.use_as_traction:
			_traction_wheels.append(w)
	engine_force_n = mass * accel / float(maxi(_traction_wheels.size(), 1))
	brake_force_n = mass * decel / (float(maxi(_wheels.size(), 1)) * float(Engine.physics_ticks_per_second))


func _build_lights(size: Vector3) -> void:
	_lights.clear()
	var existing := find_children("*", "SpotLight3D", false, false)
	if not existing.is_empty():
		for n in existing:
			_lights.append(n as SpotLight3D)
	else:
		var x := size.x * 0.5 - 0.3
		for side in [-1.0, 1.0]:
			var l := SpotLight3D.new()
			l.position = Vector3(side * x, 0.45 + size.y * 0.5, FRONT_Z * size.z * 0.5)
			if FRONT_Z > 0.0:
				l.rotation.y = PI
			l.light_energy = 4.0
			l.spot_range = 28.0
			l.spot_angle = 35.0
			add_child(l)
			_lights.append(l)
	for l in _lights:
		l.visible = false


func _build_camera() -> void:
	_cam_rig = Node3D.new()
	_cam_rig.name = "CameraRig"
	_cam_rig.top_level = true
	add_child(_cam_rig)

	_cam_arm = SpringArm3D.new()
	_cam_arm.spring_length = camera_distance
	_cam_arm.margin = 0.3
	_cam_arm.rotation.x = _cam_pitch
	_cam_rig.add_child(_cam_arm)
	_cam_arm.add_excluded_object(get_rid())

	_cam = Camera3D.new()
	_cam_arm.add_child(_cam)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	_hud = Label.new()
	_hud.position = Vector2(24.0, 24.0)
	_hud.add_theme_font_size_override("font_size", 28)
	_hud.add_theme_color_override("font_outline_color", Color.BLACK)
	_hud.add_theme_constant_override("outline_size", 6)
	_hud.visible = false
	layer.add_child(_hud)
	add_child(layer)


# ---------- ENTRAR / SAIR ----------
func _find_player() -> CollisionObject3D:
	var p: Node = get_tree().get_first_node_in_group("player")
	if p == null and get_tree().current_scene != null:
		p = get_tree().current_scene.find_child("Player", true, false)
	return p as CollisionObject3D


func _get_in(p: CollisionObject3D) -> void:
	driver = p
	_saved_layer = p.collision_layer
	_saved_mask = p.collision_mask
	p.collision_layer = 0
	p.collision_mask = 0
	p.process_mode = Node.PROCESS_MODE_DISABLED
	p.visible = false

	_cam_yaw_offset = 0.0
	_cam_pitch = deg_to_rad(-15.0)
	_orbit_idle = 0.0
	var f := global_transform.basis.z * FRONT_Z
	_cam_rig.global_position = global_position + Vector3.UP * 1.2
	_cam_rig.global_rotation = Vector3(0.0, atan2(-f.x, -f.z), 0.0)
	_cam_arm.rotation.x = _cam_pitch
	_cam.make_current()

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	entered.emit(p)


func _get_out() -> void:
	var p := driver
	driver = null
	p.global_position = global_position + global_transform.basis.x * -2.2 + Vector3.UP * 0.8
	p.collision_layer = _saved_layer
	p.collision_mask = _saved_mask
	p.process_mode = Node.PROCESS_MODE_INHERIT
	p.visible = true
	p.set("velocity", Vector3.ZERO)

	var player_cam := p.find_child("Camera3D", true, false) as Camera3D
	if player_cam != null:
		player_cam.make_current()
	exited.emit(p)


func _reset_upright() -> void:
	var f := global_transform.basis.z * FRONT_Z
	f.y = 0.0
	if f.length() < 0.01:
		f = Vector3(0.0, 0.0, -1.0)
	var yaw := atan2(FRONT_Z * f.x, FRONT_Z * f.z)
	var t := Transform3D(Basis(Vector3.UP, yaw), global_position + Vector3.UP * 1.0)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, t)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


func _toggle_lights() -> void:
	lights_on = not lights_on
	for l in _lights:
		l.visible = lights_on


# ---------- CÂMERA ----------
func _orbit(yaw_delta: float, pitch_delta: float) -> void:
	_cam_yaw_offset = wrapf(_cam_yaw_offset - yaw_delta, -PI, PI)
	_cam_pitch = clampf(_cam_pitch - pitch_delta, deg_to_rad(-45.0), deg_to_rad(-3.0))
	_orbit_idle = 0.0


func _update_camera(delta: float) -> void:
	var f := global_transform.basis.z * FRONT_Z
	f.y = 0.0
	if f.length() < 0.01:
		return
	_orbit_idle += delta
	if _orbit_idle > 2.0:
		_cam_yaw_offset = lerp_angle(_cam_yaw_offset, 0.0, clampf(2.0 * delta, 0.0, 1.0))
		_cam_pitch = lerpf(_cam_pitch, deg_to_rad(-15.0), clampf(2.0 * delta, 0.0, 1.0))

	var target_yaw := atan2(-f.x, -f.z) + _cam_yaw_offset
	_cam_rig.global_position = _cam_rig.global_position.lerp(global_position + Vector3.UP * 1.2, clampf(12.0 * delta, 0.0, 1.0))
	var yaw := lerp_angle(_cam_rig.global_rotation.y, target_yaw, clampf(5.0 * delta, 0.0, 1.0))
	_cam_rig.global_rotation = Vector3(0.0, yaw, 0.0)
	_cam_arm.rotation.x = _cam_pitch


func _unhandled_input(event: InputEvent) -> void:
	if driver == null:
		return
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_orbit(event.relative.x * mouse_sensitivity, event.relative.y * mouse_sensitivity)


func _process(delta: float) -> void:
	if driver == null:
		var p := _find_player()
		var near := p != null and p.process_mode != Node.PROCESS_MODE_DISABLED \
				and global_position.distance_to(p.global_position) < enter_distance
		_hud.visible = near
		if near:
			_hud.text = "Pressione E (ou Y) para dirigir"
			if Input.is_action_just_pressed("interact"):
				_get_in(p)
		return

	_hud.visible = true
	_hud.text = "%d km/h" % int(speed_kmh)

	if Input.is_action_just_pressed("interact") and speed_kmh < 8.0:
		_get_out()
		return
	if Input.is_action_just_pressed("veh_lights"):
		_toggle_lights()
	if Input.is_action_just_pressed("veh_reset"):
		_reset_upright()

	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if look != Vector2.ZERO:
		_orbit(look.x * pad_look_speed * delta, look.y * pad_look_speed * delta)
	_update_camera(delta)


# ---------- FÍSICA ----------
func _physics_process(delta: float) -> void:
	var fwd := global_transform.basis.z * FRONT_Z
	var fwd_speed := linear_velocity.dot(fwd)
	speed_kmh = linear_velocity.length() * 3.6

	# Sem motorista: fica parado, com freio leve
	if driver == null:
		engine_force = 0.0
		brake = brake_force_n * 0.6
		steering = move_toward(steering, 0.0, steer_speed * delta)
		return

	driver.global_position = global_position

	var throttle := Input.get_action_strength("veh_accelerate")
	var brake_in := Input.get_action_strength("veh_brake")
	var handbrake := Input.is_action_pressed("veh_handbrake")
	var steer_in := Input.get_axis("veh_right", "veh_left")

	var engine := 0.0
	var brk := 0.0

	if throttle > 0.0:
		if fwd_speed < -1.0:
			brk = throttle * brake_force_n          # estava de ré: freia primeiro
		elif speed_kmh < max_speed_kmh:
			engine = throttle * engine_force_n

	if brake_in > 0.0:
		if fwd_speed > 1.0:
			engine = 0.0
			brk = brake_in * brake_force_n          # freia
		elif speed_kmh < max_speed_kmh * 0.25:
			engine = -brake_in * engine_force_n * 0.6  # marcha à ré
	elif throttle == 0.0:
		brk = brake_force_n * 0.08                  # freio-motor leve

	if handbrake:
		engine = 0.0
		brk = brake_force_n * 1.2

	engine_force = engine
	brake = brk

	# Direção: mais fechada em baixa velocidade, mais suave em alta
	var t := clampf(speed_kmh / max_speed_kmh, 0.0, 1.0)
	var limit := lerpf(max_steer, max_steer * 0.35, t)
	var target_steer := steer_in * limit * -FRONT_Z
	steering = move_toward(steering, target_steer, steer_speed * delta)

	# Freio de mão solta a traseira (derrapagem)
	for w in _traction_wheels:
		w.wheel_friction_slip = HANDBRAKE_GRIP if handbrake else GRIP
