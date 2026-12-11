extends Node3D

enum { CLEAR, CLOUD, RAIN, FOG }
const NAMES := ["Ясно","Облачно","Дождь","Туман"]
# Cloud cover, rainfall and fog density for each front.
const FRONTS := [Vector3(0,0,0),Vector3(0.70,0,0.08),Vector3(1,1,0.25),Vector3(0.51,0,1.0)]
const NEXT := [[CLOUD,FOG],[RAIN,RAIN,CLEAR],[FOG,CLOUD],[CLEAR,CLOUD]]
const TRANSITION := 24.0

var target := CLEAR
var remaining := 65.0
var blend := 1.0
var origin := Vector3.ZERO
var air := Vector3.ZERO
var wetness := 0.0
var elapsed := 0.0
var roofs:=PackedVector4Array()
var rng := RandomNumberGenerator.new()
var drops := MultiMeshInstance3D.new()
var rain_mat := ShaderMaterial.new()
var patter := AudioStreamPlayer.new()
var update_in := 0.0

func build(world) -> void:
	var batch := MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=QuadMesh.new()
	batch.instance_count=1800
	var scatter:=RandomNumberGenerator.new()
	scatter.seed=1044
	for i in batch.instance_count:
		batch.set_instance_transform(i,Transform3D.IDENTITY)
		batch.set_instance_custom_data(i,Color(scatter.randf(),scatter.randf(),scatter.randf(),1))
	drops.multimesh=batch
	drops.custom_aabb=AABB(Vector3(-12,-5,-12),Vector3(24,16,24))
	drops.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain_mat.shader=preload("res://assets/county_rain.gdshader")
	for site in [[world.GARAGE,6.35,7.25],[world.store.position,6.35,5.2],[world.Sites.POST,5.4,4.0],[world.Sites.WATER,5.4,4.0],[world.GAS,5.05,5.55]]:
		var centre: Vector3=site[0]
		roofs.append(Vector4(centre.x,centre.z,site[1],site[2]))
	rain_mat.set_shader_parameter("roofs",roofs)
	drops.material_override=rain_mat
	drops.hide()
	add_child(drops)
	add_child(patter)
	patter.stream=preload("res://assets/rain_loop.wav")
	restore({})

func restore(data: Dictionary) -> void:
	patter.stop()
	drops.hide()
	rng.randomize()
	if data.has("rng"):
		rng.state=int(data.rng)
	target=clampi(int(data.get("target",CLEAR)),CLEAR,FOG)
	remaining=clampf(data.get("remaining",65.0),0,240)
	blend=clampf(data.get("blend",1.0),0,1)
	var start: Array=data.get("origin",[0,0,0])
	origin=Vector3(start[0],start[1],start[2]).clamp(Vector3.ZERO,Vector3.ONE) if start.size()==3 else FRONTS[target]
	air=origin.lerp(FRONTS[target],smoothstep(0,1,blend))
	wetness=clampf(data.get("wetness",0.0),0,1)
	elapsed=fposmod(data.get("elapsed",0.0),4096.0)
	update_in=0.0

func snapshot() -> Dictionary:
	return {"target":target,"remaining":remaining,"blend":blend,"origin":[origin.x,origin.y,origin.z],"wetness":wetness,"elapsed":elapsed,"rng":str(rng.state)}

func advance(dt: float) -> void:
	remaining-=dt
	if remaining<=0:
		origin=air
		var choices: Array=NEXT[target]
		target=choices[rng.randi_range(0,choices.size()-1)]
		blend=0
		remaining=rng.randf_range(70,150)
	blend=minf(1,blend+dt/TRANSITION)
	air=origin.lerp(FRONTS[target],smoothstep(0,1,blend))
	wetness=clampf(wetness+dt*(air.y*0.023-(1-air.y)*0.0048),0,1)
	elapsed=fposmod(elapsed+dt,4096.0)
	update_in-=dt

func under_roof(at:Vector3) -> bool:
	for roof in roofs:
		if absf(at.x-roof.x)<roof.z and absf(at.z-roof.y)<roof.w:
			return true
	return false

func render_weather(game) -> void:
	var focus: Vector3=game.camera.position
	drops.position=focus
	drops.visible=air.y>0.015
	if drops.visible:
		rain_mat.set_shader_parameter("focus",focus)
		rain_mat.set_shader_parameter("fall_time",elapsed)
		rain_mat.set_shader_parameter("pickup",game.truck.position)
		rain_mat.set_shader_parameter("heading",game.truck.rotation.y)
		rain_mat.set_shader_parameter("rainfall",air.y)
	if update_in>0:
		return
	update_in=0.35
	var world=game.world
	world.sky_material.set_shader_parameter("cloud_drift",elapsed/4096.0)
	world.sky_material.set_shader_parameter("overcast",air.x)
	world.road_material.set_shader_parameter("wetness",wetness)
	world.road_material.set_shader_parameter("rainfall",air.y)
	world.lake_material.set_shader_parameter("storm",air.y)
	rain_mat.set_shader_parameter("daylight",world.last_light)
	var listener: Vector3=game.moped.position if game.riding else game.hunter.position
	var sheltered:bool=game.driving or under_roof(listener)
	patter.volume_db=linear_to_db(maxf(0.001,air.y*(0.17 if sheltered else 0.52)))
	if drops.visible and not patter.playing:
		patter.play()
	elif not drops.visible and patter.playing:
		patter.stop()
