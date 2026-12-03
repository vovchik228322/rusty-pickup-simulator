extends Node3D

const START := Vector3(11, 0, 14.0)
var speed := 0.0
var steering := 0.0
var world
var frame: Node3D
var fork: Node3D
var wheel_front: Node3D
var wheel_rear: Node3D
var speed_hand: Node3D
var beam := SpotLight3D.new()
var motor := preload("res://motor_audio.gd").new()

func build(map) -> void:
	world = map
	frame = preload("res://assets/vehicles/volna.glb").instantiate()
	add_child(frame)
	for child in frame.get_children():
		if child is MeshInstance3D:
			child.create_trimesh_collision()
	fork = frame.get_node("Fork")
	wheel_front = frame.get_node("Front")
	wheel_rear = frame.get_node("Rear")
	speed_hand = frame.get_node("BikeHand")
	wheel_front.reparent(fork,true)
	speed_hand.reparent(fork,true)
	beam.position = Vector3(0, 0.85, -0.065)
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

func update_dial() -> void:
	var angle := deg_to_rad(126 - 252 * clampf(speed * 3.6 / 60.0, 0, 1))
	speed_hand.quaternion = Quaternion(Vector3(0, 0.76, 0.65).normalized(), angle)

func reset() -> void:
	position = START
	rotation = Vector3(0,PI/2,0)
	stop()
	beam.hide()

func stop() -> void:
	speed = 0
	steering = 0
	frame.rotation.z = 0
	fork.rotation.y = 0
	update_dial()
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
		position.y = preload("res://highlands.gd").height(position)
		rotation.x = atan(preload("res://highlands.gd").grade(position,forward))
	frame.rotation.z = lerpf(frame.rotation.z, -steering * minf(speed * 0.027, 0.31), minf(dt * 8.0, 1))
	fork.rotation.y = -steering * 0.46
	wheel_front.rotate_x(-speed * dt / 0.28)
	wheel_rear.rotate_x(-speed * dt / 0.28)
	update_dial()
	motor.update_motor(true, lerpf(1700, 6600, speed / 15.0), maxf(0, throttle))

func hits_pickup(at: Vector3, pickup: Node3D) -> bool:
	var local := pickup.to_local(at)
	return absf(local.x) < 1.25 and absf(local.z) < 2.68
