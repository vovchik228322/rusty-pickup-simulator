extends Node3D

const Hills := preload("res://highlands.gd")
const REVERSE_LIMIT := 2.5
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
	for wheel in [wheel_front,wheel_rear]:
		world.surfaces.dress_tyre(wheel,0.281)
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
	var angle := deg_to_rad(126 - 252 * clampf(absf(speed) * 3.6 / 60.0, 0, 1))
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
	var asphalt := Hills.asphalt(position)
	var forward := Vector3.FORWARD.rotated(Vector3.UP,rotation.y)
	var profile := Hills.wheel_profile(position,forward,0.82)
	var field := Hills.field_weight(position)
	var roughness := field*clampf(absf(profile.y)+2.2*profile.z+0.65*absf(profile.x),0,1)
	var climb := maxf(0,profile.x*signf(throttle))*field
	var limit := (15.0 if asphalt else 11.0)/(1.0+2.8*roughness+2.6*climb)
	steering = move_toward(steering, turn, dt * 5.5)
	if brake or (throttle != 0 and speed*throttle < 0):
		speed = move_toward(speed, 0, dt * 9.0)
	elif throttle != 0:
		var target := limit if throttle > 0 else -REVERSE_LIMIT/(1.0+roughness+climb)
		var acceleration := (5.2 if asphalt else 3.9)/(1.0+roughness+climb)
		speed = move_toward(speed,target,dt*(acceleration if throttle>0 else 1.8))
	else:
		speed = move_toward(speed,0,dt*(1.8+3.0*roughness))
	var angle := rotation.y - steering * clampf(speed / 2.2, -1.0, 1.0) * (1.85 - absf(speed) * 0.061) * dt
	forward = Vector3.FORWARD.rotated(Vector3.UP,angle)
	var next := position + forward * speed * dt/sqrt(1+profile.x*profile.x)
	next.y = Hills.height(next)
	var front := next + forward * 0.68
	var back := next - forward * 0.68
	if world.blocked(front, 0.36) or world.blocked(back, 0.36) or hits_pickup(front, pickup) or hits_pickup(back, pickup):
		speed = 0
	else:
		position = next
		rotation.y = angle
		rotation.x = atan(profile.x)
		rotation.z = atan(profile.y)
	frame.rotation.z = lerpf(frame.rotation.z, -steering * clampf(speed * 0.027,-0.09,0.31), minf(dt * 8.0, 1))
	fork.rotation.y = -steering * 0.46
	wheel_front.rotate_x(-speed * dt / 0.28)
	wheel_rear.rotate_x(-speed * dt / 0.28)
	update_dial()
	motor.update_motor(true, lerpf(1700, 6600, absf(speed) / 15.0), absf(throttle))

func hits_pickup(at: Vector3, pickup: Node3D) -> bool:
	var local := pickup.to_local(at)
	return absf(local.x) < 1.25 and absf(local.z) < 2.68
