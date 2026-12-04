extends Node3D

const Hills := preload("res://highlands.gd")
const START := Vector3(19, 0, 10)
const PAINT := Color("#974e35")
const DARK := Color("#272c2a")
const STEEL := Color("#9b9c8b")

var bump_acceleration := 0.0
var speed := 0.0
var steering := 0.0
var odometer := 0.0
var hood: Node3D
var door: Node3D
var tailgate: Node3D
var cargo: Node3D
var wheels: Array[Node3D] = []
var front_wheels: Array[Node3D] = []
var dash: Label3D
var headlights: Array[SpotLight3D] = []
var brake_lights: Array[MeshInstance3D] = []
const PANELS := {"Body": "Кузов", "Hood": "Капот", "DriverDoor": "Дверь", "Tailgate": "Задний борт"}
var rust := {}
var paint_surfaces: Dictionary = {}
var paint_faces: Dictionary = {}
var steering_wheel: Node3D
var speed_hand: Node3D
var tach_hand: Node3D
var motor := preload("res://motor_audio.gd").new()
var world

func build(map) -> void:
	world = map
	position = START
	rotation.y = PI / 2
	var model: Node3D = preload("res://assets/vehicles/fieldline.glb").instantiate()
	add_child(model)
	hood = model.get_node("Hood")
	door = model.get_node("DriverDoor")
	tailgate = model.get_node("Tailgate")
	steering_wheel = model.get_node("Steering")
	speed_hand = model.get_node("SpeedHand")
	tach_hand = model.get_node("TachHand")
	brake_lights.append(model.get_node("StopLenses"))
	for child in model.get_children():
		if child is MeshInstance3D:
			child.create_trimesh_collision()
			var first_face := 0
			for surface in child.mesh.get_surface_count():
				var count: int = child.mesh.surface_get_array_index_len(surface)
				if count == 0:
					count = child.mesh.surface_get_array_len(surface)
				var end_face := first_face + count / 3
				var original: Material = child.mesh.surface_get_material(surface)
				if original and original.resource_name == "Pale windscreen":
					child.set_surface_override_material(surface,world.surfaces.glass(false))
				if original and original.resource_name == "Truck enamel":
					if not paint_surfaces.has(child):
						paint_surfaces[child] = []
						paint_faces[child] = []
					paint_surfaces[child].append(surface)
					paint_faces[child].append(Vector2i(first_face,end_face))
				first_face = end_face
	for wheel_name in ["FrontL","FrontR","RearL","RearR"]:
		var tire: Node3D = model.get_node(wheel_name)
		world.surfaces.dress_tyre(tire,0.425)
		var hub := pivot(tire.position)
		tire.reparent(hub, true)
		wheels.append(tire)
		if wheel_name.begins_with("Front"):
			front_wheels.append(hub)
	hood.rotation.x = 1.13
	for x in [-0.735, 0.735]:
		var beam := SpotLight3D.new()
		beam.position = Vector3(x, 1.04, -2.47)
		beam.rotation_degrees.x = -7
		beam.light_color = Color("#ffdfad")
		beam.spot_range = 38
		beam.spot_angle = 33
		beam.hide()
		add_child(beam)
		headlights.append(beam)
	dash = world.placard(model, Vector3(0.10, 1.25, -0.515), "", 0.00072)
	dash.modulate = Color("#eac18a")
	cargo = pivot(Vector3(0, 0.89, 1.43))
	world.box(cargo, Vector3(0, 0.28, 0), Vector3(1.18, 0.56, 1.01), Color("#ab8457"))
	for x in [-0.42, 0.42]:
		world.box(cargo, Vector3(x, 0.58, 0), Vector3(0.09, 0.045, 1.02), Color("#d4ae75"))
	cargo.hide()
	motor.position = Vector3(0, 0.7, -1.02)
	add_child(motor)
	motor.build(4)
	paint(PAINT)

func pivot(at: Vector3, parent: Node3D = null) -> Node3D:
	var node := Node3D.new()
	node.position = at
	(self if parent == null else parent).add_child(node)
	return node

func paint(color: Color) -> void:
	for panel_mesh in paint_surfaces:
		var enamel: ShaderMaterial = world.surfaces.paint(color).duplicate()
		enamel.set_shader_parameter("panel_offset",panel_mesh.position)
		enamel.set_shader_parameter("rust_remaining", rust.get(str(panel_mesh.name), 100) / 100.0)
		for surface in paint_surfaces[panel_mesh]:
			panel_mesh.set_surface_override_material(surface, enamel)

func sand(panel: MeshInstance3D) -> int:
	var id := str(panel.name)
	var remaining := maxi(0, int(rust.get(id, 100)) - 25)
	rust[id] = remaining
	var enamel: ShaderMaterial = panel.get_surface_override_material(paint_surfaces[panel][0])
	enamel.set_shader_parameter("rust_remaining", remaining / 100.0)
	return remaining

func instruments(rpm: float, fuel: float, heat: float, gear: int) -> void:
	speed_hand.rotation.z = deg_to_rad(126 - 252 * clampf(absf(speed) * 3.6 / 120.0, 0, 1))
	tach_hand.rotation.z = deg_to_rad(126 - 252 * clampf(rpm / 6000.0, 0, 1))
	steering_wheel.rotation.z = -steering * 1.55
	dash.text = "%02d л   %d °C   %s" % [int(fuel), int(heat), str(gear) if rpm > 0 else "—"]

func sound(active: bool, rpm: float, throttle: float) -> void:
	motor.update_motor(active, rpm, throttle)

func drive(dt: float, throttle: float, turn: float, braking: bool, torque: float, grip: float, limit: float, brakes: float, moped: Node3D) -> bool:
	var asphalt := Hills.asphalt(position)
	var dirt := Hills.dirt_lane(position)
	var terrain := 1.0 if asphalt else (0.8 if dirt else 0.53)
	var forward := Vector3.FORWARD.rotated(Vector3.UP,rotation.y)
	var profile := Hills.wheel_profile(position,forward,1.52)
	bump_acceleration = profile.z*speed*speed/1.52
	var field := Hills.field_weight(position)
	var roughness := clampf(0.65*absf(profile.x)+0.75*absf(profile.y)+1.85*profile.z,0,1)*field
	var travel := signf(throttle) if throttle != 0 else signf(speed)
	var climb := maxf(0,profile.x*travel)*field
	var loss := (1.0-0.45*grip)*roughness
	steering = move_toward(steering, turn, dt * 4.5)
	var resistance := (0.55 if asphalt else (1.1 if dirt else 2.15)) + loss*3.4
	if braking:
		speed = move_toward(speed, 0, dt * brakes)
	elif throttle != 0 and signf(throttle) != signf(speed) and absf(speed) > 0.3:
		speed = move_toward(speed, 0, dt * brakes * 0.8)
	elif throttle != 0:
		var target := (limit if throttle > 0 else -6.5) * (0.65 + 0.35 * terrain)
		if field > 0 and throttle > 0:
			# A rough section can force a downshift, while a smoother line permits an upshift.
			var field_limit := 21.0/(1.0+2.4*loss+2.2*climb)
			target = lerpf(target,minf(limit,field_limit),field)
		elif throttle < 0:
			target /= 1.0+loss+climb
		var acceleration := torque*terrain/(1.0+loss+2.5*climb)
		speed = move_toward(speed,target,dt*(resistance if absf(speed)>absf(target) else acceleration))
	else:
		speed = move_toward(speed, 0, dt * resistance)
	if not braking and absf(speed)>0.12:
		speed -= 4.2*profile.x*dt*(1.0-field if throttle != 0 else 1.0)
	rotation.y -= steering * clampf(speed / 5.5, -0.75, 1.0) * (1.48 - clampf(absf(speed) / 48, 0, 0.67)) * lerpf(terrain, 1.0, grip) * dt
	forward = Vector3.FORWARD.rotated(Vector3.UP,rotation.y)
	var right := Vector3(-forward.z,0,forward.x)
	var slip := clampf(profile.y,-1,1)*field*(1.0-grip)*minf(absf(speed)*0.20,2.0)
	var next := position + (forward*speed/sqrt(1+profile.x*profile.x) - right*slip)*dt
	next.y = Hills.height(next)
	var impact: bool = world.blocked(next + forward * 1.60, 0.91) or world.blocked(next - forward * 1.56, 0.91)
	var bike := to_local(moped.position - (next - position))
	if absf(bike.x) < 1.45 and absf(bike.z) < 2.88:
		impact = true
	if impact:
		var damaging := absf(speed) > 2.8
		speed = 0
		return damaging
	odometer += position.distance_to(next)
	position = next
	rotation.x = lerp_angle(rotation.x,atan(profile.x),minf(1,dt*11))
	rotation.z = lerp_angle(rotation.z,atan(profile.y),minf(1,dt*10))
	for hub in front_wheels:
		hub.rotation.y = -steering * 0.47
	for tire in wheels:
		tire.rotate_x(-speed * dt / 0.43)
	for lamp in brake_lights:
		lamp.material_override = world.material(Color("#ff6046") if braking else Color("#782d27"))
	return false
