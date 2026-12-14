extends Node3D

const Hills := preload("res://highlands.gd")
const Tyres := preload("res://tyre_dynamics.gd")
const WHEELBASE := 1.29
const GRAVITY := 9.81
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
var slider: Node3D
var brake_lens: StandardMaterial3D
var head_lens: StandardMaterial3D
var travel := Vector2.ZERO
var spring_rate := Vector2.ZERO
var last_slope := 0.0
var beam := SpotLight3D.new()
var motor := preload("res://motor_audio.gd").new()

func build(map) -> void:
	world = map
	frame = preload("res://assets/vehicles/volna.glb").instantiate()
	add_child(frame)
	var finishes:={}
	for child in frame.get_children():
		if child is MeshInstance3D:
			child.create_trimesh_collision()
			finish_parts(child,finishes)
	fork = frame.get_node("Fork")
	wheel_front = frame.get_node("Front")
	wheel_rear = frame.get_node("Rear")
	for wheel in [wheel_front,wheel_rear]:
		world.surfaces.dress_tyre(wheel,0.281)
	speed_hand = frame.get_node("BikeHand")
	slider = frame.get_node("Slider")
	slider.reparent(fork,true)
	var head: MeshInstance3D = frame.get_node("HeadLens")
	head.reparent(fork,true)
	head_lens = lens(head, Color("#ffe4aa"), 2.4)
	brake_lens = lens(frame.get_node("BrakeLens"), Color("#ff2008"), 2.0)
	beam.visibility_changed.connect(func(): head_lens.emission_enabled=beam.visible)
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

func finish_parts(piece:MeshInstance3D, finishes:Dictionary) -> void:
	for i in piece.mesh.get_surface_count():
		var base:StandardMaterial3D=piece.mesh.surface_get_material(i)
		var trim:=base.resource_name in ["Waxed canvas","Saddle vinyl"]
		if not trim and base.resource_name not in ["Lagoon enamel","Ivory enamel","Machined alloy"]:
			continue
		if not finishes.has(base):
			var mat:=ShaderMaterial.new()
			mat.shader=preload("res://assets/volna.gdshader")
			mat.set_shader_parameter("tint",base.albedo_color)
			mat.set_shader_parameter("metal",base.metallic)
			mat.set_shader_parameter("rough",base.roughness)
			mat.set_shader_parameter("soft_trim",trim)
			mat.set_shader_parameter("patina",preload("res://assets/materials/enamel_wear.png"))
			finishes[base]=mat
		piece.set_surface_override_material(i,finishes[base])

func lens(piece:MeshInstance3D, color:Color, energy:float) -> StandardMaterial3D:
	var mat:StandardMaterial3D=piece.get_active_material(0).duplicate()
	mat.emission=color
	mat.emission_energy_multiplier=energy
	piece.material_override=mat
	return mat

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
	travel=Vector2.ZERO
	spring_rate=Vector2.ZERO
	last_slope=0
	brake_lens.emission_enabled=false
	frame.transform=Transform3D.IDENTITY
	fork.rotation.y = 0
	place_wheels()
	update_dial()
	motor.silence()

func place_wheels() -> void:
	wheel_front.position.y = 0.28+travel.x
	slider.position.y = wheel_front.position.y
	wheel_rear.position.y = 0.28+travel.y
	frame.rotation.x = atan((travel.y-travel.x)/WHEELBASE)
	frame.position.y = -lerpf(travel.x,travel.y,0.62/WHEELBASE)

func suspension_step(dt:float, acceleration:float, slope:float, lateral:float) -> void:
	# Two damped springs. An uphill transition initially compresses the fork.
	var transfer:=clampf(acceleration*0.0045,-0.047,0.041)
	var target:=Vector2(-transfer,transfer*0.65)
	var bump:=clampf((slope-last_slope)*speed,-0.85,0.85)
	last_slope=slope
	spring_rate+=Vector2(bump,-bump)*0.46
	spring_rate+=((target-travel)*240.0-spring_rate*19.0)*dt
	travel=(travel+spring_rate*dt).clamp(Vector2(-0.043,-0.031),Vector2(0.059,0.034))
	place_wheels()
	var lean:=-clampf(atan(lateral/GRAVITY),-0.51,0.51)
	frame.rotation.z=lerpf(frame.rotation.z,lean,1.0-exp(-8.5*dt))

func ride(dt:float, throttle:float, turn:float, brake:bool, pickup:Node3D, wetness:=0.0) -> void:
	var forward:=Vector3.FORWARD.rotated(Vector3.UP,rotation.y)
	var profile:=Hills.wheel_profile(position,forward,WHEELBASE*0.5)
	var normal:=GRAVITY/sqrt(1.0+profile.x*profile.x)
	var grip:=normal*Tyres.coefficient(position,wetness,0.12)
	var soft:=0.0 if Hills.asphalt(position) or Hills.concrete_pad(position) else (0.32 if Hills.dirt_lane(position) else 1.0)
	var rough:=Hills.field_weight(position)*clampf(absf(profile.y)+1.9*profile.z,0,1)
	var previous:=speed
	var v:=absf(speed)
	var resistance:=0.26+0.009*v*v+soft*(0.78+0.14*v)*(1.0+0.42*wetness)+rough*(1.2+0.23*v)
	var braking:=brake or throttle*speed<0
	brake_lens.emission_enabled=braking
	steering=move_toward(steering,turn,dt*4.8)
	# Budget for turning and braking comes from the same tyre contact patch.
	var lateral_limit:=grip*(0.36 if braking else 0.69)
	var lock:=minf(0.46,atan(WHEELBASE*lateral_limit/maxf(1.0,v*v)))
	fork.rotation.y=-steering*lock
	var curvature:=tan(steering*lock)/WHEELBASE
	var available:=sqrt(maxf(0.0,grip*grip-pow(v*v*curvature,2)))
	speed-=normal*profile.x*dt
	if braking:
		speed=move_toward(speed,0,(available+resistance)*dt)
	else:
		# The centrifugal clutch is free at walking speed, power limits thrust at high speed.
		var thrust:=minf(4.65,38.0/maxf(1.0,v)) if throttle>=0 else 2.25
		if is_zero_approx(throttle):
			resistance+=0.68*smoothstep(1.5,4.0,v)
		speed+=throttle*minf(available*0.64,thrust)*dt
		speed=move_toward(speed,0,resistance*dt)
		speed=maxf(speed,-REVERSE_LIMIT)
	var angle:=rotation.y-curvature*speed*dt
	forward=Vector3.FORWARD.rotated(Vector3.UP,angle)
	var next:=position+forward*speed*dt/sqrt(1+profile.x*profile.x)
	next.y=Hills.height(next)
	var front:=next+forward*0.68
	var back:=next-forward*0.68
	if world.blocked(front,0.36) or world.blocked(back,0.36) or hits_pickup(front,pickup) or hits_pickup(back,pickup):
		speed=0
	else:
		position=next
		rotation.y=angle
		rotation.x=atan(profile.x)
		rotation.z=atan(profile.y)
	suspension_step(dt,(speed-previous)/dt,profile.x,curvature*speed*speed)
	wheel_front.rotate_x(-speed*dt/0.28)
	wheel_rear.rotate_x(-speed*dt/0.28)
	update_dial()
	motor.update_motor(true,lerpf(1700,6600,minf(1,absf(speed)/15.0)),absf(throttle))

func hits_pickup(at: Vector3, pickup: Node3D) -> bool:
	var local := pickup.to_local(at)
	return absf(local.x) < 1.25 and absf(local.z) < 2.68
