extends RefCounted

# Per corner, rates are divided by a quarter of the empty vehicle mass.
const GRAVITY := 9.81
const RATE := 68.0
const BUMP := 0.17
const DROOP := 0.19
var coils: Array[MeshInstance3D] = []
var lower_mounts: Array[Node3D] = []
var coil_mesh: Mesh
var vertical_acceleration := 0.0
var heavy_duty := false
var anchors := PackedVector3Array()
var hubs: Array[Node3D] = []
var road := PackedFloat32Array([0,0,0,0])
var travel := PackedFloat32Array([0,0,0,0])
var velocity := 0.0
var pitch_rate := 0.0
var roll_rate := 0.0
var contact := 1.0
# Front left, front right, rear left, rear right, in hub registration order.
var wheel_load:=PackedFloat32Array([1,1,1,1])
var last := Vector3.INF

func make_coil() -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for step in 73:
		var t := step/72.0
		var angle := t*TAU*5.25
		var radial := Vector3(cos(angle),0,sin(angle))
		for edge in 6:
			var side := TAU*edge/6.0
			var normal := radial*cos(side)+Vector3.UP*sin(side)
			surface.set_normal(normal)
			surface.add_vertex(radial*0.062+Vector3.UP*(0.012+0.976*t)+Vector3(normal.x*0.009,normal.y*0.021,normal.z*0.009))
	for step in 72:
		for edge in 6:
			var i := step*6+edge
			var n := step*6+(edge+1)%6
			for corner in [i,i+6,n,n,i+6,n+6]:
				surface.add_index(corner)
	return surface.commit()

func add_hub(hub: Node3D, world) -> void:
	hubs.append(hub)
	var anchor := hub.position
	anchors.append(anchor)
	if not coil_mesh:
		coil_mesh=make_coil()
	var coil := MeshInstance3D.new()
	hub.get_parent().add_child(coil)
	coil.mesh=coil_mesh
	coil.material_override=world.material(Color("#565c57"))
	coil.position=Vector3(anchor.x*0.76,anchor.y,anchor.z)
	coil.scale.y=0.42
	coils.append(coil)
	var foot := Node3D.new()
	hub.get_parent().add_child(foot)
	foot.position=coil.position
	world.cylinder(foot,Vector3.UP*0.095,0.036,0.036,0.19,Color("#474b45"),12)
	world.cylinder(hub.get_parent(),coil.position+Vector3.UP*0.30,0.019,0.019,0.25,Color("#aab0a6"),12)
	lower_mounts.append(foot)

func reset() -> void:
	last = Vector3.INF
	velocity = 0
	vertical_acceleration = 0
	pitch_rate = 0
	roll_rate = 0
	contact = 1
	for i in hubs.size():
		wheel_load[i]=1
		hubs[i].position = anchors[i]
		travel[i] = 0
		coils[i].position.y=anchors[i].y
		coils[i].scale.y=0.42
		lower_mounts[i].position.y=anchors[i].y

func advance(body: Node3D, dt: float, acceleration: float, lateral: float, payload: float) -> void:
	var basis_yaw := Basis(Vector3.UP,body.rotation.y)
	var relocated := last.distance_to(body.position)>4.0
	if relocated:
		reset()
	var lift := 0.0
	var pitch_moment := 0.0
	var roll_moment := 0.0
	var grounded := 0
	for i in anchors.size():
		var a := anchors[i]
		var mount := body.to_global(Vector3(a.x,0,a.z))
		var at := body.position+basis_yaw*Vector3(a.x,0,a.z)
		var height: float = preload("res://highlands.gd").height(at)
		var road_speed := 0.0 if relocated else clampf((height-road[i])/dt,-9.0,9.0)
		road[i] = height
		var compression := height-mount.y
		var wheel_speed := velocity-a.z*pitch_rate+a.x*roll_rate
		var support := 0.0
		if compression > -DROOP:
			support = maxf(0,GRAVITY+RATE*(1.22 if heavy_duty else 1.0)*compression+(13.2 if heavy_duty else 8.8)*(road_speed-wheel_speed)+maxf(0,compression-BUMP)*280.0)
			grounded += int(support>0.1)
		var load := 1.0+(2.0*payload if a.z>0 else 0.0)
		wheel_load[i]=clampf(support/(GRAVITY*load),0,1.9)
		var force := support-GRAVITY*load
		lift += force
		pitch_moment -= a.z*force
		roll_moment += a.x*force
	contact = grounded*0.25
	vertical_acceleration = lift/(4+4*payload)
	velocity += vertical_acceleration*dt
	pitch_rate += (pitch_moment/11.0+acceleration*0.17)*dt
	roll_rate += (roll_moment/3.7-lateral*0.37)*dt
	body.position.y += velocity*dt
	body.rotation.x = clampf(body.rotation.x+pitch_rate*dt,-1.0,1.0)
	body.rotation.z = clampf(body.rotation.z+roll_rate*dt,-1.0,1.0)
	for i in hubs.size():
		var a := anchors[i]
		var mount := body.to_global(Vector3(a.x,0,a.z))
		travel[i] = clampf((road[i]-mount.y)/maxf(0.35,body.transform.basis.y.y),-DROOP,BUMP)
		hubs[i].position.y = a.y+travel[i]
		coils[i].position.y=hubs[i].position.y
		coils[i].scale.y=0.42-travel[i]
		lower_mounts[i].position.y=hubs[i].position.y
	last = body.position
