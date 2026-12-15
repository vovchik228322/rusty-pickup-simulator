extends Node3D

# Render only visible glass, on a separate layer so mirrors never see one another.
const GLASS_LAYER:=20
const SIZES:=[Vector2i(336,96),Vector2i(224,144),Vector2i(224,144)]
var views:Array[SubViewport]=[]
var eyes:Array[Camera3D]=[]
var panes:Array[MeshInstance3D]=[]
var timers:=PackedFloat32Array([0.0,0.0,0.0])
var active:=[false,false,false]
var last_frame:=-1
var next_eye:=0

func build(truck,world) -> void:
	var stem:MeshInstance3D=world.box(self,Vector3(-0.11,1.905,-0.485),Vector3(0.023,0.12,0.04),Color("#353837"))
	stem.rotation.x=-0.30
	add_mirror(self,Vector3(-0.11,1.824,-0.427),-0.29,Vector2(0.326,0.093),world)
	for side in [-1,1]:
		var parent:Node3D=truck.door if side<0 else self
		var point:=Vector3(side*1.11,1.54,-0.466)
		add_mirror(parent,parent.to_local(truck.to_global(point)),0.34 if side<0 else -0.55,Vector2(0.20,0.13),world)

func add_mirror(parent:Node3D, at:Vector3, yaw:float, dimensions:Vector2,world) -> void:
	var index:=views.size()
	var frame:=Node3D.new()
	parent.add_child(frame)
	frame.position=at
	frame.rotation.y=yaw
	var casing:MeshInstance3D=world.box(frame,Vector3(0,0,-0.022),Vector3(dimensions.x+0.022,dimensions.y+0.018,0.042),Color("#212726"))
	casing.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pane:=MeshInstance3D.new()
	var shape:=QuadMesh.new()
	shape.size=dimensions
	pane.mesh=shape
	pane.layers=1<<(GLASS_LAYER-1)
	pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	frame.add_child(pane)
	panes.append(pane)

	var view:=SubViewport.new()
	view.size=SIZES[index]
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	view.positional_shadow_atlas_size=0
	view.mesh_lod_threshold=3.0
	view.gui_disable_input=true
	view.audio_listener_enable_3d=false
	add_child(view)
	views.append(view)
	var eye:=Camera3D.new()
	eye.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	view.add_child(eye)
	eyes.append(eye)
	eye.set_cull_mask_value(GLASS_LAYER,false)
	eye.far=165.0
	eye.near=0.07
	eye.fov=21.5 if index==0 else 39.0
	eye.current=true
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://assets/mirror.gdshader")
	mat.set_shader_parameter("rear_view",view.get_texture())
	mat.set_shader_parameter("aspect",dimensions.aspect())
	pane.material_override=mat

func update(driver:Camera3D,dt:float) -> void:
	var nearby:=global_position.distance_squared_to(driver.global_position)<25.0
	if not nearby and not active.has(true): return
	# Camera3D.unproject_position can use the previous interpolated render pose.
	# Project the glass and driver in the same simulation step after a fast turn.
	var screen:=driver.get_viewport().get_visible_rect().size
	var margin:=Vector2.ONE+Vector2(160,160)/screen
	var clip:=driver.get_camera_projection()*Projection(driver.global_transform.affine_inverse())
	# Several physics steps may run before one render. Spread the expensive
	# secondary views across frames and rotate priority even below 30 FPS.
	var frame:=Engine.get_process_frames()
	var start:=next_eye
	for offset in views.size():
		var i:=(start+offset)%views.size()
		var glass:=panes[i]
		var at:=glass.global_position
		var p:=clip*Vector4(at.x,at.y,at.z,1.0)
		var visible_now:=(nearby and glass.global_basis.z.dot(driver.global_position-at)>0.0
			and p.w>0 and absf(p.x)<p.w*margin.x and absf(p.y)<p.w*margin.y)
		var changed:bool=active[i]!=visible_now
		if changed:
			active[i]=visible_now
			glass.material_override.set_shader_parameter("active",visible_now)
			timers[i]=0.0
		if not visible_now:
			views[i].render_target_update_mode=SubViewport.UPDATE_DISABLED
			continue
		timers[i]-=dt
		if timers[i]>0.0 or (frame==last_frame and not changed and dt<0.08): continue
		last_frame=frame
		next_eye=(i+1)%views.size()
		# A fixed optical axis for each mirror remains stable during free look.
		var eye:=eyes[i]
		if i==0:
			eye.global_position=to_global(Vector3(-0.03,1.685,0.756))
			eye.look_at(eye.global_position+global_basis*Vector3(0,-0.11,1),global_basis.y)
		else:
			var side:float=-1 if i==1 else 1
			var mount:=glass.get_parent_node_3d().get_parent_node_3d()
			eye.global_position=at+mount.global_basis.z*0.055
			eye.look_at(eye.global_position+mount.global_basis*Vector3(side*0.31,-0.16,1),mount.global_basis.y)
		views[i].render_target_update_mode=SubViewport.UPDATE_ONCE
		timers[i]=maxf(0.0,timers[i]+1.0/(24.0 if i==0 else 18.0))
