extends RefCounted

# A single mesh for the branches and leaves of each variety. Foliage instances share it.
static func branch(mesh: SurfaceTool, start: Vector3, end: Vector3, width: float) -> void:
	var axis:=(end-start).normalized()
	var side:=axis.cross(Vector3.FORWARD).normalized()
	var up:=axis.cross(side)
	for i in 8:
		var a:=TAU*i/8
		var b:=TAU*(i+1)/8
		var edge:=side*cos(a)+up*sin(a)
		var next:=side*cos(b)+up*sin(b)
		for point:Vector3 in [start+edge*width,end+edge*width*0.56,start+next*width,start+next*width,end+edge*width*0.56,end+next*width*0.56]:
			mesh.set_color(Color("#665b45"))
			mesh.set_normal((edge+next).normalized())
			mesh.add_vertex(point)

static func tree(seed_value:int) -> ArrayMesh:
	var twigs:=RandomNumberGenerator.new()
	twigs.seed=seed_value
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=0.87
	mesh.set_material(mat)
	branch(mesh,Vector3.ZERO,Vector3(0.13,3.8,0.12),0.19)
	for limb in 13:
		var angle:=limb*2.4+twigs.randf_range(-0.2,0.2)
		var side:=Vector3(cos(angle),0,sin(angle))
		var base:=Vector3(0.08,1.3+limb*0.15,0.05)
		var elbow:=base+side*1.04+Vector3.UP*0.81
		var tip:=elbow+side*(1.55-limb*0.08)+Vector3.UP*twigs.randf_range(0.65,1.7)
		branch(mesh,base,elbow,0.107)
		branch(mesh,elbow,tip,0.062)
		for sprig in 4:
			var cluster:=tip+Vector3(twigs.randf_range(-0.95,0.95),twigs.randf_range(-0.18,0.86),twigs.randf_range(-0.95,0.95))
			branch(mesh,tip,cluster,0.026)
			for j in 52:
				var tilt:=twigs.randf_range(0,TAU)
				var offset:=Vector3(twigs.randf_range(-1,1),twigs.randf_range(-0.62,0.64),twigs.randf_range(-1,1))
				var p:=cluster+offset
				var along:=Vector3(cos(tilt),twigs.randf_range(-0.78,0.31),sin(tilt))*twigs.randf_range(0.19,0.35)
				var crosswise:=Vector3(-sin(tilt),0,cos(tilt))*0.105
				var shade:=clampf(0.36+0.20*offset.y+0.07*side.x+twigs.randf_range(-0.3,0.4),0,1)
				var color:=Color("#355037").lerp(Color("#9aa759"),shade)
				for v:Vector3 in [-along,crosswise,along,-along,along,-crosswise]:
					mesh.set_normal((Vector3.UP+offset*0.5).normalized())
					mesh.set_color(color)
					mesh.add_vertex(p+v)
	return mesh.commit()

static func plant(world) -> void:
	var crowns:=[tree(814),tree(2191)]
	for i in 18:
		var at:=Vector3(18+((i*19)%58),0,-52-(i%6)*14-(i/6)*3)
		if world.blocked(at,2.1): continue
		at.y=world.Hills.height(at)
		var item:=MeshInstance3D.new()
		item.mesh=crowns[i%2]
		item.position=at
		item.scale=Vector3.ONE*(0.78+0.09*(i%5))
		item.rotation.y=i*2.4
		item.visibility_range_end=270
		world.add_child(item)
		world.obstacles.append(Rect2(at.x-0.18,at.z-0.18,0.36,0.36))
