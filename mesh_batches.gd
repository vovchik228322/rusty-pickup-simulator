extends RefCounted

# Pack only rigid decoration owned by one assembly. Mechanical pivots, labels,
# glass, collisions and pieces that are switched independently stay separate.
static func pack(root:Node3D, skip:Array=[]) -> void:
	var groups:={}
	for child in root.get_children():
		if not child is MeshInstance3D or child in skip or not child.visible or child.get_child_count()!=0:
			continue
		var part:=child as MeshInstance3D
		var material:=part.material_override as StandardMaterial3D
		if not material or material.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or not part.mesh:
			continue
		if part.mesh.get_surface_count()!=1 or part.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			continue
		var key:=[material,part.mesh is PrimitiveMesh]
		if not groups.has(key): groups[key]=[]
		groups[key].append(part)
	for key in groups:
		var pieces:Array=groups[key]
		if pieces.size()<2: continue
		var tool:=SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for piece:MeshInstance3D in pieces:
			tool.append_from(piece.mesh,0,piece.transform)
		var merged:=MeshInstance3D.new()
		merged.mesh=tool.commit()
		merged.material_override=key[0]
		root.add_child(merged)
		for piece in pieces: piece.free()

# Conservative opaque interiors. The inset prevents self-occlusion of siding,
# while the gap between separate wall sections leaves doors and windows open.
static func wall(parent:Node3D, dimensions:Vector3) -> void:
	if dimensions.length_squared()<15.0 or dimensions[dimensions.min_axis_index()]<=0.06: return
	var shape:=BoxOccluder3D.new()
	shape.size=dimensions-Vector3.ONE*0.04
	var occluder:=OccluderInstance3D.new()
	occluder.occluder=shape
	parent.add_child(occluder)
