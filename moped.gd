extends Node3D

const START := Vector3(11, 0, 14.0)
const BODY := Color("#397572")
const RUBBER := Color("#272c2a")
const CHROME := Color("#9b9c8b")
const DARK := Color("#38392f")

var speed := 0.0
var steering := 0.0
var world
var frame := Node3D.new()
var fork := Node3D.new()
var wheel_front := Node3D.new()
var wheel_rear := Node3D.new()
var beam := SpotLight3D.new()
var motor := preload("res://motor_audio.gd").new()

func build(map) -> void:
	world = map
	add_child(frame)
	var tank: MeshInstance3D = world.box(frame, Vector3(0, 0.76, -0.12), Vector3(0.26, 0.24, 0.52), BODY)
	tank.material_override = world.surfaces.paint(BODY)
	for side in [-1,1]:
		world.box(frame,Vector3(0.132*side,0.78,-0.12),Vector3(0.006,0.024,0.41),Color("#e9d8a1"))
		world.placard(frame,Vector3(side*0.136,0.738,-0.10),"СОСНА  50",0.00074,side*PI/2)
	for rib in 6:
		world.box(frame,Vector3(0,0.957,0.18+rib*0.064),Vector3(0.285,0.012,0.014),Color("#765842"))
	world.box(frame, Vector3(0, 0.90, 0.35), Vector3(0.33, 0.105, 0.48), Color("#5e493a"))
	world.box(frame, Vector3(0, 0.47, 0.05), Vector3(0.31, 0.29, 0.41), CHROME)
	world.box(frame, Vector3(0, 0.55, 0.31), Vector3(0.13, 0.12, 0.7), DARK)
	world.box(frame, Vector3(0, 0.79, 0.72), Vector3(0.26, 0.10, 0.38), BODY)
	world.box(frame, Vector3(0, 0.76, 0.92), Vector3(0.15, 0.09, 0.03), Color("#b6492d"))
	bar(Vector3(0.17, 0.36, 0.14), Vector3(0.17, 0.24, 0.80), 0.041, CHROME)
	bar(Vector3(-0.15, 0.75, 0.38), Vector3(-0.15, 0.31, 0.71), 0.027, DARK)
	bar(Vector3(0.15, 0.75, 0.38), Vector3(0.15, 0.31, 0.71), 0.027, DARK)
	fork.position = Vector3(0, 0, -0.62)
	frame.add_child(fork)
	for x in [-0.12, 0.12]:
		var strut: MeshInstance3D = world.cylinder(fork, Vector3(x, 0.58, 0.04), 0.027, 0.027, 0.66, CHROME, 8)
		strut.rotation.x = 0.2
	world.box(fork, Vector3(0, 0.94, 0.10), Vector3(0.63, 0.043, 0.087), CHROME)
	for x in [-0.29, 0.29]:
		world.box(fork, Vector3(x, 0.94, 0.10), Vector3(0.14, 0.063, 0.092), RUBBER)
	world.box(fork, Vector3(0, 0.83, -0.083), Vector3(0.24, 0.16, 0.13), Color("#ead69d"))
	world.box(fork, Vector3(0, 0.57, -0.02), Vector3(0.16, 0.064, 0.40), BODY)
	make_wheel(wheel_front, fork, Vector3(0, 0.28, 0))
	make_wheel(wheel_rear, frame, Vector3(0, 0.28, 0.67))
	beam.position = Vector3(0, 0.82, -0.16)
	beam.rotation_degrees.x = -9
	beam.light_color = Color("#ffdfad")
	beam.spot_range = 27.0
	beam.spot_angle = 33.0
	beam.hide()
	fork.add_child(beam)
	motor.position.y = 0.48
	add_child(motor)
	motor.build(1)
	motor.running.volume_db = -11
	reset()

func bar(from: Vector3, to: Vector3, radius: float, color: Color) -> void:
	var direction := to - from
	var tube: MeshInstance3D = world.cylinder(frame, (from + to) / 2.0, radius, radius, direction.length(), color, 8)
	tube.quaternion = Quaternion(Vector3.UP, direction.normalized())

func make_wheel(wheel: Node3D, parent: Node3D, at: Vector3) -> void:
	wheel.position = at
	parent.add_child(wheel)
	var tire: MeshInstance3D = world.cylinder(wheel, Vector3.ZERO, 0.28, 0.28, 0.116, RUBBER, 20)
	tire.rotation.z = PI / 2
	for x in [-0.06, 0.06]:
		var hub: MeshInstance3D = world.cylinder(wheel, Vector3(x, 0, 0), 0.21, 0.21, 0.014, CHROME, 14)
		hub.rotation.z = PI / 2
		for i in 8:
			var spoke: MeshInstance3D = world.box(wheel, Vector3(x * 1.16, 0, 0), Vector3(0.014, 0.021, 0.37), DARK)
			spoke.rotation.x = TAU * i / 8.0

func reset() -> void:
	position = START
	rotation.y = PI / 2
	stop()
	beam.hide()

func stop() -> void:
	speed = 0
	steering = 0
	frame.rotation.z = 0
	fork.rotation.y = 0
	motor.silence()

func ride(dt: float, throttle: float, turn: float, brake: bool, pickup: Node3D) -> void:
	var asphalt := absf(position.x) < 5
	var limit := 15.0 if asphalt else 11.0
	steering = move_toward(steering, turn, dt * 5.5)
	if brake or throttle < 0:
		speed = move_toward(speed, 0, dt * 9.0)
	elif throttle > 0:
		speed = move_toward(speed, limit, dt * (5.2 if asphalt else 3.9))
	else:
		speed = move_toward(speed, 0, dt * 1.8)
	var angle := rotation.y - steering * clampf(speed / 2.2, 0.0, 1.0) * (1.85 - speed * 0.061) * dt
	var forward := -Vector3(sin(angle), 0, cos(angle))
	var next := position + forward * speed * dt
	var front := next + forward * 0.68
	var back := next - forward * 0.68
	if world.blocked(front, 0.36) or world.blocked(back, 0.36) or hits_pickup(front, pickup) or hits_pickup(back, pickup):
		speed = 0
	else:
		position = next
		rotation.y = angle
	frame.rotation.z = lerpf(frame.rotation.z, -steering * minf(speed * 0.027, 0.31), minf(dt * 8.0, 1))
	fork.rotation.y = -steering * 0.46
	wheel_front.rotate_x(-speed * dt / 0.28)
	wheel_rear.rotate_x(-speed * dt / 0.28)
	motor.update_motor(true, lerpf(1700, 6600, speed / 15.0), maxf(0, throttle))

func hits_pickup(at: Vector3, pickup: Node3D) -> bool:
	var local := pickup.to_local(at)
	return absf(local.x) < 1.25 and absf(local.z) < 2.68
