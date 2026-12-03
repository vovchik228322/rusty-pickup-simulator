extends Node3D

const Shape := preload("res://vehicle_shape.gd")
const START := Vector3(19, 0, 10)
const PAINT := Color("#974e35")
const DARK := Color("#272c2a")
const STEEL := Color("#9b9c8b")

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
var paintwork: Array[MeshInstance3D] = []
var motor := preload("res://motor_audio.gd").new()
var world

func build(map) -> void:
	world = map
	position = START
	rotation.y = PI / 2
	var body := Node3D.new()
	add_child(body)
	panel(body, Vector3(0, 0.66, 0.75), Vector3(1.45, 0.32, 3.22))
	for x_rail in [-0.59, 0.59]:
		world.box(body,Vector3(x_rail,0.57,-1.62),Vector3(0.14,0.18,1.52),DARK)
	world.box(body,Vector3(0,0.62,-1.52),Vector3(1.32,0.16,0.18),DARK)
	panel(body, Vector3(0, 0.83, 0.88), Vector3(1.65, 0.15, 2.15))
	Shape.shell(body,[Vector4(-0.87,1.974,1.72,0.045),Vector4(-0.79,1.99,1.90,0.10),Vector4(-0.64,2.01,1.93,0.12),Vector4(0.56,2.01,1.93,0.12),Vector4(0.69,1.99,1.89,0.10),Vector4(0.74,1.976,1.78,0.04)],0.36,world.material(Color("#e4d8b2")))
	panel(body, Vector3(0, 1.03, 0.68), Vector3(1.84, 0.75, 0.12))
	for slat in range(-4, 5):
		world.box(body, Vector3(slat * 0.16, 0.915, 1.52), Vector3(0.055, 0.036, 1.49), PAINT)
	for x in [-0.88, 0.88]:
		for z in [-0.8, 0.69]:
			panel(body, Vector3(x, 1.57, z), Vector3(0.12, 0.82, 0.12))
		world.box(body, Vector3(x, 1.29, 1.47), Vector3(0.19, 0.06, 1.61), Color("#e4d8b2"))
		for axle in [-1.52,1.46]:
			var sections := []
			for j in 41:
				var dz := lerpf(-0.80,0.80,j/40.0)
				var low := maxf(0.62,0.44+sqrt(maxf(0,0.49*0.49-dz*dz)))
				var top := 1.28-0.045*pow(absf(dz)/0.80,4)
				sections.append(Vector4(axle+dz,(low+top)/2,0.23,top-low))
			var wing := Shape.shell(body,sections,0.32,world.surfaces.paint(PAINT))
			wing.position.x = x
			paintwork.append(wing)
		world.box(body, Vector3(x * 1.22, 1.53, -0.59), Vector3(0.23, 0.16, 0.13), STEEL)
	door = pivot(Vector3(-0.88, 0.9, -0.75))
	panel(door, Vector3(0, 0.04, 0.68), Vector3(0.12, 0.53, 1.4))
	world.box(door, Vector3(-0.067, 0.18, 1.02), Vector3(0.04, 0.06, 0.19), STEEL)
	panel(body, Vector3(0.88, 0.94, -0.01), Vector3(0.12, 0.53, 1.4))
	world.box(body,Vector3(0,1.0,-0.86),Vector3(1.62,0.42,0.06),DARK)
	for side in [-1,1]:
		world.box(body,Vector3(side*0.70,0.84,-1.62),Vector3(0.22,0.14,1.08),DARK)
	hood = pivot(Vector3(0, 1.25, -0.83))
	paintwork.append(Shape.shell(hood,[Vector4(-1.52,-0.02,1.67,0.065),Vector4(-1.47,0,1.81,0.12),Vector4(-1.32,0.01,1.85,0.14),Vector4(-0.14,0.024,1.83,0.15),Vector4(0,0.014,1.78,0.105)],0.4,world.surfaces.paint(PAINT)))
	hood.rotation.x = 1.13
	tailgate = pivot(Vector3(0, 0.83, 2.32))
	panel(tailgate, Vector3(0, 0.19, 0), Vector3(1.82, 0.48, 0.14))
	world.box(tailgate, Vector3(0, 0.39, 0.074), Vector3(1.81, 0.055, 0.018), Color("#e4d8b2"))
	world.box(tailgate, Vector3(0, 0.26, 0.09), Vector3(0.24, 0.055, 0.036), DARK)
	world.placard(tailgate,Vector3(0,0.13,0.082),"С О С Н А",0.002)
	for side in [-1,1]:
		world.box(body,Vector3(side*0.971,1.225,1.47),Vector3(0.009,0.014,1.54),Color("#d6b471"))
	for z in [-2.4, 2.4]:
		world.box(body, Vector3(0, 0.61, z), Vector3(1.96, 0.2, 0.16), STEEL)
	world.box(body, Vector3(0, 0.98, -2.27), Vector3(1.79, 0.48, 0.16), DARK)
	for i in 6:
		world.box(body, Vector3((i - 2.5) * 0.14, 0.99, -2.36), Vector3(0.06, 0.28, 0.025), STEEL)
	for x in [-0.69, 0.69]:
		world.box(body, Vector3(x, 1.03, -2.37), Vector3(0.33, 0.24, 0.12), Color("#eddaa1"))
		brake_lights.append(world.box(body, Vector3(x, 1.05, 2.41), Vector3(0.22, 0.24, 0.08), Color("#782d27")))
		var beam := SpotLight3D.new()
		beam.position = Vector3(x, 1.06, -2.47)
		beam.rotation_degrees.x = -7
		beam.light_color = Color("#ffdfad")
		beam.spot_range = 38
		beam.spot_angle = 33
		beam.visible = false
		add_child(beam)
		headlights.append(beam)
	for x in [-0.92, 0.92]:
		for z in [-1.52, 1.46]:
			var hub := pivot(Vector3(x, 0.44, z))
			var tire := pivot(Vector3.ZERO, hub)
			Shape.hoop(tire,0.235,0.43,0.26,world.material(DARK))
			var rim: MeshInstance3D = world.cylinder(tire,Vector3.ZERO,0.26,0.26,0.20,Color("#d6cdb1"),32)
			rim.rotation.z = PI/2
			var cap: MeshInstance3D = world.cylinder(tire,Vector3(signf(x)*0.112,0,0),0.103,0.09,0.044,STEEL,24)
			cap.rotation.z = PI/2
			for lug in 8:
				var a := TAU*lug/8
				world.cylinder(tire,Vector3(signf(x)*0.104,cos(a)*0.188,sin(a)*0.188),0.032,0.032,0.011,DARK,12).rotation.z = PI/2
			wheels.append(tire)
			if z < 0:
				front_wheels.append(hub)
	world.box(body, Vector3(0, 1.23, -0.71), Vector3(1.74, 0.13, 0.39), DARK)
	for x in [-0.44, 0.44]:
		world.box(body, Vector3(x, 0.96, 0.25), Vector3(0.62, 0.18, 0.58), Color("#67594b"))
		world.box(body, Vector3(x, 1.19, 0.47), Vector3(0.62, 0.64, 0.11), Color("#67594b"))
	var wheel_center := Vector3(-0.43, 1.29, -0.43)
	for i in 12:
		var angle := TAU * i / 12
		var spoke: MeshInstance3D = world.box(body, wheel_center + Vector3(cos(angle) * 0.21, sin(angle) * 0.18, 0), Vector3(0.111, 0.039, 0.036), DARK)
		spoke.rotation.z = angle + PI / 2
	world.box(body, wheel_center, Vector3(0.35, 0.045, 0.04), STEEL)
	world.box(body, Vector3(-0.42, 1.40, -0.82), Vector3(0.61, 0.18, 0.06), Color("#323932"))
	dash = world.placard(body, Vector3(-0.42, 1.42, -0.783), "", 0.00122)
	dash.modulate = Color("#f3cc89")
	cargo = pivot(Vector3(0, 0.89, 1.43))
	world.box(cargo, Vector3(0, 0.28, 0), Vector3(1.18, 0.56, 1.01), Color("#ab8457"))
	for x in [-0.42, 0.42]:
		world.box(cargo, Vector3(x, 0.58, 0), Vector3(0.09, 0.045, 1.02), Color("#d4ae75"))
	cargo.hide()
	motor.position = Vector3(0, 0.7, -1.02)
	add_child(motor)
	motor.build(4)
	paint(PAINT)

func panel(parent: Node3D, at: Vector3, size: Vector3) -> void:
	paintwork.append(world.box(parent, at, size, PAINT))

func pivot(at: Vector3, parent: Node3D = null) -> Node3D:
	var node := Node3D.new()
	node.position = at
	(self if parent == null else parent).add_child(node)
	return node

func paint(color: Color) -> void:
	for panel_mesh in paintwork:
		panel_mesh.material_override = world.surfaces.paint(color)

func sound(active: bool, rpm: float, throttle: float) -> void:
	motor.update_motor(active, rpm, throttle)

func drive(dt: float, throttle: float, turn: float, braking: bool, torque: float, grip: float, limit: float, brakes: float, moped: Node3D) -> bool:
	var asphalt := absf(position.x) < 5
	var dirt := absf(position.z + 347) < 3.6 or absf(position.z - 10) < 4
	var terrain := 1.0 if asphalt else (0.8 if dirt else 0.53)
	steering = move_toward(steering, turn, dt * 4.5)
	var resistance := 0.55 if asphalt else (1.1 if dirt else 2.15)
	if braking:
		speed = move_toward(speed, 0, dt * brakes)
	elif throttle != 0 and signf(throttle) != signf(speed) and absf(speed) > 0.3:
		speed = move_toward(speed, 0, dt * brakes * 0.8)
	elif throttle != 0:
		var target := (limit if throttle > 0 else -6.5) * (0.65 + 0.35 * terrain)
		speed = move_toward(speed, target, dt * torque * terrain)
	else:
		speed = move_toward(speed, 0, dt * resistance)
	rotation.y -= steering * clampf(speed / 5.5, -0.75, 1.0) * (1.48 - clampf(absf(speed) / 48, 0, 0.67)) * lerpf(terrain, 1.0, grip) * dt
	var next := position - transform.basis.z * speed * dt
	var forward := -transform.basis.z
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
	for hub in front_wheels:
		hub.rotation.y = -steering * 0.47
	for tire in wheels:
		tire.rotate_x(-speed * dt / 0.43)
	for lamp in brake_lights:
		lamp.material_override = world.material(Color("#ff6046") if braking else Color("#782d27"))
	return false
