extends CharacterBody3D

@export var walk_speed := 2.5
@export var run_speed := 6.0
@export var acceleration := 12.0
@export var deceleration := 14.0
@export var air_control := 3.0
@export var jump_velocity := 4.5
@export var turn_speed := 10.0
@export var mouse_sensitivity := 0.003
@export var pad_look_speed := 2.5

@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var model: Node3D = $Model

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	_setup_inputs()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	return event


func _pad_button(button: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	return event


func _pad_axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	return event


func _add_action(action: String, events: Array, deadzone := 0.2) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, deadzone)
	for event in events:
		if not InputMap.action_has_event(action, event):
			InputMap.action_add_event(action, event)


func _setup_inputs() -> void:
	_add_action(
		"move_forward",
		[_key(KEY_W), _key(KEY_UP), _pad_axis(JOY_AXIS_LEFT_Y, -1.0), _pad_button(JOY_BUTTON_DPAD_UP)]
	)
	_add_action(
		"move_back",
		[_key(KEY_S), _key(KEY_DOWN), _pad_axis(JOY_AXIS_LEFT_Y, 1.0), _pad_button(JOY_BUTTON_DPAD_DOWN)]
	)
	_add_action(
		"move_left",
		[_key(KEY_A), _key(KEY_LEFT), _pad_axis(JOY_AXIS_LEFT_X, -1.0), _pad_button(JOY_BUTTON_DPAD_LEFT)]
	)
	_add_action(
		"move_right",
		[_key(KEY_D), _key(KEY_RIGHT), _pad_axis(JOY_AXIS_LEFT_X, 1.0), _pad_button(JOY_BUTTON_DPAD_RIGHT)]
	)
	_add_action("jump", [_key(KEY_SPACE), _pad_button(JOY_BUTTON_A)])
	_add_action(
		"sprint",
		[_key(KEY_SHIFT), _pad_button(JOY_BUTTON_LEFT_STICK), _pad_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)]
	)
	_add_action("look_left", [_pad_axis(JOY_AXIS_RIGHT_X, -1.0)])
	_add_action("look_right", [_pad_axis(JOY_AXIS_RIGHT_X, 1.0)])
	_add_action("look_up", [_pad_axis(JOY_AXIS_RIGHT_Y, -1.0)])
	_add_action("look_down", [_pad_axis(JOY_AXIS_RIGHT_Y, 1.0)])


func _rotate_camera(yaw: float, pitch: float) -> void:
	camera_pivot.rotate_y(-yaw)
	spring_arm.rotation.x = clampf(
		spring_arm.rotation.x - pitch,
		deg_to_rad(-60.0),
		deg_to_rad(30.0)
	)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_rotate_camera(
			event.relative.x * mouse_sensitivity,
			event.relative.y * mouse_sensitivity
		)


func _physics_process(delta: float) -> void:
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if look != Vector2.ZERO:
		_rotate_camera(look.x * pad_look_speed * delta, look.y * pad_look_speed * delta)

	if not is_on_floor():
		velocity.y -= gravity * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity

	var input_direction := Input.get_vector(
		"move_left",
		"move_right",
		"move_forward",
		"move_back"
	)
	var move_direction := camera_pivot.global_basis * Vector3(
		input_direction.x,
		0.0,
		input_direction.y
	)
	move_direction.y = 0.0
	move_direction = move_direction.normalized()

	var target_speed := run_speed if Input.is_action_pressed("sprint") else walk_speed
	target_speed *= clampf(input_direction.length(), 0.0, 1.0)
	var control_acceleration := acceleration if is_on_floor() else air_control

	if move_direction != Vector3.ZERO:
		velocity.x = move_toward(
			velocity.x,
			move_direction.x * target_speed,
			control_acceleration * delta
		)
		velocity.z = move_toward(
			velocity.z,
			move_direction.z * target_speed,
			control_acceleration * delta
		)
		var target_angle := atan2(-move_direction.x, -move_direction.z)
		model.rotation.y = lerp_angle(model.rotation.y, target_angle, turn_speed * delta)
	else:
		var control_deceleration := deceleration if is_on_floor() else air_control
		velocity.x = move_toward(velocity.x, 0.0, control_deceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, control_deceleration * delta)

	move_and_slide()
