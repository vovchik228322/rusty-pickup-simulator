extends RefCounted

# A pressed cover with a rolled shoulder and rounded corners, made in one mesh.
static func cover(world, node: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var radius:=minf(size.x*0.24,size.z*0.18)
	for corner in 4:
		var sign_x:=1 if corner in [0,3] else -1
		var sign_z:=1 if corner<2 else -1
		for i in 6:
			var angle:float=(corner+i/5.0)*PI/2
			var normal:=Vector3(cos(angle),0,sin(angle))
			rim.append(Vector3(sign_x*(size.x*0.5-radius),0,sign_z*(size.z*0.5-radius))+normal*radius)
			normals.append(normal)
	var roll:=minf(0.013,size.y*0.3)
	for level in 4:
		var bend:float=[0.0,0.0,PI/4,PI/2][level]
		for i in rim.size():
			var p:=rim[i]-normals[i]*roll*(1.0-cos(bend))
			p.y=-size.y/2 if level==0 else size.y/2-roll+roll*sin(bend)
			tool.set_normal(normals[i]*cos(bend)+Vector3.UP*sin(bend))
			tool.set_uv(Vector2(p.x,p.z)*3.0+Vector2.ONE*0.5)
			tool.add_vertex(p)
	for layer in 3:
		for i in rim.size():
			var a:=layer*rim.size()+i
			var b:=layer*rim.size()+(i+1)%rim.size()
			for index in [a,b,a+rim.size(),b,b+rim.size(),a+rim.size()]:
				tool.add_index(index)
	for i in range(1,rim.size()-1):
		for index in [0,i,i+1]:
			tool.add_index(3*rim.size()+index)
	var piece:=MeshInstance3D.new()
	piece.mesh=tool.commit()
	piece.position=at
	piece.material_override=world.material(color)
	node.add_child(piece)

# Form a continuous bent pipe, including the elbows at the cylinder ports.
static func pipe(world,node: Node3D, points: PackedVector3Array, radius: float, color: Color) -> void:
	var curve:=Curve3D.new()
	curve.bake_interval=0.024
	for i in points.size():
		var a:=points[maxi(i-1,0)]
		var b:=points[mini(i+1,points.size()-1)]
		var tangent:=(b-a).normalized()
		curve.add_point(points[i],-tangent*points[i].distance_to(a)*0.25,tangent*points[i].distance_to(b)*0.25)
	var path:=curve.get_baked_points()
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side:=Vector3.FORWARD
	const SIDES:=12
	for i in path.size():
		var axis:=(path[mini(i+1,path.size()-1)]-path[maxi(i-1,0)]).normalized()
		if absf(side.dot(axis))>0.98:
			side=Vector3.UP if absf(axis.y)<0.98 else Vector3.RIGHT
		side=side.slide(axis).normalized()
		var up:=axis.cross(side).normalized()
		for j in SIDES:
			var a:=TAU*j/SIDES
			var normal:=side*cos(a)+up*sin(a)
			tool.set_normal(normal)
			tool.set_uv(Vector2(i*0.08,j/float(SIDES)))
			tool.add_vertex(path[i]+normal*radius)
			if i>0:
				var p:=i*SIDES+j
				var q:=i*SIDES+(j+1)%SIDES
				for index in [p-SIDES,p,q-SIDES,p,q,q-SIDES]:
					tool.add_index(index)
	var mesh:=MeshInstance3D.new()
	mesh.mesh=tool.commit()
	mesh.material_override=world.material(color)
	node.add_child(mesh)
