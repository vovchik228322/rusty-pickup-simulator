extends Node3D

const MODES:=["выключены","с паузой","непрерывно"]
const REST:=0.045
const ARC:=1.63
const BANDS:=48
var mode:=0
var phase:=0.0
var delay:=0.0
var moving:=false
var water:=0.0
var flow:=0.0
var motion:=0.0
var lanes:=PackedFloat32Array()
var arms:Array[Node3D]=[]
var layer:=MeshInstance3D.new()
var coating:=ShaderMaterial.new()
var sound:=AudioStreamPlayer3D.new()

func build(world) -> void:
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for id in [0,1,2,0,2,3]:
		var p:Vector3=[Vector3(-0.851,1.34,-0.792),Vector3(0.851,1.34,-0.792),Vector3(0.804,1.921,-0.515),Vector3(-0.804,1.921,-0.515)][id]
		mesh.set_uv(Vector2(p.x,(p.y-1.34)/0.90265))
		mesh.set_normal(Vector3(0,0.43,-0.903))
		mesh.add_vertex(p+Vector3(0,0.002,-0.004))
	layer.mesh=mesh.commit()
	coating.shader=preload("res://assets/windscreen_rain.gdshader")
	coating.render_priority=3
	layer.material_override=coating
	layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(layer)
	for x in [-0.13,0.67]:
		var foot:=Node3D.new()
		add_child(foot)
		foot.position=Vector3(x,1.363,-0.791)
		foot.rotation.x=atan2(0.277,0.581)
		var arm:=Node3D.new()
		foot.add_child(arm)
		arms.append(arm)
		world.box(arm,Vector3(-0.14,0,-0.013),Vector3(0.28,0.012,0.017),Color("#474d49"))
		world.box(arm,Vector3(-0.36,0,-0.017),Vector3(0.48,0.023,0.017),Color("#252d2b"))
	add_child(sound)
	sound.position=Vector3(0,1.35,-0.76)
	sound.stream=preload("res://assets/wiper14.wav")
	sound.volume_db=-17
	sound.unit_size=1.5
	restore({})

func angle() -> float:
	return REST+ARC*(0.5-0.5*cos(phase*TAU))

func restore(data:Dictionary) -> void:
	mode=clampi(int(data.get("mode",0)),0,2)
	water=clampf(data.get("water",0),0,1)
	phase=clampf(data.get("phase",0),0,1)
	flow=fposmod(float(data.get("flow",0.0)),4096.0)
	motion=0
	moving=phase>0
	delay=0
	var saved:Array=data.get("lanes",[])
	lanes.resize(BANDS)
	for i in BANDS:
		lanes[i]=clampf(saved[i],0,water) if i<saved.size() else water
	sound.stop()
	present()

func snapshot() -> Dictionary:
	return {"mode":mode,"water":water,"phase":phase,"flow":flow,"lanes":Array(lanes)}

func present() -> void:
	for arm in arms: arm.rotation.z=-angle()
	layer.visible=water>0.005
	coating.set_shader_parameter("flow",flow)
	coating.set_shader_parameter("blade_angle",angle())
	coating.set_shader_parameter("sweep",(1.0 if phase<0.5 else -1.0) if moving else 0.0)
	coating.set_shader_parameter("motion",motion)
	coating.set_shader_parameter("water",water)
	coating.set_shader_parameter("lanes",lanes)

func toggle() -> String:
	mode=(mode+1)%3
	delay=0
	return "Дворники • "+MODES[mode]

func advance(dt:float,rain:float,speed:float) -> void:
	if not moving and mode==0 and water==0 and rain==0: return
	var accumulation:=dt*(rain*(0.24+minf(absf(speed),32)*0.004)-(1-rain)*(0.032+minf(absf(speed),32)*0.0015))
	water=clampf(water+accumulation,0,1)
	for i in BANDS: lanes[i]=clampf(lanes[i]+accumulation,0,water)
	if not moving and mode!=0:
		delay-=dt
		if delay<=0:
			moving=true
			if DisplayServer.get_name()!="headless": sound.play()
	if moving:
		var old:=angle()
		var before:=phase
		phase=minf(1,phase+dt/1.26)
		var top:=REST+ARC if before<=0.5 and phase>=0.5 else maxf(old,angle())
		var lower:=clampi(floori((minf(old,angle())-REST)/ARC*(BANDS-1)),0,BANDS-1)
		var upper:=clampi(ceili((top-REST)/ARC*(BANDS-1)),0,BANDS-1)
		for i in range(lower,upper+1): lanes[i]=minf(lanes[i],0.014)
		if phase>=1:
			moving=false
			phase=0
			delay=2.2 if mode==1 else 0
	motion=minf(absf(speed)/30.0,1.0)
	flow=fposmod(flow+dt*(0.072+motion*0.10)*water,4096.0)
	present()
