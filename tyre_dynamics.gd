extends RefCounted

# Body-frame bicycle model: forward and right are positive; positive yaw turns right.
const Hills := preload("res://highlands.gd")
const WHEELBASE := 3.04
const TRACK_HALF := 0.79
const GRAVITY := 9.81
var sideways := 0.0
var yaw_rate := 0.0
var acceleration := 0.0
var lateral_acceleration := 0.0
var scrub := 0.0
var wheel_angle := 0.0
var rear_locked := false

func reset() -> void:
	sideways=0
	yaw_rate=0
	acceleration=0
	lateral_acceleration=0
	scrub=0
	wheel_angle=0
	rear_locked=false

static func coefficient(p:Vector3, wet:float, tyre:float) -> float:
	if Hills.asphalt(p):
		var shoulder:=smoothstep(3.92,5.0,Hills.lane_offset(p))
		# The wider A/T tread helps a high-torque launch on a clear road.
		# The dry advantage disappears in slush and on the shoulder.
		var dry:=0.98+0.12*clampf((tyre-0.14)/0.54,0.0,1.0)
		return lerpf(lerpf(dry,0.70,wet),lerpf(0.66,0.50,wet)+tyre*0.10,shoulder)
	if Hills.concrete_pad(p):
		return lerpf(0.98,0.70,wet)
	if Hills.dirt_lane(p):
		return lerpf(0.76,0.54,wet)+tyre*0.095
	return lerpf(0.67,0.44,wet)+tyre*0.17

func axle_limit(center:Vector3, offset:Vector3, wet:float, tyre:float, normal:float, hits:PackedFloat32Array, first:int) -> float:
	# Axle transfer already sets normal. Split it by spring load and reduce
	# contact on crests rather than counting a nearly airborne tyre as fully loaded.
	var left:=hits[first]
	var right:=hits[first+1]
	var total:=left+right
	var weighted:=coefficient(center-offset,wet,tyre)*left+coefficient(center+offset,wet,tyre)*right
	return normal*weighted/maxf(1.0,total)

func corner_force(required:float, total:float, longitudinal:float) -> float:
	var remaining:=sqrt(maxf(0,total*total-longitudinal*longitudinal))
	return clampf(required,-remaining,remaining)

func step(body, dt:float, throttle:float, pedal:bool, handbrake:bool, torque:float, tyres:float, limit:float, brakes:float, wet:float, profile:Vector3, resistance:float, engine_on:bool) -> float:
	var u:float=body.speed
	var mass:=1.0+float(body.payload)
	var front_share:=0.55/mass
	var lf:=WHEELBASE*(1.0-front_share)
	var lr:=WHEELBASE*front_share
	var forward:=Vector3.FORWARD.rotated(Vector3.UP,body.rotation.y)
	var half_track:=Vector3(-forward.z,0,forward.x)*TRACK_HALF
	var normal:=GRAVITY/sqrt(1.0+profile.x*profile.x)
	normal*=clampf(1.0+body.suspension.vertical_acceleration/GRAVITY,0.0,1.15)
	var load_front:=clampf(front_share-0.64*acceleration/(GRAVITY*WHEELBASE),0.16,0.84)
	var front:=axle_limit(body.position+forward*1.52,half_track,wet,tyres,normal*load_front,body.suspension.wheel_load,0)
	var rear:=axle_limit(body.position-forward*1.52,half_track,wet,tyres,normal*(1-load_front),body.suspension.wheel_load,2)
	# Keyboard input spans the parking lock at low speed. On the highway,
	# scale it by achievable cornering acceleration, with allowance for tyre slip.
	var road_lock:=minf(0.53,atan(WHEELBASE*7.7/maxf(u*u,1.0))+0.031)
	wheel_angle=body.steering*road_lock
	var denom:=maxf(absf(u),3.6)
	var slip_front:=(u*tan(wheel_angle)-sideways-lf*yaw_rate)/denom
	var slip_rear:=(-sideways+lr*yaw_rate)/denom
	var front_request:=slip_front*108.0*front_share
	var rear_request:=slip_rear*148.0*(1.0-front_share)
	# Resolve combined slip before applying drive torque. The rear tyre retains
	# its cornering force as the driver rolls onto the throttle during a turn.
	var front_braking:=corner_force(front,front,minf(absf(front_request),front*0.78))
	var rear_braking:=corner_force(rear,rear,minf(absf(rear_request),rear*0.90))
	var grade:=GRAVITY*profile.x/sqrt(1+profile.x*profile.x)
	var fx_front:=0.0
	var fx_rear:=0.0
	var out:=u-grade*dt
	rear_locked=false
	if pedal or handbrake:
		# Brake torque is fixed by the hardware. Available tyre force varies with axle load.
		var capacity:=0.84*brakes/mass
		fx_front=minf(front_braking,0.67*capacity) if pedal else 0.0
		fx_rear=minf(rear,capacity*0.62) if handbrake else minf(rear_braking,capacity*0.33)
		rear_locked=handbrake and fx_rear>=rear
		out=move_toward(out,0.0,(fx_front+fx_rear+resistance)*dt)
	else:
		var ceiling:=limit if throttle>=0 else 6.5
		var engine_force:=throttle*torque*(1.0-smoothstep(ceiling*0.97,ceiling*1.04,absf(u)))/mass
		if engine_on and is_zero_approx(throttle):
			engine_force=-signf(u)*smoothstep(1.8,5.0,absf(u))*minf(1.05,1.1*absf(u)/maxf(ceiling,1.0))/mass
		fx_rear=clampf(engine_force,-rear_braking,rear_braking)
		out=move_toward(out+fx_rear*dt,0.0,resistance*dt)
	acceleration=move_toward(acceleration,(out-u)/dt,48*dt)
	var fy_front:=corner_force(front_request,front,fx_front)
	var fy_rear:=corner_force(rear_request,rear,fx_rear)
	lateral_acceleration=fy_front+fy_rear
	var turn_accel:float=(lf*fy_front-lr*fy_rear)/(2.05+0.65*body.payload)
	yaw_rate+=turn_accel*dt
	# Below walking pace the rolling constraint avoids oscillating slip angles.
	var low:=(1.0-smoothstep(1.3,3.8,absf(out)))*clampf(body.suspension.contact,0,1)
	yaw_rate=lerpf(yaw_rate,out*tan(wheel_angle)/WHEELBASE,low)
	var angle:=yaw_rate*dt
	var v:=sideways+(lateral_acceleration-GRAVITY*profile.y*smoothstep(0.2,3,absf(u)))*dt
	sideways=lerpf(v*cos(angle)-out*sin(angle),yaw_rate*lr,low)
	out=out*cos(angle)+v*sin(angle)
	scrub=clampf(maxf(absf(slip_front),absf(slip_rear))*smoothstep(2,8,absf(u)),0,1)
	return out
