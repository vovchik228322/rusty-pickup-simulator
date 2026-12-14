extends RefCounted

# Kerbside stands on the main highway. Each successive fare uses a different pair.
const STOP_SPEED:=0.25
const STANDS := [
	["Посёлок",Vector3(5.5,0,-87)],["АЗС «Север»",Vector3(5.8,0,-185)],
	["Ферма",Vector3(5.6,0,-263)],["Автосервис",Vector3(-5.65,0,-119)],
	["Лесопилка",Vector3(-5.65,0,-448)],["Склад перевозок",Vector3(5.6,0,-47)]
]
const TRIPS := [Vector2i(0,2),Vector2i(1,3),Vector2i(5,4),Vector2i(2,0),Vector2i(3,5),Vector2i(4,1)]
var active:=false
var sequence:=0
var count:=0
var earnings:=0
var tip:=60

func stop_for(stage:int) -> Array:
	var pair:Vector2i=TRIPS[sequence%TRIPS.size()]
	return STANDS[pair.x if stage==0 else pair.y]

func step(stage:int) -> Array:
	var stop:=stop_for(stage)
	return [stop[1],str(stop[0])+(" • посадить пассажира" if stage==0 else " • высадить пассажира"),false,false]

func base_fare() -> int:
	var origin:Vector3=stop_for(0)[1]
	return 45+roundi(origin.distance_to(stop_for(1)[1])*0.74)

func snapshot() -> Dictionary:
	return {"active":active,"sequence":sequence,"count":count,"earnings":earnings,"tip":tip}

func restore(data:Dictionary) -> void:
	active=data.get("active",false)
	sequence=maxi(0,int(data.get("sequence",0)))%TRIPS.size()
	count=maxi(0,int(data.get("count",0)))
	earnings=maxi(0,int(data.get("earnings",0)))
	tip=clampi(int(data.get("tip",60)),0,60)
