extends RefCounted

static func build(world, floor_mesh: MeshInstance3D) -> void:
	var slab:=ShaderMaterial.new()
	slab.shader=preload("res://assets/garage_slab.gdshader")
	slab.set_shader_parameter("finish",preload("res://assets/materials/garage_slab.png"))
	slab.set_shader_parameter("concrete",preload("res://assets/materials/concrete.jpg"))
	slab.set_shader_parameter("grain",preload("res://assets/materials/concrete_n.png"))
	floor_mesh.material_override=slab
	var shop:=Node3D.new()
	world.add_child(shop)
	shop.position=world.GARAGE
	var green:=Color("#4f6966")
	var edge:=Color("#9a9d8e")
	for bay in 6:
		var z:float=-2.95+bay*1.52
		for drawer in 3:
			var y:=0.22+drawer*0.26
			world.box(shop,Vector3(4.035,y,z),Vector3(0.055,0.242,1.38),green.lightened(drawer*0.018))
			world.box(shop,Vector3(3.993,y+0.052,z),Vector3(0.045,0.031,0.70),edge)
			world.box(shop,Vector3(4.000,y,z-0.44),Vector3(0.025,0.05,0.15),Color("#c5bca3"))
	var lamp_material:=StandardMaterial3D.new()
	lamp_material.albedo_color=Color("#eaf1de")
	lamp_material.emission_enabled=true
	lamp_material.emission=Color("#eaf1de")
	for z in [-2.7,2.4]:
		world.box(shop,Vector3(4.59,2.71,z),Vector3(0.41,0.105,2.40),green)
		for x in [4.47,4.68]:
			var tube:MeshInstance3D=world.cylinder(shop,Vector3(x,2.64,z),0.034,0.034,2.28,Color.WHITE,12)
			tube.rotation.x=PI/2
			tube.material_override=lamp_material
		for dz in [-0.85,0.85]:
			world.box(shop,Vector3(4.59,3.10,z+dz),Vector3(0.035,0.73,0.04),edge)
		var light:=OmniLight3D.new()
		shop.add_child(light)
		light.position=Vector3(3.85,2.55,z)
		light.light_color=Color("#f5ecd7")
		light.light_energy=1.6
		light.omni_range=6.0
	for z in [-5.62,5.63]:
		var housing:MeshInstance3D=world.box(shop,Vector3(0,3.27,z),Vector3(2.4,0.15,0.33),green)
		world.box(housing,Vector3(0,-0.085,0),Vector3(2.24,0.045,0.23),Color.WHITE).material_override=lamp_material
	preload("res://mesh_batches.gd").pack(shop)
