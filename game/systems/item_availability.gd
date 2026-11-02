class_name WolfItemAvailability
extends RefCounted
## Read-only equivalent of original i.b()Z for an arbitrary inventory item.
## Native object queries write i.f[0]; UI queries must never touch that scratchpad.
var state: Dictionary
var objects: Dictionary={}
var shelter: int=3
var target: int=-1
var nearby: bool=false
var vehicle: bool=false
var special_target: bool=false
var puzzle_stage: int=0
var skull_count: int=0
var skull_limit: int=0
var can_look: bool=false

func _init(vm: WolfVM,snapshot: Dictionary) -> void:
	state=snapshot
	var cells: WMObject=vm.get_static("i","s","[S")
	var index: int=int(state.x)+int(state.y)*int(vm.get_static("i","b","B"))
	if cells!=null and index>=0 and index<cells.data.size():shelter=(int(cells.data[index])>>13)&7
	for object: Dictionary in state.objects:
		if int(object.x)==int(state.x) and int(object.y)==int(state.y) and int(object.status)>=0:
			var type: int=int(object.type)
			objects[type]=int(objects.get(type,0))|(1<<int(object.status))
	target=int(vm.get_static("i","B","I"));nearby=int(vm.get_static("i","j","Z"))!=0
	vehicle=int(vm.get_static("i","e","Z"))!=0;special_target=int(vm.get_static("i","b","Z"))!=0
	puzzle_stage=int(vm.get_static("i","x","B"));skull_count=int(vm.get_static("i","l","I"))
	var skulls: WMObject=vm.get_static("h","g","[S")
	skull_limit=skulls.data.size() if skulls!=null else 0
	var look_index: int=int(vm.get_static("i","R","I"));var look: WMObject=vm.get_static("i","t","[S")
	can_look=look!=null and look_index>=0 and look_index<look.data.size() and int(look.data[look_index])!=-1

func has_object(type: int,status: int=-1) -> bool:
	var mask: int=int(objects.get(type,0))
	return (mask&~4)!=0 if status<0 else (mask&(1<<status))!=0

func can_use(id: int,count: int) -> bool:
	var battle: bool=state.battle
	var inside: bool=state.inside
	var light: bool=state.flashlight
	if vehicle and id not in [4,3,6,9,5]:return false
	match id:
		25:return not ((target==5 or target==4) and battle and state.transformed) and ((not battle and has_object(7,0) and special_target) or battle)
		2,22:return battle and count>0 and target!=5
		17:return true
		19:return target==5 and battle and count>0
		1,8:return (battle and target!=5) or (not battle and has_object(5,0))
		20:return (nearby and count>0 and target==0) or (not battle and count>0 and has_object(0) and inside)
		14:return (nearby and count>0 and target in [1,2,3]) or (not battle and count>0 and int(state.stamina)<100 and (has_object(1,1) or (has_object(3,1) and inside)))
		24:return (nearby and count>0 and target in [4,5]) or (count>0 and light and shelter==4)
		12:return (shelter in [2,4] and count>0 and not light) or (not battle and count>0 and (has_object(1,0) or (inside and has_object(3,0))))
		3,5,6,9:return count>0 and int(state.stamina)<100
		23:return not nearby and shelter in [0,1]
		16:return shelter in [2,4] and not light
		10:return has_object(6) and not battle
		7:return light and shelter==4 and puzzle_stage==3
		13:return not battle and has_object(2)
		4:return has_object(2) and (not nearby or vehicle)
		11:return not ((battle and not inside) or count<=0 or (not has_object(1,1) and not has_object(3,1)) or skull_count>=skull_limit)
		15:return not battle and can_look
	return false
