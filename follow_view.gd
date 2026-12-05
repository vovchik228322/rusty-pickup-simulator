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
var distance := 0.0
var previous := Vector3.INF

func pivot(parent: Node3D, at: Vector3) -> Node3D:
	var joint:=Node3D.new()
	parent.add_child(joint)
	joint.position=at
	return joint

func rounded(world, parent: Node3D, at: Vector3, size: Vector3, paint: Color) -> void:
	var mesh := SphereMesh.new()
	mesh.radial_segments=16
	mesh.rings=8
	var piece:=MeshInstance3D.new()
	piece.mesh=mesh
	piece.material_override=world.material(paint)
	parent.add_child(piece)
	piece.position=at
	piece.scale=size

func build(game) -> void:
	var world=game.world
	add_child(avatar)
	var shirt:=Color("#566f71")
	var denim:=Color("#424b52")
	var skin:=Color("#bc9071")
	rounded(world,avatar,Vector3(0,1.15,0),Vector3(0.48,0.65,0.31),shirt)
	world.box(avatar,Vector3(0,0.938,0),Vector3(0.37,0.076,0.25),Color("#614b3b"))
	world.box(avatar,Vector3(0,0.938,-0.139),Vector3(0.074,0.047,0.024),Color("#a8a392"))
	rounded(world,avatar,Vector3(0,1.59,0),Vector3(0.252,0.322,0.25),skin)
	rounded(world,avatar,Vector3(0,1.705,0.012),Vector3(0.272,0.175,0.27),Color("#825b43"))
	world.box(avatar,Vector3(0,1.688,-0.126),Vector3(0.235,0.029,0.154),Color("#76503a"))
	world.box(avatar,Vector3(0,1.582,-0.125),Vector3(0.043,0.048,0.035),skin)
	for side in [-1,1]:
		world.box(avatar,Vector3(side*0.054,1.62,-0.111),Vector3(0.028,0.015,0.018),Color("#393c37"))
		var arm:=pivot(avatar,Vector3(side*0.224,1.405,0))
		shoulder.append(arm)
		rounded(world,arm,Vector3(0,-0.152,0),Vector3(0.142,0.34,0.15),shirt)
		rounded(world,arm,Vector3(0,-0.364,-0.035),Vector3(0.104,0.265,0.113),skin)
		var thigh:=pivot(avatar,Vector3(side*0.115,0.925,0))
		hips.append(thigh)
		rounded(world,thigh,Vector3(0,-0.204,0),Vector3(0.192,0.45,0.214),denim)
		var shin:=pivot(thigh,Vector3(0,-0.40,0))
		knees.append(shin)
		rounded(world,shin,Vector3(0,-0.204,0),Vector3(0.155,0.431,0.169),denim)
		rounded(world,shin,Vector3(0,-0.426,-0.053),Vector3(0.172,0.161,0.285),Color("#524136"))
	for pair in [[game.truck,excluded_truck],[game.moped,excluded_bike]]:
		for body in pair[0].find_children("*","CollisionObject3D",true,false):
			pair[1].append(body.get_rid())
	probe.radius=0.16
	avatar.hide()

func position_camera(game, dt: float) -> void:
	if not enabled:
		avatar.hide()
		distance=0
		previous=Vector3.INF
		return
	var seated: bool=game.driving or game.riding
	var on_foot: Vector3=game.hunter.position+Vector3.UP*game.lift
	var moved:=0.0
	if not seated and previous.is_finite():
		moved=on_foot.slide(Vector3.UP).distance_to(previous.slide(Vector3.UP))
		if moved>1.0:
			moved=0.0
	phase+=moved*7.4
	stride=move_toward(stride,clampf(moved/maxf(0.001,dt)/2.0,0,1),dt*8.0)
	previous=on_foot
	avatar.show()
	avatar.scale=Vector3.ONE
	if seated:
		var vehicle: Node3D=game.truck if game.driving else game.moped
		var seat:=Vector3(-0.43,0.99,0.17) if game.driving else Vector3(0,0.78,0.15)
		avatar.global_transform=vehicle.global_transform
		avatar.position=vehicle.to_global(seat-Vector3.UP*0.925)
	else:
		avatar.position=on_foot
		avatar.rotation=Vector3(0,game.yaw,0)
		if game.down(KEY_CTRL):
			avatar.scale.y=0.75
	for i in 2:
		var swing:=stride*sin(phase)*(1.0 if i==0 else -1.0)
		hips[i].rotation.x=1.38 if seated else swing*0.50
		knees[i].rotation.x=-1.24 if seated else -maxf(0,-swing)*0.46
		shoulder[i].rotation.x=0.98 if seated else (0.72 if game.shop.held!=-1 else -swing*0.36)
	var eye: Vector3=game.camera.position
	var yaw: float=game.camera.rotation.y
	var orbit:=Basis.from_euler(Vector3(clampf(game.pitch,-1.05,0.76),yaw,0))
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
