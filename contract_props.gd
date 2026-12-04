extends Node3D

const PANES := 8
var rack := Node3D.new()
var panes: Array[MeshInstance3D] = []
var gate := Node3D.new()
var tools_case := Node3D.new()
var waiting: Node3D
var seated: Node3D
var goodbye := 0.0

func build(world, truck: Node3D, beacon: Node3D) -> void:
	truck.add_child(rack)
	rack.position = Vector3(0,0.89,1.43)
	var wood := Color("#916b48")
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.43,0.77,0.77,0.46)
	glass.roughness = 0.12
	for z in [-0.56,0.56]:
		world.box(rack,Vector3(0,0.065,z),Vector3(1.33,0.11,0.1),wood)
		for side in [-1,1]:
			var brace: MeshInstance3D = world.box(rack,Vector3(side*0.16,0.5,z),Vector3(0.08,0.96,0.09),wood)
			brace.rotation.z = side*0.29
	world.box(rack,Vector3(0,0.94,0),Vector3(0.08,0.08,1.25),wood)
	for i in PANES:
		var side := -1 if i%2==0 else 1
		var pane: MeshInstance3D = world.box(rack,Vector3(side*(0.255+0.036*(i/2)),0.56,0),Vector3(0.016,0.89,1.28),Color.WHITE)
		pane.rotation.z = side*0.29
		pane.material_override = glass
		world.box(pane,Vector3.UP*0.442,Vector3(0.024,0.015,1.28),Color("#87c8bd"))
		panes.append(pane)
	rack.hide()
	beacon.add_child(gate)
	for x in [-3.6,3.6]:
		world.box(gate,Vector3(x,0.12,0),Vector3(0.52,0.24,0.52),Color("#353c38"))
		world.box(gate,Vector3(x,1.52,0),Vector3(0.075,3.0,0.075),Color("#d2b88a"))
		for i in 4:
			world.box(gate,Vector3(x+signf(x)*0.25,2.1+i*0.24,0),Vector3(0.53,0.24,0.031),Color("#d4ab58") if i%2 else Color("#35443d"))
	beacon.add_child(tools_case)
	world.box(tools_case,Vector3(0,0.2,0),Vector3(0.54,0.37,0.31),Color("#a24631"))
	world.box(tools_case,Vector3(0,0.39,0),Vector3(0.56,0.04,0.33),Color("#453e36"))
	for x in [-0.12,0.12]:
		world.box(tools_case,Vector3(x,0.46,0),Vector3(0.034,0.12,0.036),Color("#5d6460"))
	world.box(tools_case,Vector3(0,0.51,0),Vector3(0.27,0.036,0.036),Color("#5d6460"))
	waiting = world.traffic.rider(self,Vector3.ZERO,Color("#934b43"),false)
	seated = world.traffic.rider(truck,Vector3(0.40,0.99,0.10),Color("#934b43"),true)
	for prop in [gate,tools_case,waiting,seated]:
		prop.hide()

func refresh(kind: String, stage: int, beacon: Node3D) -> void:
	gate.visible = kind == "rally"
	gate.rotation.y = PI/2 if stage >= 2 else 0
	tools_case.visible = kind == "rescue" and stage == 0
	seated.visible = kind == "taxi" and stage == 1
	waiting.visible = (kind == "taxi" and stage == 0) or goodbye > 0
	if kind == "taxi" and stage == 0:
		goodbye = 0
		waiting.position = beacon.position + Vector3(1.7,0.81,0)
		waiting.rotation.y = -PI/2

func show_glass(active: bool, intact: int) -> void:
	rack.visible = active
	for i in panes.size():
		panes[i].visible = i < intact

func leave(at: Vector3) -> void:
	waiting.position = at + Vector3.UP*0.81
	waiting.rotation.y = -PI/2
	goodbye = 5
	waiting.show()

func advance(dt: float) -> void:
	if goodbye > 0:
		waiting.position.x += dt*0.65
		goodbye -= dt
		if goodbye <= 0:
			waiting.hide()
