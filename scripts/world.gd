extends Node3D

const CITY_LIMIT := 52.0


func _ready() -> void:
	_setup_lighting()
	_build_city()
	_add_hud()


func _setup_lighting() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.18, 0.34, 0.52)
	sky_material.sky_horizon_color = Color(0.72, 0.76, 0.76)
	sky_material.ground_bottom_color = Color(0.12, 0.16, 0.17)
	sky_material.ground_horizon_color = Color(0.42, 0.49, 0.48)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.65, 0.72, 0.82)
	environment.ambient_light_energy = 0.55

	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)

	var sunlight := DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sunlight.light_color = Color(1.0, 0.84, 0.68)
	sunlight.light_energy = 1.2
	sunlight.shadow_enabled = true
	add_child(sunlight)


func _build_city() -> void:
	_add_box(
		"Ground",
		Vector3(0, -0.35, 0),
		Vector3(CITY_LIMIT * 2.0, 0.7, CITY_LIMIT * 2.0),
		Color(0.24, 0.34, 0.29)
	)

	_add_box(
		"Cross street east-west",
		Vector3(0, 0.015, 0),
		Vector3(CITY_LIMIT * 2.0, 0.04, 10.0),
		Color(0.12, 0.14, 0.16),
		false
	)
	_add_box(
		"Cross street north-south",
		Vector3(0, 0.016, 0),
		Vector3(10.0, 0.04, CITY_LIMIT * 2.0),
		Color(0.12, 0.14, 0.16),
		false
	)

	for offset in [-1.0, 1.0]:
		_add_box(
			"Sidewalk east-west",
			Vector3(0, 0.12, offset * 6.4),
			Vector3(CITY_LIMIT * 2.0, 0.24, 2.0),
			Color(0.54, 0.54, 0.5)
		)
		_add_box(
			"Sidewalk north-south",
			Vector3(offset * 6.4, 0.12, 0),
			Vector3(2.0, 0.24, CITY_LIMIT * 2.0),
			Color(0.54, 0.54, 0.5)
		)

	_add_road_markings()
	_add_buildings()


func _add_road_markings() -> void:
	for lane_mark in range(-12, 13):
		var distance := float(lane_mark) * 7.0
		if absf(distance) < 8.0:
			continue
		_add_box(
			"Road marking",
			Vector3(distance, 0.045, 0),
			Vector3(3.0, 0.025, 0.16),
			Color(0.9, 0.83, 0.62),
			false
		)
		_add_box(
			"Road marking",
			Vector3(0, 0.046, distance),
			Vector3(0.16, 0.025, 3.0),
			Color(0.9, 0.83, 0.62),
			false
		)


func _add_buildings() -> void:
	var palette := [
		Color(0.62, 0.34, 0.28),
		Color(0.68, 0.56, 0.39),
		Color(0.4, 0.52, 0.55),
		Color(0.72, 0.69, 0.59),
		Color(0.47, 0.48, 0.44),
		Color(0.67, 0.43, 0.34)
	]
	var building_index := 0

	for x in [-29.0, -17.0, 17.0, 29.0]:
		for z in [-29.0, -17.0, 17.0, 29.0]:
			var height := 7.0 + float((building_index * 7) % 11)
			var width := 8.0 if building_index % 3 == 0 else 9.0
			var color: Color = palette[building_index % palette.size()]
			_add_box(
				"Bayview building %02d" % building_index,
				Vector3(x, height / 2.0, z),
				Vector3(width, height, width),
				color
			)

			_add_box(
				"Rooftop",
				Vector3(x, height + 0.16, z),
				Vector3(width + 0.25, 0.32, width + 0.25),
				color.darkened(0.24),
				false
			)
			building_index += 1


func _add_box(
	box_name: String,
	box_position: Vector3,
	box_size: Vector3,
	color: Color,
	collidable := true
) -> void:
	var root: Node3D
	if collidable:
		root = StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = box_size
		collision.shape = box_shape
		root.add_child(collision)
	else:
		root = Node3D.new()

	root.name = box_name
	root.position = box_position
	var mesh_instance := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = box_size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.88
	box_mesh.material = material
	mesh_instance.mesh = box_mesh
	root.add_child(mesh_instance)
	add_child(root)


func _add_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "HUD"
	add_child(canvas)

	var label := Label.new()
	label.position = Vector2(24.0, 20.0)
	label.text = "CRIMSON STREETS  /  BAYVIEW CITY\nWASD/setas ou analógico/D-pad: mover   Shift/L3/gatilho: correr\nEspaco/A: pular   Mouse/analógico direito: camera   Esc: liberar cursor"
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.84))
	label.add_theme_color_override("font_shadow_color", Color(0.08, 0.09, 0.1, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	canvas.add_child(label)
