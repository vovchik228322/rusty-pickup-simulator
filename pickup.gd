extends Node3D

const Hills := preload("res://highlands.gd")
const START := Vector3(19, 0, 10)
const PAINT := Color("#974e35")
const DARK := Color("#272c2a")
const STEEL := Color("#9b9c8b")

var suspension := preload("res://suspension.gd").new()
var payload := 0.0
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
var crash_sound := AudioStreamPlayer3D.new()
var last_contact_normal := Vector3.ZERO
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
		suspension.add_hub(hub,world)
		tire.reparent(hub, true)
		wheels.append(tire)
		if wheel_name.begins_with("Front"):
			front_wheels.append(hub)
	build_engine_bay()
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
	add_child(crash_sound)
	crash_sound.stream = preload("res://assets/chassis_impact.wav")
	crash_sound.position = Vector3(0,0.68,0)
	motor.position = Vector3(0, 0.7, -1.02)
	add_child(motor)
	motor.build(4)
	paint(PAINT)

func build_engine_bay() -> void:
	var cradle:=Color("#414a47")
	for side in [-1,1]:
		world.box(self,Vector3(side*0.43,0.64,-1.47),Vector3(0.13,0.17,1.36),cradle)
		var shield:MeshInstance3D=world.box(self,Vector3(side*0.60,0.84,-1.46),Vector3(0.43,0.043,1.27),Color("#494d46"))
		shield.rotation.z=side*0.28
		for i in 4:
			world.box(shield,Vector3(0,0.024,-0.48+i*0.31),Vector3(0.25,0.015,0.024),cradle)
		world.box(self,Vector3(side*0.24,0.77,-1.45),Vector3(0.21,0.10,0.13),Color("#3e423d"))
	world.box(self,Vector3(0,0.70,-1.46),Vector3(0.96,0.12,0.17),cradle)
	world.box(self,Vector3(0,0.70,-2.04),Vector3(1.34,0.085,0.10),cradle)

func reset_suspension() -> void:
	suspension.reset()
	last_contact_normal=Vector3.ZERO
	crash_sound.stop()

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

func drive(dt: float, throttle: float, turn: float, braking: bool, torque: float, grip: float, limit: float, brakes: float, moped: Node3D) -> float:
	var previous_speed := speed
	var previous_yaw := rotation.y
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
		var acceleration := torque*terrain*lerpf(0.28,1.0,suspension.contact)/(1.0+loss+2.5*climb)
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
	var horizontal := (next-position).slide(Vector3.UP)
	var velocity := horizontal/dt
	var severity := 0.0
	var hit_normal := Vector3.ZERO
	for offset in [1.60,0.0,-1.56]:
		var probe: Vector3 = next+forward*offset
		var contact_info: Dictionary = world.pickup_contact(probe,0.91,moped)
		if contact_info.is_empty():
			continue
		var normal: Vector3 = contact_info.normal
		var relative: Vector3 = velocity-contact_info.velocity
		var closing := -relative.dot(normal)
		if closing <= 0.0:
			continue
		if closing>severity:
			severity=closing
			hit_normal=normal
	if severity>0:
		rotation.y = previous_yaw
		var tangent := velocity.slide(hit_normal)
		# A sideswipe retains motion along the obstacle. A second wall may block that path.
		if tangent.length_squared()>0.0001:
			var heading := Vector3.FORWARD.rotated(Vector3.UP,rotation.y)
			for offset in [1.60,0.0,-1.56]:
				var side_contact: Dictionary = world.pickup_contact(position+tangent*dt+heading*offset,0.91,moped)
				if not side_contact.is_empty() and tangent.dot(side_contact.normal)<-0.01:
					tangent=Vector3.ZERO
					break
		position+=tangent*dt
		odometer+=tangent.length()*dt
		var rebound := minf(severity*0.09,1.4) if severity>3.0 else 0.0
		speed=(tangent+hit_normal*rebound).dot(forward)
	else:
		odometer += horizontal.length()
		position.x = next.x
		position.z = next.z
	var acceleration := clampf((speed-previous_speed)/dt,-24,14)
	var lateral := speed*wrapf(rotation.y-previous_yaw,-PI,PI)/dt
	suspension.advance(self,dt,acceleration,lateral,payload)
	bump_acceleration = maxf(bump_acceleration,maxf(0,suspension.vertical_acceleration-5.0))
	for hub in front_wheels:
		hub.rotation.y = -steering * 0.47
	for tire in wheels:
		tire.rotate_x(-speed * dt / 0.43)
	for lamp in brake_lights:
		lamp.material_override = world.material(Color("#ff6046") if braking else Color("#782d27"))
	var impact_speed := severity if last_contact_normal.dot(hit_normal)<0.7 else 0.0
	last_contact_normal = hit_normal
	if impact_speed>1.0:
		crash_sound.volume_db = lerpf(-22.0,-1.0,clampf(impact_speed/20.0,0,1))
		crash_sound.pitch_scale = lerpf(1.35,0.82,clampf(impact_speed/20.0,0,1))
		crash_sound.play()
	return impact_speed
