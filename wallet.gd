extends RefCounted

# One cash balance. Quotes are fixed on acceptance, even across midnight.
const START := 220
const HISTORY := 24
const JOBS := preload("res://contracts.gd").LIST
var balance := START
var day := 1
var income := 0
var expenses := 0
var all_income := 0
var all_expenses := 0
var logbook: Array = []
var runs := {}
var agreed := 0

func time_of_day(clock: float) -> String:
	# In this county the sun rises at clock zero.
	var minutes := int(fposmod(clock+0.25,1.0)*1440)
	return "%02d:%02d" % [minutes/60, minutes%60]

func next_day() -> void:
	day += 1
	income = 0
	expenses = 0
	runs.clear()

func special() -> int:
	return ((day-1)*5+1)%JOBS.size()

func multiplier(index: int) -> int:
	var repeats: int = runs.get(str(index),0)
	if repeats==0 and index==special(): return 125
	return maxi(60,100-20*repeats)

func quote(index: int) -> int:
	return roundi(JOBS[index].reward*multiplier(index)*0.01)

func finish(index: int) -> void:
	runs[str(index)] = mini(2,runs.get(str(index),0)+1)

func record(change: int, reason: String, clock: float) -> bool:
	if change==0 or balance+change<0: return false
	balance+=change
	if change>0:
		income+=change
		all_income+=change
	else:
		expenses-=change
		all_expenses-=change
	logbook.push_front([day,time_of_day(clock),reason,change,balance])
	if logbook.size()>HISTORY: logbook.pop_back()
	return true

func snapshot() -> Dictionary:
	return {"day":day,"income":income,"expenses":expenses,"all_income":all_income,
		"all_expenses":all_expenses,"log":logbook,"runs":runs,"agreed":agreed}

func restore(data: Dictionary, cash: int) -> void:
	balance=maxi(0,cash)
	day=clampi(int(data.get("day",1)),1,1000000)
	income=maxi(int(data.get("income",0)),0)
	expenses=maxi(int(data.get("expenses",0)),0)
	all_income=maxi(income,int(data.get("all_income",0)))
	all_expenses=maxi(expenses,int(data.get("all_expenses",0)))
	agreed=clampi(int(data.get("agreed",0)),0,10000)
	logbook=[]
	if data.get("log") is Array:
		for row in data.log:
			if row is Array and row.size()==5 and str(row[3]).is_valid_float() and str(row[4]).is_valid_float():
				logbook.append([int(row[0]),str(row[1]).left(5),str(row[2]).left(52),int(row[3]),int(row[4])])
			if logbook.size()>=HISTORY: break
	runs={}
	if data.get("runs") is Dictionary:
		for i in JOBS.size():
			var n:=clampi(int(data.runs.get(str(i),0)),0,2)
			if n>0: runs[str(i)]=n

func statement(hud) -> void:
	hud.paragraph("За всё время    •    Получено $%d    /    Потрачено $%d    /    Итог $%+d" % [all_income,all_expenses,all_income-all_expenses])
	if logbook.is_empty():
		hud.paragraph("Здесь появятся последние 24 операции. Начальный баланс в доход не входит.")
	for row in logbook:
		var strip: HBoxContainer=hud.action_row()
		strip.add_child(hud.label("День %d   %s"%[row[0],row[1]],16,Color("#c1c9be")))
		var nameplate: Label=hud.label(row[2],17)
		nameplate.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		strip.add_child(nameplate)
		strip.add_child(hud.label(("+$" if row[3]>0 else "−$")+str(absi(row[3])),18,Color("#87e2bb") if row[3]>0 else Color("#ffa282")))
		var total: Label=hud.label(" →  $%d"%row[4],17)
		total.custom_minimum_size.x=125
		strip.add_child(total)
