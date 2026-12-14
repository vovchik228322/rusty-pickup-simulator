extends MultiMeshInstance3D

const Hills:=preload("res://highlands.gd")
const CAPACITY:=800
const WHEEL_OFFSETS:=[Vector3(-0.79,0,1.52),Vector3(0.79,0,1.52),Vector3(0,0,0.67)]
var previous:=[Vector3.INF,Vector3.INF,Vector3.INF]
var index:=0
var powder:Array[CPUParticles3D]=[]

func _ready() -> void:
	var plane:=PlaneMesh.new()
	plane.size=Vector2.ONE
	var imprint:=ShaderMaterial.new()
	imprint.shader=preload("res://assets/tyre_print.gdshader")
	plane.material=imprint
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.mesh=plane
	multimesh.instance_count=CAPACITY
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flakes:=QuadMesh.new()
	flakes.size=Vector2(0.065,0.065)
	var material:=StandardMaterial3D.new()
	material.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo=true
	flakes.material=material
	var fade:=Gradient.new()
	fade.colors=PackedColorArray([Color(0.93,0.97,1.0,0.88),Color(0.8,0.91,1.0,0.0)])
	for wheel in 3:
		var spray:=CPUParticles3D.new()
		spray.emitting=false
		spray.local_coords=false
		spray.amount=24 if wheel<2 else 12
		spray.lifetime=0.46
		spray.mesh=flakes
		spray.color_ramp=fade
		spray.scale_amount_min=0.25
		spray.scale_amount_max=1.0
		spray.spread=32
		spray.gravity=Vector3.DOWN*10.0
		spray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(spray)
		powder.append(spray)
	reset()

func reset() -> void:
	multimesh.visible_instance_count=0
	index=0
	previous.fill(Vector3.INF)
	for spray in powder: spray.emitting=false

func advance(body:Node3D, bike:bool) -> void:
	var yaw:=Basis(Vector3.UP,body.rotation.y)
	for i in range(2 if bike else 0,3 if bike else 2):
		var point:Vector3=body.position+yaw*WHEEL_OFFSETS[i]
		var start:Vector3=previous[i]
		var spray:=powder[i]
		if Hills.asphalt(point) or Hills.concrete_pad(point) or Hills.dirt_lane(point) or (not bike and body.suspension.wheel_load[i+2]<0.05):
			spray.emitting=false
			previous[i]=Vector3.INF
			continue
		point.y=Hills.height(point)
		spray.emitting=absf(body.speed)>2.0
		if spray.emitting:
			var strength:=minf(1,absf(body.speed)*0.1)
			spray.position=point+Vector3.UP*0.055
			spray.direction=(yaw*Vector3(0,1,1.2*signf(body.speed))).normalized()
			spray.initial_velocity_min=0.5+strength
			spray.initial_velocity_max=1.2+strength*2.7
		var chord:=point-start
		if chord.length_squared()<0.09:
			continue
		previous[i]=point
		if not start.is_finite() or chord.length_squared()>2.25:
			continue
		# Fit each short stamp to the slope beneath the two edges of the tyre.
		var mid:Vector3=(start+point)*0.5
		var side:=Vector3.UP.cross(chord).normalized()*(0.073 if bike else 0.19)
		side.y=(Hills.height(mid+side)-Hills.height(mid-side))*0.5
		var normal:=chord.cross(side).normalized()
		var basis:=Basis(side*2.0,normal,chord*1.04)
		multimesh.set_instance_transform(index,Transform3D(basis,mid+Vector3.UP*0.018))
		index=(index+1)%CAPACITY
		if multimesh.visible_instance_count<CAPACITY:
			multimesh.visible_instance_count+=1
