extends RefCounted
## Mirror only the active menu. Button IDs stay on the desktop.
const KEYS := {"up":KEY_UP,"down":KEY_DOWN,"left":KEY_LEFT,"right":KEY_RIGHT,
	"accept":KEY_ENTER,"back":KEY_ESCAPE,"space":KEY_SPACE,"next":KEY_TAB}
var buttons: Array[Button] = []
var revision := 0
var signature := ""

func _page(title:String, items:Array = [], special := "") -> Dictionary:
	var labels := PackedStringArray()
	var ids := PackedStringArray()
	var focus := -1
	for b:Button in items:
		if not is_instance_valid(b) or not b.is_visible_in_tree() or b.disabled: continue
		var words := b.text if not b.text.is_empty() else b.accessibility_name
		if words.is_empty() and "caption" in b: words = b.get("caption")
		if words.is_empty(): continue
		if b is CheckButton: words = ("☑ " if b.button_pressed else "☐ ") + words
		if b.has_focus(): focus = buttons.size()
		buttons.append(b)
		labels.append(words)
		ids.append(str(b.get_instance_id()))
	var fingerprint := title+special+str(ids)+str(labels)
	if fingerprint != signature:
		signature = fingerprint
		revision += 1
	return {"title":title,"items":labels,"focus":focus,"rev":revision,"special":special}

func read(game:Node) -> Dictionary:
	buttons.clear()
	var hud = game.get_node_or_null("Interface/Hud")
	if hud == null: return _page("继续")
	if hud.leave_shade.visible:
		return _page("确认离开？",[hud.cancel_leave,hud.confirm_leave])
	if is_instance_valid(hud.difficulty_picker):
		var d = hud.difficulty_picker
		return _page("本趟难度",Array(d.choices)+[d.skip,d.back])
	var t = hud.title_screen
	if is_instance_valid(t) and t.visible:
		if t._intro_active:
			return _page("又一声",[],"推门入戏" if t.stage.state == &"card" else "跳过动画")
		if t.shade.visible: return _page("操作说明",[t.shade.back])
		if t.lantern_note.visible: return _page("AI 如何入戏",[t.ai_prev,t.ai_next,t.ai_back])
		if is_instance_valid(t.settings_panel) and t.settings_panel.visible:
			var settings = t.settings_panel
			return _page("设置",[settings.bundled_button,settings.local_button,settings.api_button,settings.test_button,settings.save_button,settings.back],"下一项")
		var slots = t.slots_panel
		if is_instance_valid(slots) and slots.visible:
			if slots.pending: return _page(slots.heading.text,[slots.back,slots.replace])
			return _page(slots.heading.text,Array(slots.tickets)+[slots.back])
		return _page("主菜单",[t.start,t.alternate,t.guide,t.settings_button,t.ai_link,t.quit_button])
	var pause = hud.interval
	if pause.visible:
		if pause.playbill.visible: return _page("操作说明",[pause.playbill.back])
		if pause.achievement_book.visible: return _page("成就",[],"关闭")
		return _page(pause.heading.text,[pause.action,pause.achievements,pause.guide,pause.title_button,pause.quit_button])
	match game.mode:
		"opening": return _page("序幕",[],"应拍")
		"dialogue":
			var choices = game.get_node_or_null("Interface/PlayChoice")
			if choices and choices.visible: return _page(choices.heading.text,choices.tickets)
			return _page("对话",hud.bubble.replies)
		"ledger":
			var ledger = game.get_node_or_null("Interface/Ledger")
			if ledger and ledger.visible:
				return _page("渡口戏簿",Array(ledger.upgrades)+[ledger.journal_tab,ledger.achievement_tab,ledger.leave,ledger.return_title])
			return _page("渡口戏簿")
		"route_map","tour_map": return _page("路线")
		_: return _page("继续",[hud.action_button])

func handle(game:Node,msg:String) -> void:
	var fields := msg.split(" ")
	if fields.size() != 3 or game.mode == "playing": return
	var page := read(game)
	if fields[1] != str(revision): return
	var cmd := fields[2]
	if cmd.is_valid_int():
		var i := int(cmd)
		if i < 0 or i >= buttons.size(): return
		var b := buttons[i]
		b.grab_focus()
		if b.toggle_mode: b.button_pressed = true if b.button_group else not b.button_pressed
		b.pressed.emit()
		return
	if not KEYS.has(cmd): return
	if cmd == "back" and page.title == "主菜单": return
	if game.mode in ["route_map","tour_map"] and cmd == "accept": cmd = "back"
	if cmd == "space" and game.mode != "opening": return
	if cmd == "accept" and game.mode == "dialogue" and not buttons.is_empty():
		buttons[maxi(0,page.focus)].pressed.emit()
		return
	var viewport := game.get_viewport()
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = KEYS[cmd]
		e.physical_keycode = e.keycode
		e.pressed = down
		viewport.push_input(e,true)
