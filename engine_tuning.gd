extends RefCounted

const EngineParts := preload("res://engine_parts.gd")
const ALLOY := Color("#aab0a6")
const HOSE := Color("#272c2a")
const BLUE := Color("#426b9a")
const BRASS := Color("#a88950")
var kits := {}
var stock := {}
var world
var parts

func kit(id: int, parent: Node3D, at: Vector3, replace := false) -> Node3D:
	if replace:
		stock[id] = parent.get_children()
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	kits[id] = node
	node.hide()
	return node

func build(workshop) -> void:
	world = workshop.world
	parts = workshop.models
	var fitted: Array = workshop.fitted
	var intake := kit(0,fitted[14],Vector3.ZERO,true)
	parts.tube(intake,Vector3.ZERO,Vector3(0.20,0,-0.05),0.047,ALLOY)
	var filter: MeshInstance3D = world.cylinder(intake,Vector3(0.26,0,-0.05),0.087,0.055,0.16,Color("#9a413c"),24)
	filter.rotation.z = PI/2
	for i in 9:
		var radius := lerpf(0.056,0.087,i/8.0)
		parts.tube(intake,Vector3(0.18+i*0.018,0,-0.05),Vector3(0.185+i*0.018,0,-0.05),radius,ALLOY)
	var radiator := kit(3,fitted[12],Vector3.ZERO,true)
	world.box(radiator,Vector3.ZERO,Vector3(0.98,0.41,0.081),HOSE)
	for i in 29:
		world.box(radiator,Vector3((i-14)*0.032,0,0.048),Vector3(0.012,0.38,0.021),ALLOY)
	for y in [-0.208,0.208]:
		world.box(radiator,Vector3(0,y,0),Vector3(1.02,0.044,0.095),ALLOY)
	parts.tube(radiator,Vector3(0.39,0.15,0),Vector3(0.30,0.13,0.29),0.03,HOSE)
	var turbo := kit(4,fitted[9],Vector3(-0.15,0.015,-0.06))
	parts.ring(turbo,Vector3.ZERO,0.124,0.052,ALLOY,true)
	parts.tube(turbo,Vector3(0,0,-0.08),Vector3(0,0,0.05),0.061,HOSE)
	parts.tube(turbo,Vector3(0.04,0.083,0),Vector3(0.05,0.08,-0.26),0.043,ALLOY)
	parts.tube(turbo,Vector3(0.05,0.08,-0.26),Vector3(0.60,0.08,-0.29),0.043,ALLOY)
	parts.tube(turbo,Vector3(0.60,0.08,-0.29),Vector3(0.65,0.08,0.05),0.043,BLUE)
	var ecu := kit(6,fitted[13],Vector3(0,0.12,0.06))
	world.box(ecu,Vector3.ZERO,Vector3(0.22,0.065,0.15),BLUE)
	for i in 6:
		world.box(ecu,Vector3((i-2.5)*0.031,0.039,0),Vector3(0.011,0.018,0.12),ALLOY)
	for side in [-1,1]:
		parts.tube(ecu,Vector3(side*0.065,-0.012,-0.04),Vector3(side*0.095,-0.017,-0.15),0.009,HOSE)
	var headers := kit(7,fitted[9],Vector3.ZERO,true)
	for z in [-0.228,-0.076,0.076,0.228]:
		var elbow := Vector3(-0.06,0.09,z)
		parts.tube(headers,Vector3(0.12,0.035,z),elbow,0.029,BRASS)
		parts.tube(headers,elbow,Vector3(-0.14,-0.04,0.14+z*0.42),0.029,BRASS)
	parts.tube(headers,Vector3(-0.14,-0.04,0.02),Vector3(-0.14,-0.10,0.35),0.049,BRASS)
	var cooler := kit(8,fitted[0],Vector3(0.46,0.10,-0.34))
	world.box(cooler,Vector3.ZERO,Vector3(0.25,0.16,0.07),HOSE)
	for i in 7:
		world.box(cooler,Vector3(0,(i-3)*0.021,0),Vector3(0.28,0.009,0.091),ALLOY)
	for side in [-1,1]:
		parts.tube(cooler,Vector3(side*0.087,0.08,0),Vector3(side*0.087,0.11,0.12),0.013,BLUE)
		parts.tube(cooler,Vector3(side*0.087,0.11,0.12),Vector3(-0.24,-0.02,0.16+side*0.04),0.013,HOSE)

	var shocks := kit(9,workshop.truck,Vector3.ZERO)
	for anchor: Vector3 in workshop.truck.suspension.anchors:
		var top := Vector3(anchor.x*0.68,0.87,anchor.z)
		parts.tube(shocks,top-Vector3.UP*0.19,top,0.054,BLUE)
		parts.tube(shocks,top-Vector3.UP*0.31,top-Vector3.UP*0.19,0.024,ALLOY)

	for node in kits.values(): preload("res://mesh_batches.gd").pack(node)

func apply(installed: Array[bool]) -> void:
	for id in kits:
		kits[id].visible = installed[id]
		for piece: Node3D in stock.get(id,[]):
			if piece not in kits.values():
				piece.visible = not installed[id]
