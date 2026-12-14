extends Node3D

var enabled := false
var avatar := Node3D.new()
var shoulder: Array[Node3D] = []
var hips: Array[Node3D] = []
var knees: Array[Node3D] = []
var excluded_truck: Array[RID] = []
var excluded_bike: Array[RID] = []
var probe := SphereShape3D.new()
var stride := 0.0
var phase := 0.0
var gait_speed:=0.0
var travel_sign:=1.0
var distance := 0.0
var previous := Vector3.INF

var chest:Node3D
var head:Node3D
var elbows:Array[Node3D]=[]
var hands:Array[Node3D]=[]
var boots:Array[Node3D]=[]
var orbit_offset:=Vector2.ZERO
const BODY_LAYER:=19
const PALM:=Vector3(0,-0.047,-0.012)

func build(game) -> void:
	add_child(avatar)
	var model:Node3D=preload("res://assets/character/mechanic.glb").instantiate()
	avatar.add_child(model)
	chest=model.get_node("Chest")
	head=chest.get_node("Head")
	for side in ["L","R"]:
		var arm:Node3D=chest.get_node("Arm"+side)
		var elbow:Node3D=arm.get_node("Forearm"+side)
		shoulder.append(arm)
		elbows.append(elbow)
		hands.append(elbow.get_node("Hand"+side))
		var thigh:Node3D=model.get_node("Pelvis/Thigh"+side)
		var knee:Node3D=thigh.get_node("Shin"+side)
		hips.append(thigh)
		knees.append(knee)
		boots.append(knee.get_node("Boot"+side))
	# Only the sleeves and gloves are visible from the seat camera.
	for piece:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if piece not in hands and piece not in elbows:
			piece.layers=1<<(BODY_LAYER-1)
	for pair in [[game.truck,excluded_truck],[game.moped,excluded_bike]]:
		for body in pair[0].find_children("*","CollisionObject3D",true,false):
			pair[1].append(body.get_rid())
	probe.radius=0.16
	avatar.hide()

# Two rigid links reach a vehicle control while the pole selects the natural bend plane.
func reach(upper:Node3D,lower:Node3D,end_local:Vector3,target:Vector3,pole:Vector3) -> void:
	var start:=upper.global_position
	var direction:=start.direction_to(target)
	var a:=lower.position.length()
	var b:=end_local.length()
	var length:=clampf(start.distance_to(target),absf(a-b)+0.0001,a+b-0.0001)
	var along:=(a*a+length*length-b*b)/(2.0*length)
	var bend:=pole.slide(direction).normalized()
	var mid:=start+direction*along+bend*sqrt(maxf(0,a*a-along*along))
	var parent:=upper.get_parent_node_3d()
	var upper_dir:=parent.global_basis.inverse()*start.direction_to(mid)
	upper.quaternion=Quaternion(lower.position.normalized(),upper_dir.normalized())
	var lower_dir:=upper.global_basis.inverse()*mid.direction_to(start+direction*length)
	lower.quaternion=Quaternion(end_local.normalized(),lower_dir.normalized())

func pose(game,on_foot:Vector3,seated:bool) -> void:
	var crouch:bool=not seated and game.down(KEY_CTRL)
	var lean:=0.0
	var run:=smoothstep(3.0,7.3,gait_speed)
	if seated:
		var frame:Node3D=game.truck if game.driving else game.moped.frame
		var seat:=Vector3(-0.43,0.98,0.075) if game.driving else Vector3(0,0.97,0.15)
		avatar.global_transform=frame.global_transform
		avatar.global_position=frame.to_global(seat-Vector3.UP*0.915)
		lean=-0.08 if game.driving else -0.48
	else:
		var dip:=0.23 if crouch else 0.0
		avatar.position=on_foot+Vector3.UP*(-dip+stride*(0.012+0.016*run)*absf(sin(phase)))
		avatar.rotation=Vector3(0,game.yaw,0)
		lean=-0.35 if crouch else -(0.045+run*0.12)*stride
	var twist:=0.065*stride*cos(phase) if not seated else 0.0
	if game.riding: twist=game.moped.fork.rotation.y*0.62
	chest.rotation=Vector3(lean,twist,0)
	head.rotation=Vector3(clampf(game.pitch*0.3-lean*0.56,-0.32,0.38),clampf(game.yaw,-0.85,0.85) if seated else 0.0,0)
	for i in 2:
		var side:=float(i*2-1)
		var swing:float=stride*sin(phase)*-side
		var basis:=avatar.global_basis
		if seated:
			var grip:Vector3
			var foot:Vector3
			if game.driving:
				var turn:float=-game.truck.steering*0.62
				var rim:=Vector3(side*0.174,0.084,0.015).rotated(Vector3.BACK,turn)
				grip=game.truck.to_global(game.truck.steering_wheel.position+rim)
				foot=game.truck.to_global(Vector3(-0.43+side*0.12,0.65,-0.33))
			else:
				grip=game.moped.fork.to_global(Vector3(side*0.281,1.02,0.316))
				foot=game.moped.frame.to_global(Vector3(side*0.195,0.451,0.095))
			reach(shoulder[i],elbows[i],hands[i].position+PALM,grip,basis*Vector3(side*0.40,-1,0.4))
			reach(hips[i],knees[i],boots[i].position,foot,basis*Vector3(side*0.13,0,-1))
			boots[i].global_basis=basis*Basis(Vector3.RIGHT,-0.12 if game.driving else 0.0)
		else:
			var airborne:bool=game.lift>0.04
			hips[i].rotation=Vector3((0.82 if crouch else 0.0)+swing*(0.52+0.30*run)+(0.22 if airborne else 0.0),0,0)
			knees[i].rotation=Vector3((-1.58 if crouch else -0.06)-maxf(0,-swing)*0.68-(0.27 if airborne else 0.0),0,0)
			boots[i].rotation=Vector3(0.73 if crouch else 0.16*maxf(0,-swing),0,0)
			shoulder[i].rotation=Vector3(0.47 if game.shop.held!=-1 else -swing*0.47+0.07,0,side*0.10)
			elbows[i].rotation=Vector3(0.87 if game.shop.held!=-1 else 0.23+0.61*run+0.19*maxf(0,-swing),0,0)

			if game.work.fishing():
				var rod:Node3D=game.work.catch_game.rod
				var grip:=rod.to_global(Vector3(side*0.03,-0.01,-0.10 if side<0 else 0.02))
				reach(shoulder[i],elbows[i],hands[i].position+PALM,grip,basis*Vector3(side*0.39,-1,0.28))

func position_camera(game, dt: float) -> void:
	var seated:bool=game.driving or game.riding
	game.camera.set_cull_mask_value(BODY_LAYER,enabled)
	if not enabled:
		avatar.visible=seated or game.work.fishing()
		if avatar.visible:
			pose(game,game.hunter.position,seated)
		distance=0
		orbit_offset=Vector2.ZERO
		previous=Vector3.INF
		return
	var on_foot: Vector3=game.hunter.position+Vector3.UP*game.lift
	var moved:=0.0
	if not seated and previous.is_finite():
		var delta:Vector3=(on_foot-previous).slide(Vector3.UP)
		moved=delta.length()
		if moved>0.0001:
			travel_sign=-1.0 if delta.dot(Vector3.FORWARD.rotated(Vector3.UP,game.yaw)) < -moved*0.35 else 1.0
		if moved>1.0:
			moved=0.0
	gait_speed=move_toward(gait_speed,moved/maxf(0.001,dt),dt*25.0)
	phase=fposmod(phase+moved*travel_sign*lerpf(4.0,2.25,smoothstep(1.7,7.4,gait_speed)),TAU)
	stride=move_toward(stride,clampf(moved/maxf(0.001,dt)/2.0,0,1),dt*8.0)
	previous=on_foot
	avatar.show()
	pose(game,on_foot,seated)
	if seated or not game.down(KEY_ALT):
		orbit_offset=orbit_offset.move_toward(Vector2.ZERO,dt*9.0)
	var eye: Vector3=game.camera.position
	var yaw: float=game.camera.rotation.y
	var orbit:=Basis.from_euler(Vector3(clampf(game.pitch+orbit_offset.y,-1.05,0.76),yaw+orbit_offset.x,0))
	var anchor:=eye
	if game.driving:
		anchor=game.truck.to_global(Vector3(0,1.53,0.33))
	elif game.riding:
		anchor=game.moped.to_global(Vector3(0,1.25,0.15))
	var arm:=orbit*Vector3(0.54 if not seated else 0.15,0.44 if not seated else 1.16,6.1 if game.driving else (3.85 if game.riding else 2.65))
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=probe
	query.transform=Transform3D(Basis.IDENTITY,anchor)
	query.motion=arm
	if seated:
		query.exclude=excluded_truck if game.driving else excluded_bike
	var space: PhysicsDirectSpaceState3D=game.get_world_3d().direct_space_state
	var fraction: float=space.cast_motion(query)[0]
	var safe:=maxf(0.02,arm.length()*fraction-0.035)
	distance=minf(safe,move_toward(distance,safe,dt*11.0)) if distance>0 else safe
	game.camera.position=anchor+arm.normalized()*distance
	game.camera.look_at(eye-orbit.z*(4.0 if seated else 2.15),Vector3.UP)
	avatar.visible=distance>0.45
