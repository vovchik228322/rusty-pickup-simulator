extends RefCounted

# Stable fixture IDs are independent of node names, scene order and language.
# Gameplay submits a command against the revision it observed. Save files use
# the same snapshot that a future transport can send to a joining client.
const INITIAL := {
	"post.press": {"revision": 0, "value": 0},
	"water.pump": {"revision": 0, "value": 0}
}
var records := INITIAL.duplicate(true)

func apply(id: String, action: String, expected_revision: int) -> bool:
	if not records.has(id) or expected_revision != records[id].revision:
		return false
	var record: Dictionary = records[id]
	var next: int = record.value
	match [id, action]:
		["post.press", "stamp"]: next += 1
		["water.pump", "prime"]: next = 1
		["water.pump", "start"]:
			if next != 1:
				return false
			next = 2
		_: return false
	record.value = next
	record.revision += 1
	return true

func snapshot() -> Dictionary:
	return {"schema": 1, "objects": records.duplicate(true)}

func restore(data: Variant) -> void:
	records = INITIAL.duplicate(true)
	if not data is Dictionary or data.get("schema",0) != 1 or not data.get("objects") is Dictionary:
		return
	for id in records:
		var r = data.objects.get(id)
		if r is Dictionary and (r.get("value") is float or r.get("value") is int) and (r.get("revision") is float or r.get("revision") is int):
			records[id].revision = maxi(0,int(r.revision))
			records[id].value = clampi(int(r.value),0,2) if id == "water.pump" else maxi(0,int(r.value))
