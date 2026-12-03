extends RefCounted

# A pressed or upholstered part lofted through transverse sections (z, centre height, width, height).
static func shell(parent: Node3D, sections: Array, power: float, material: Material) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for section: Vector4 in sections:
		var ring := PackedVector3Array()
		for j in 32:
			var a := TAU*j/32.0
			ring.append(Vector3(signf(cos(a))*pow(absf(cos(a)),power)*section.z/2, section.y+signf(sin(a))*pow(absf(sin(a)),power)*section.w/2, section.x))
		rings.append(ring)
	for k in rings.size()-1:
		for j in 32:
			var n := (j+1)%32
			for idx: Vector2i in [Vector2i(k,j),Vector2i(k+1,j),Vector2i(k,n),Vector2i(k,n),Vector2i(k+1,j),Vector2i(k+1,n)]:
				surface.set_uv(Vector2(float(j if idx.y==j else j+1)/32, float(idx.x)/(rings.size()-1)))
				surface.add_vertex(rings[idx.x][idx.y])
	for k in [0,rings.size()-1]:
		var end: Vector4 = sections[k]
		for j in 32:
			var n := (j+1)%32
			for v: Vector3 in [Vector3(0,end.y,end.x),rings[k][j if k==0 else n],rings[k][n if k==0 else j]]:
				surface.set_uv(Vector2(v.x,v.y))
				surface.add_vertex(v)
	surface.generate_normals()
	var result := MeshInstance3D.new()
	result.mesh = surface.commit()
	result.material_override = material
	parent.add_child(result)
	return result

static func hoop(parent: Node3D, inner: float, outer: float, width: float, material: Material) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = inner
	torus.outer_radius = outer
	torus.rings = 48
	torus.ring_segments = 12
	var node := MeshInstance3D.new()
	node.mesh = torus
	node.scale.y = width/(outer-inner)
	node.rotation.z = PI/2
	node.material_override = material
	parent.add_child(node)
	return node
