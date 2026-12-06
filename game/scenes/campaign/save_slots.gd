extends RefCounted
## A manifest commits the current slot and its file together. An interrupted
## replacement may leave an unreferenced file but never publishes a half-written save.
const COUNT := 3
const Bill := preload("res://scenes/opera/opera_bill.gd")
const Achievements := preload("res://scenes/campaign/troupe_achievements.gd")

var legacy: String
var index_path: String
var manifest: ConfigFile
var active_id := 1
var loaded_path := ""
var loaded_digest := ""
var error := ""

func _init(old_path: String) -> void:
	legacy = old_path
	index_path = legacy.get_basename()+"-slots.cfg"

func _file(id: int, side: int) -> String:
	return legacy.get_basename()+"-slot%d-%s.cfg" % [id,"a" if side==0 else "b"]

func _exists(path: String) -> bool:
	return FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path)

func _side(id: int) -> int:
	return int(manifest.get_value("slots",str(id),0))

func _write(config: ConfigFile, path: String) -> bool:
	var stage := path+".%d.tmp" % OS.get_process_id()
	if config.save(stage)==OK and DirAccess.rename_absolute(stage,path)==OK:
		return true
	if FileAccess.file_exists(stage): DirAccess.remove_absolute(stage)
	error = "未能写入存档，请检查磁盘后重试"
	return false

func _acquire() -> bool:
	# Publish a nonempty directory with one atomic rename. Its PID-named marker
	# also lets another launch release a lock left by a crashed process.
	var lock := index_path+".lock"
	var pid := OS.get_process_id()
	var marker := "owner-%d" % pid
	var stage := lock+".%d-%d" % [pid,Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute(stage)!=OK:
		error = "存档目录无法写入"
		return false
	var owner := FileAccess.open(stage.path_join(marker),FileAccess.WRITE)
	if owner==null:
		DirAccess.remove_absolute(stage)
		error = "存档目录无法写入"
		return false
	owner.close()
	for attempt in 12:
		if DirAccess.rename_absolute(stage,lock)==OK: return true
		for entry in DirAccess.get_files_at(lock):
			if entry.begins_with("owner-"):
				var held_by := entry.trim_prefix("owner-").to_int()
				if held_by>0 and not OS.is_process_running(held_by):
					if DirAccess.remove_absolute(lock.path_join(entry))==OK:
						DirAccess.remove_absolute(lock)
		if attempt<11: OS.delay_msec(3)
	DirAccess.remove_absolute(stage.path_join(marker))
	DirAccess.remove_absolute(stage)
	error = "另一个游戏窗口正在写存档，请重试"
	return false

func _locked(work: Callable) -> Variant:
	if not _acquire(): return null
	var result: Variant = work.call()
	var lock := index_path+".lock"
	DirAccess.remove_absolute(lock.path_join("owner-%d" % OS.get_process_id()))
	DirAccess.remove_absolute(lock)
	return result

func _read_index() -> bool:
	var file := ConfigFile.new()
	if file.load(index_path)!=OK or file.get_value("slots","version",0)!=1:
		error = "存档目录损坏或无法读取"
		return false
	var last: Variant = file.get_value("slots","active",1)
	if not last is int or last < 1 or last > COUNT:
		error = "存档目录中的槽号无效"
		return false
	for id in range(1,COUNT+1):
		var side: Variant = file.get_value("slots",str(id),0)
		if not side is int or side not in [0,1]:
			error = "存档目录无法识别"
			return false
	manifest = file
	return true

func initialize() -> bool:
	# Readable saves can still be inspected on a disk that is currently read-only.
	if _exists(index_path): return _initialize()
	return _locked(_initialize)==true

func _initialize() -> bool:
	if not _exists(index_path):
		var initial := ConfigFile.new()
		initial.set_value("slots","version",1)
		initial.set_value("slots","active",1)
		var first := _file(1,0)
		if _exists(legacy) and not _exists(first):
			var stage := first+".%d.tmp" % OS.get_process_id()
			if DirAccess.copy_absolute(legacy,stage)!=OK or DirAccess.rename_absolute(stage,first)!=OK:
				if FileAccess.file_exists(stage): DirAccess.remove_absolute(stage)
				error = "旧戏档尚未迁入，原档已保留"
				return false
		if not _write(initial,index_path): return false
	if not _read_index(): return false
	active_id = clampi(int(manifest.get_value("slots","active",1)),1,COUNT)
	return true

func _valid(config: ConfigFile, rooms: Dictionary) -> bool:
	if config.get_value("ferry","version",0)!=1: return false
	for key in ["visits","wins","full_performances","applause","coin_training","stone_training","next_difficulty"]:
		if not config.get_value("ferry",key,0) is int: return false
	for key in ["unlocked","met_girl","reunited","overload","two_run_story","pair","pending_ledger"]:
		if not config.get_value("ferry",key,false) is bool: return false
	var ticket: Variant = config.get_value("ferry","bill",{})
	var town: Variant = config.get_value("ferry","town_checkpoint",{})
	if not ticket is Dictionary or not town is Dictionary: return false
	if not ticket.is_empty():
		for key in ["engaged","played_market"]:
			if not ticket.get(key,false) is bool: return false
		for key in ["done","blessed_act","seed","difficulty","hp","coins","last_pay","reported"]:
			if not ticket.get(key,0) is int: return false
		return Bill.new().restore(ticket)
	if not town.is_empty():
		var room := str(town.get("place",""))
		var rounds: Variant = town.get("rounds")
		for key in ["overload","pair","family","training_applied"]:
			if not town.get(key,false) is bool: return false
		for key in ["seed","difficulty","hp"]:
			if not town.get(key,0) is int: return false
		return (room=="teahouse" or (rooms.has(StringName(room)) and room!="ferry")) and rounds is Array and rounds.size()<=4 and rounds.all(func(v): return v is bool)
	return true

func inspect(id: int, rooms: Dictionary) -> Dictionary:
	var item := {"id":id,"status":"empty","phase":"empty","label":"空档","detail":"",
		"active":id==active_id,"visits":0,"applause":0,"achievement_count":0}
	if (manifest==null and not initialize()) or not _read_index():
		item.merge({"status":"corrupt","phase":"corrupt","label":"目录无法读取"},true)
		return item
	var path := _file(id,_side(id))
	if not _exists(path): return item
	var config := ConfigFile.new()
	if config.load(path)!=OK or not _valid(config,rooms):
		item.merge({"status":"corrupt","phase":"corrupt","label":"无法读取","detail":"存档损坏"},true)
		return item
	item.status = "saved"
	item.visits = config.get_value("ferry","visits",0)
	item.applause = config.get_value("ferry","applause",0)
	item.achievement_count = Achievements.restore(config.get_value("ferry","achievements",[])).size()
	var ticket: Dictionary = config.get_value("ferry","bill",{})
	var town: Dictionary = config.get_value("ferry","town_checkpoint",{})
	if not ticket.is_empty():
		var bill := Bill.new()
		bill.restore(ticket)
		item.phase = "tour"
		item.label = "河口渡口" if bill.done==3 else "戏船行头铺"
		if bill.engaged: item.label = Bill.TITLES[bill.order[bill.done]]
		item.detail = "已收 %d / 3 折" % bill.done
	elif not town.is_empty():
		item.phase = "town"
		item.label = rooms.get(StringName(town.place),"镇口茶棚")
	elif item.visits>0 or item.applause>0 or item.achievement_count>0 or config.get_value("ferry","pending_ledger",false) or config.get_value("ferry","full_performances",0)>0 or not str(config.get_value("ferry","last_settlement","")).is_empty():
		item.phase = "ferry"
		item.label = "河口渡口"
		item.detail = "待加点" if config.get_value("ferry","pending_ledger",false) else ""
	else:
		item.phase = "new"
		item.label = "尚未启程"
	return item

func _remember(id: int, path: String) -> void:
	active_id = id
	loaded_path = path
	loaded_digest = FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""
	error = ""

func select(id: int, rooms: Dictionary, persist: bool = true) -> ConfigFile:
	if manifest==null and not initialize(): return null
	if not persist: return _select(id,rooms,false)
	return _locked(_select.bind(id,rooms,true)) as ConfigFile

func _select(id: int, rooms: Dictionary, persist: bool) -> ConfigFile:
	if id < 1 or id > COUNT:
		error = "请选择已有的存档位"
		return null
	if inspect(id,rooms).status=="corrupt":
		error = "无法继续此档，可选择其他存档位"
		return null
	var file := _file(id,_side(id))
	var result := ConfigFile.new()
	if _exists(file) and (result.load(file)!=OK or not _valid(result,rooms)):
		error = "存档暂时无法读取"
		return null
	if persist and int(manifest.get_value("slots","active",1))!=id:
		manifest.set_value("slots","active",id)
		if not _write(manifest,index_path): return null
	_remember(id,file)
	return result

func create(id: int, replace: bool, grade: int) -> ConfigFile:
	if manifest==null and not initialize(): return null
	return _locked(_create.bind(id,replace,grade)) as ConfigFile

func _create(id: int, replace: bool, grade: int) -> ConfigFile:
	if id < 1 or id > COUNT or grade < 0 or grade >= Bill.DIFFICULTIES.size():
		error = "存档位或难度无效"
		return null
	if manifest==null or not _read_index(): return null
	var previous_side := _side(id)
	var previous := _file(id,previous_side)
	if _exists(previous) and not replace:
		error = "此槽已有戏档，请先确认重开"
		return null
	var side := 1-previous_side
	var fresh := ConfigFile.new()
	fresh.set_value("ferry","version",1)
	fresh.set_value("ferry","next_difficulty",grade)
	var path := _file(id,side)
	if not _write(fresh,path): return null
	manifest.set_value("slots","active",id)
	manifest.set_value("slots",str(id),side)
	if not _write(manifest,index_path):
		DirAccess.remove_absolute(path)
		return null
	_remember(id,path)
	# The old file is no longer consulted even if cleanup fails.
	if FileAccess.file_exists(previous): DirAccess.remove_absolute(previous)
	return fresh

func save(data: ConfigFile) -> bool:
	return _locked(_save.bind(data))==true

func _save(data: ConfigFile) -> bool:
	if loaded_path.is_empty() or not _read_index():
		error = "当前戏档无法写入"
		return false
	var target := _file(active_id,_side(active_id))
	var current_digest := FileAccess.get_sha256(target) if FileAccess.file_exists(target) else ""
	if target!=loaded_path or current_digest!=loaded_digest:
		error = "此戏档已变化，请从标题重新读取"
		return false
	var merged := ConfigFile.new()
	if not current_digest.is_empty() and merged.load(target)!=OK:
		error = "原档读取失败，已保留"
		return false
	for section in data.get_sections():
		for key in data.get_section_keys(section):
			merged.set_value(section,key,data.get_value(section,key))
	if not _write(merged,target): return false
	_remember(active_id,target)
	return true
