extends CanvasLayer
# Phone controls recovered from the user-provided Android 1.0.42 APK.
# Web changes are gated by the single play-device.js decision.

const STICK_RADIUS := 78.0
const LOOK_SPEED: = 0.0052
const LETTERS: = "letters"

var world: Node3D
var content
var pad: Control
var panel: PanelContainer
var stick_finger: = -1
var stick_origin: = Vector2.ZERO
var stick_at: = Vector2.ZERO
var look_finger: = -1
var buttons: Array = []
var held: = {}
var _sent: Array = []
var _running: = false
var _focus: = ""

func _ready() -> void :
	if not touch():
		set_process(false)
		set_process_input(false)
		set_process_unhandled_input(false)
		return
	content = world.content
	name = "TouchControls"
	layer = 30
	pad = Control.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.draw.connect(_draw_pad)
	add_child(pad)
	_build_panel()

func _button(id: String, label: String, key: int) -> Dictionary:
	return {"id": id, "label": label, "key": key, "at": Vector2.ZERO, "radius": 0.0, "show": false}

const ACTIONS: = {"R": ["plant", "种花", KEY_R], "U": ["water", "浇水", KEY_U], "C": ["sit", "坐下", KEY_C], "T": ["sky", "换天色", KEY_T], "X": ["chime", "风铃", KEY_X], "L": ["wish", "愿望灯", KEY_L], "K": ["stone", "打水漂", KEY_K], "V": ["flies", "萤火虫", KEY_V], "O": ["photo", "拍照", KEY_O], "F": ["lamp", "手灯", KEY_F], "G": ["wave", "招手", KEY_G]}

func _action(letter: String) -> Dictionary:
	var a: Array = ACTIONS[letter]
	var b: = _button(a[0], a[1], a[2])
	b["letter"] = letter
	return b

func _place_actions() -> Array:
	var cozy = world.get("activities")
	var letters: Array[String] = []
	if cozy:
		if cozy.near(cozy.CHAIR, 3.6): letters.append_array(["C", "T"])
		if cozy.near(cozy.GARDEN, 4.0):
			if int(cozy.progress.flowers) < 3: letters.append("R")
			if not cozy.flowers.is_empty() and not cozy.progress.watered: letters.append("U")
		if cozy.near(cozy.WATER, 4.8): letters.append("K")
		if cozy.near(cozy.TREE, 4.0): letters.append_array(["X", "L"])
		for npc in world.interactions.npcs:
			if world.player.position.distance_to(npc.position) < 6.0:
				letters.append("G")
				break
		if content.registry.has("firefly_spring") and world.player.global_position.distance_to(content.registry.position_of("firefly_spring")) < 6.0 and world.day_cycle.weights.y + world.day_cycle.weights.z >= 0.5: letters.append("V")
	var tracked: Dictionary = content.director.tracked()

	var story: bool = content.state.data.mode == "story" and not content.director.main_done()
	if story: letters.clear()

	if not tracked.is_empty() and story and not step_here(): tracked = {}
	if not tracked.is_empty():

		var asks: = String(tracked.get("title", "")) + String(tracked.get("hint", ""))
		for word in ["傍晚", "夜里", "夜晚", "天黑", "白天", "晴日", "天色"]:

			if word in asks and not "自己" in String(tracked.get("hint", "")):
				letters.push_front("T")
				break
		var hint: = " " + String(tracked.get("hint", "")) + " "
		for letter in ACTIONS:
			var at: = hint.find(letter)
			while at >= 0:
				if not _is_latin(hint[at - 1]) and not _is_latin(hint[at + 1]):
					letters.append(letter)
					break
				at = hint.find(letter, at + 1)
	var out: Array = []
	var seen: = {}
	for letter in letters:
		if seen.has(letter): continue
		seen[letter] = true
		out.append(_action(letter))
	return out.slice(0, 4)

func _e_words() -> String:
	if String(content.examine_target) != "":
		return String(content.examines.prompt(content.examine_entry)).trim_prefix("E").strip_edges()
	var talk_to: = String(world.interactions.active_target)
	if talk_to == "scope": return "用望远镜看星星"
	if talk_to != "":
		var line: = String(world.interactions.prompt.text)
		return "和" + line.get_slice("·", 1).strip_edges() + "交谈" if "·" in line else "交谈"
	return ""

func step_here() -> bool:
	return _on_goal(world.player.global_position, String(content.guide.target))

func _wanted_sky(cond) -> String:
	if cond is Dictionary:
		if cond.has("sky"): return String(cond.sky)
		for v in cond.values():
			var got: = _wanted_sky(v)
			if got != "": return got
	elif cond is Array:
		for v in cond:
			var got: = _wanted_sky(v)
			if got != "": return got
	return ""

func _part_done(id: String) -> bool:
	if id == "sky":
		var want: = _wanted_sky(content.director.tracked().get("done", {}))
		return want != "" and content.events.sky_name() == want
	if id == "sit": return world.scene_actions.seat_state == "seated"
	return false

func _asked_at(b: Dictionary, hint: String) -> int:
	var at: = hint.find(String(b.label))
	var letter: = String(b.get("letter", ""))
	if letter != "":
		var k: = hint.find(letter)
		while k >= 0:
			if not _is_latin(hint[k - 1]) and not _is_latin(hint[k + 1]):
				at = k if at < 0 else mini(at, k)
				break
			k = hint.find(letter, k + 1)
	return at

func _on_goal(at: Vector3, goal: String) -> bool:
	if goal == "": return true
	if not goal.begins_with("npc:") and not content.registry.has(goal.trim_prefix("loc:")): return true
	return at.distance_to(content.registry.target_position(goal)) < content.registry.target_radius(goal) + 1.6

func _is_latin(c: String) -> bool:
	return (c >= "A" and c <= "Z") or (c >= "a" and c <= "z")

func _layout() -> void :
	var size: Vector2 = pad.size
	var talk = world.interactions
	var ui = content.ui
	var scene = world.scene_actions
	var cozy = world.get("activities")
	var perf = world.get("performance")
	var mode: String = talk.mode
	var performing: bool = perf != null and perf.busy
	var ending: bool = content.ending != null and content.ending.playing
	var page: bool = ui.title_card.visible or ui.showing_card() or (content.opening != null and content.opening.playing) or _finale_open()
	var seated: bool = scene.seat_state == "seated"
	var photo: bool = cozy != null and cozy.photo
	var list: Array = []
	if page or panel.visible or ui._menu_open:
		pass
	elif photo:
		var next_filter: int = KEY_1 + (int(cozy.studio.filter) + 1) % 3
		list = [_button("shoot", "拍照", KEY_ENTER), _button("leave", "退出", KEY_O), _button("frame", "换取景", KEY_TAB), _button("filter", "滤镜", next_filter), _button("grid", "九宫格", KEY_G), _button("zoom_in", "拉近", -1), _button("zoom_out", "拉远", -2)]
	elif seated:
		list = [_button("sky", "换天色", KEY_T), _button("rise", "起身", KEY_C), _button("right", "右看", KEY_RIGHT), _button("left", "左看", KEY_LEFT), _button("photo", "拍照", KEY_O)]
	elif mode == "scope":
		list = [_button("leave_scope", "退出", KEY_ESCAPE), _button("zoom_in", "放大", -1), _button("zoom_out", "缩小", -2)]
	elif performing or ending:
		list = [_button("hurry", "继续", KEY_E)]
	elif ui.open_panel == "note":
		list = [_button("next", "下一页", KEY_E)]
	elif mode == "idle" and ui.open_panel == "" and not world.player.controls_locked:
		list = [_button("e", "互动", KEY_E), _button("jump", "跳跃", KEY_SPACE)]
		list.append_array(_place_actions())

	_focus = ""
	if mode == "idle" and not page and not photo and not seated and not performing:

		var goal: String = content.guide.target
		var talk_to: String = String(world.interactions.active_target)

		var tracked: Dictionary = content.director.tracked()
		var hint: = " " + String(tracked.get("title", "")) + String(tracked.get("hint", "")) + " "
		var best: = 1 << 20
		for b in list:
			if b.id in ["e", "jump"] or _part_done(String(b.id)): continue
			var at: = _asked_at(b, hint)
			if at < 0 and b.id == "sky": at = 1 << 19
			if at >= 0 and at < best:
				best = at
				_focus = String(b.id)
		if _focus != "": pass
		elif String(content.examine_target) != "" and _on_goal(content.examines.position_of(content.examine_entry), goal): _focus = "e"
		elif talk_to != "" and talk_to != "scope" and goal == "npc:" + talk_to: _focus = "e"
	elif seated and not page and content.state.data.mode == "story" and not content.director.main_done():

		var want: = _wanted_sky(content.director.tracked().get("done", {}))
		if want != "" and not _part_done("sky"): _focus = "sky"
		elif not step_here() or String(content.guide.target).begins_with("npc:"): _focus = "rise"
	var spots: = [Vector2(-84, -84), Vector2(-216, -68), Vector2(-84, -216), Vector2(-216, -196), Vector2(-344, -68), Vector2(-344, -196), Vector2(-472, -68)]
	for i in list.size():
		var b: Dictionary = list[i]
		var slot: Vector2 = spots[i]
		if size.x < 900.0 and i >= 4:slot = Vector2(-84.0 - (i - 4) * 132.0, -348.0)
		b.at = size + slot
		b.radius = 64.0 if i == 0 else 54.0
		b.show = true
	buttons = list

func _photo() -> bool:
	var cozy = world.get("activities")
	return cozy != null and cozy.photo

func _finale_open() -> bool:
	var ending = content.ending
	return ending != null and is_instance_valid(ending.finale_panel) and ending.finale_panel.is_visible_in_tree()

func _free() -> bool:
	var player: CharacterBody3D = world.player
	return not panel.visible and not content.ui._menu_open and not player.controls_locked and world.interactions.mode == "idle" and content.ui.open_panel == "" and not content.ui.title_card.visible

func _process(_delta: float) -> void :
	for key in _sent: _key(key, false)
	_sent.clear()
	if world == null or content == null or content.ui == null: return

	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_layout()
	if pad.size != _last_size:
		_last_size = pad.size
		_stop_stick()
		look_finger = -1
	if not _free():
		_stop_stick()
		if not _photo(): look_finger = -1
		if content.ui.title_card.visible or content.ui.open_panel != "" or world.player.controls_locked:
			panel.visible = false
	pad.queue_redraw()
	_web_diagnostics(_delta)

func _input(event: InputEvent) -> void :
	if world == null or content == null or content.ui == null: return
	if event is InputEventScreenTouch:
		if event.pressed:
			var b: = _button_at(event.position)
			if not b.is_empty():
				_press(b, event.index)
				get_viewport().set_input_as_handled()
		else:
			held.erase(event.index)
			if event.index == stick_finger: _stop_stick()
			if event.index == look_finger: look_finger = -1
	elif event is InputEventScreenDrag:
		if event.index == stick_finger:
			stick_at = event.position
			_apply_stick()
			get_viewport().set_input_as_handled()
		elif event.index == look_finger and _photo():
			if world.activities.studio.glide:world.activities.studio.glide.kill()
			var lens: Camera3D = world.activities.photo_camera
			lens.rotation.y -= event.relative.x * LOOK_SPEED * 0.6
			lens.rotation.x = clampf(lens.rotation.x - event.relative.y * LOOK_SPEED * 0.6, -1.2, 0.6)
			get_viewport().set_input_as_handled()
		elif event.index == look_finger:
			var player: CharacterBody3D = world.player
			player.cam_yaw -= event.relative.x * LOOK_SPEED
			player.cam_pitch = clampf(player.cam_pitch - event.relative.y * LOOK_SPEED, -1.25, 0.4)
			get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void :
	if not event is InputEventScreenTouch or not event.pressed: return
	if _photo():
		if look_finger < 0: look_finger = event.index
		return
	if panel.visible:
		panel.visible = false
		return
	if not _free(): return
	if event.position.x < pad.size.x * 0.45:
		if stick_finger < 0:
			stick_finger = event.index
			stick_origin = event.position
			stick_at = event.position
	elif look_finger < 0:
		look_finger = event.index

func _button_at(at: Vector2) -> Dictionary:
	for b in buttons:
		if b.show and at.distance_to(b.at) <= float(b.radius) + 10.0: return b
	return {}

func _press(b: Dictionary, finger: int) -> void :
	held[finger] = b.id
	if int(b.key) < 0:
		_wheel(MOUSE_BUTTON_WHEEL_UP if int(b.key) == -1 else MOUSE_BUTTON_WHEEL_DOWN)
		return
	press(int(b.key))

func press(key: int) -> void :

	get_viewport().gui_release_focus()
	if key == KEY_SPACE and not world.player.controls_locked:world.player.jump()
	_key(key, true)
	_sent.append(key)

func _key(key: int, pressed: bool) -> void :
	var ev: = InputEventKey.new()
	ev.physical_keycode = key as Key
	ev.keycode = key as Key
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _wheel(button: int) -> void :
	var ev: = InputEventMouseButton.new()
	ev.button_index = button as MouseButton
	ev.pressed = true
	ev.position = pad.size / 2
	Input.parse_input_event(ev)

func _apply_stick() -> void :
	var v: = (stick_at - stick_origin) / STICK_RADIUS
	if v.length() > 1.0: v = v.normalized()
	for pair in [["move_right", v.x], ["move_left", - v.x], ["move_back", v.y], ["move_forward", - v.y]]:
		if pair[1] > 0.12: Input.action_press(pair[0], pair[1])
		else: Input.action_release(pair[0])
	var run: = v.length() > 0.86
	if run != _running:
		_running = run
		if run: Input.action_press("run")
		else: Input.action_release("run")

func _stop_stick() -> void :
	if stick_finger < 0: return
	stick_finger = -1
	for action in ["move_right", "move_left", "move_back", "move_forward", "run"]: Input.action_release(action)
	_running = false

func _draw_pad() -> void :
	var font: Font = preload("res://assets/fonts/LXGWWenKai-Regular.ttf")
	if stick_finger >= 0:
		pad.draw_circle(stick_origin, STICK_RADIUS, Color(1, 1, 1, 0.12))
		pad.draw_arc(stick_origin, STICK_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.4), 2.0, true)
		var knob: = stick_origin + (stick_at - stick_origin).limit_length(STICK_RADIUS)
		pad.draw_circle(knob, 34.0, Color(1, 0.95, 0.85, 0.55))
	elif _free():

		var hint: = Vector2(150, pad.size.y - 140)
		pad.draw_arc(hint, STICK_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.22), 2.0, true)
		pad.draw_circle(hint, 30.0, Color(1, 1, 1, 0.12))
	var t: = Time.get_ticks_msec() / 1000.0

	if _focus != "e" and buttons.size() <= 2:
		for b in buttons:
			if not b.show or b.id != "e": continue
			var what: = _e_words()
			if what == "": continue
			var ew: float = font.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
			var e_at: Vector2 = b.at + Vector2( - ew / 2, - b.radius - 20.0)
			e_at.x = minf(e_at.x, pad.size.x - ew - 14.0)
			pad.draw_rect(Rect2(e_at + Vector2(-10, -26), Vector2(ew + 20, 36)), Color(0.08, 0.1, 0.2, 0.7))
			pad.draw_string(font, e_at, what, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 0.96, 0.88, 0.9))
	for b in buttons:
		if not b.show or b.id != _focus: continue
		var beat: = 0.5 + 0.5 * sin(t * 4.0)
		pad.draw_circle(b.at, b.radius + 6.0 + beat * 14.0, Color(1, 0.82, 0.35, 0.22 * (1.0 - beat) + 0.08))
		pad.draw_arc(b.at, b.radius + 8.0 + beat * 14.0, 0, TAU, 48, Color(1, 0.86, 0.45, 0.95 - beat * 0.6), 5.0, true)
		var coach = content.ui.get("coach")
		if coach != null and coach.visible: continue
		var tip: = "点这里 ▼"
		if b.id == "e" and _e_words() != "": tip = _e_words() + " ▼"
		var tw: float = font.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		var tip_at: Vector2 = b.at + Vector2( - tw / 2, - b.radius - 34.0 - beat * 6.0)
		tip_at.x = minf(tip_at.x, pad.size.x - tw - 16.0)
		var pill: = Rect2(tip_at + Vector2(-14, -32), Vector2(tw + 28, 44))
		pad.draw_rect(pill, Color(0.08, 0.1, 0.2, 0.88))
		pad.draw_rect(pill, Color(1, 0.84, 0.45, 0.95), false, 2.5)
		pad.draw_string(font, tip_at, tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("ffd76a"))
	for b in buttons:
		if not b.show: continue
		var down: bool = held.values().has(b.id)
		pad.draw_circle(b.at, b.radius, Color(0.12, 0.15, 0.25, 0.72 if down else 0.5))
		pad.draw_arc(b.at, b.radius, 0, TAU, 48, Color(1, 0.84, 0.5, 0.9), 2.5, true)
		var text: String = b.label
		var size: = 38 if text.length() == 1 else 30
		var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		pad.draw_string(font, b.at + Vector2( - w / 2, size * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color("fff4dc"))

func _build_panel() -> void :
	panel = PanelContainer.new()
	var style: = StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.15, 0.25, 0.9)
	style.border_color = Color(1, 0.84, 0.5, 0.7)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)

	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -404
	panel.offset_right = -136
	panel.offset_top = 10
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.visible = false
	add_child(panel)
	var grid: = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	panel.add_child(grid)
	var font: Font = preload("res://assets/fonts/LXGWWenKai-Regular.ttf")
	var items: = [
		["快速存档", func(): content.ui.quick_save()], ["快速载入", func(): content.ui.quick_load()],
		["载入存档", func(): content.ui.go_home(true)], ["回到首页", func(): content.ui.go_home()],
		["换天色", _sender(KEY_T)], ["手灯", _sender(KEY_F)],
		["拍照", _sender(KEY_O)], ["手记", _sender(KEY_J)],
		["音乐", _sender(KEY_M)], ["指引", _sender(KEY_Q)],
	]
	for item in items:
		var b: = Button.new()
		b.text = item[0]
		b.custom_minimum_size = Vector2(126, 52)
		b.add_theme_font_override("font", font)
		b.add_theme_font_size_override("font_size", 22)
		b.focus_mode = Control.FOCUS_NONE
		var action: Callable = item[1]
		b.pressed.connect( func():
			panel.visible = false
			action.call())
		grid.add_child(b)

func toggle_more() -> void :
	panel.visible = not panel.visible

func _sender(key: int) -> Callable:
	return func(): press(key)

# Browser integration: the APK interaction model above remains phone-only.
const WORD_ACTIONS := {"R": "种花", "U": "浇水", "K": "打水漂", "C": "坐下", "T": "换天色", "X": "风铃", "L": "愿望灯", "V": "萤火虫", "F": "手灯", "G": "招手", "O": "摄影", "J": "手记", "Q": "指引", "N": "地图", "H": "帮助", "P": "故事", "Y": "设置", "M": "音乐", "E": "互动"}
static var _press_word: RegEx

## Phone wording for texts written with keys in mind ("走近按 E", "X 拨风铃 · L 放愿望灯"):
## the quest box and the corner hints pass their text through words() before showing it.
## On a computer it returns the text untouched.
static var _touch := -1
static var _key_word: RegEx
static func touch() -> bool:
	if _touch < 0:
		var web := OS.has_feature("web") and bool(JavaScriptBridge.eval("window.starworldMobile === true"))
		_touch = 1 if web or "--touch-preview" in OS.get_cmdline_user_args() else 0
	return _touch == 1

static func words(text: String) -> String:
	if text == "" or not touch():return text
	for pair in [["按住 Shift", "把摇杆推到底"], ["按空格", "点“跳跃”"], ["滚轮变焦", "点＋或－变焦"]]:
		text = text.replace(pair[0], pair[1])
	if _press_word == null:
		_press_word = RegEx.new()
		_press_word.compile("(?:按|用) *([A-Z])(?![A-Za-z])")
	var presses := _press_word.search_all(text)
	for i in range(presses.size() - 1, -1, -1):
		var hit := presses[i]
		var key := hit.get_string(1)
		if WORD_ACTIONS.has(key):
			text = text.substr(0, hit.get_start()) + "点“" + WORD_ACTIONS[key] + "”" + text.substr(hit.get_end())
	if _key_word == null:
		_key_word = RegEx.new()
		_key_word.compile("(^|· )[A-Z] +")
	var plain := _key_word.sub(text, "$1", true)
	if plain != text:plain += "（靠近后点右侧按钮）"
	return plain.replace("地图 N", "地图").replace("（E）", "（点互动）")

var _last_size := Vector2.ZERO
var _diag_clock := 0.0
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(pad):
		_stop_stick()
		look_finger = -1
		held.clear()
		for key in _sent:_key(key, false)
		_sent.clear()

func _web_diagnostics(delta: float) -> void:
	_diag_clock += delta
	if not OS.has_feature("web") or _diag_clock < .25:return
	_diag_clock = 0.0
	var shown := {}
	for b in buttons:
		if b.show:shown[b.label] = [b.at.x, b.at.y]
	for b in content.ui.menu.find_children("*", "Button", true, false):
		if b.is_visible_in_tree():
			var at: Vector2 = b.get_global_rect().get_center()
			shown[b.text] = [at.x, at.y]
	if panel.visible:
		for b in panel.find_children("*", "Button", true, false):
			var at: Vector2 = b.get_global_rect().get_center()
			shown[b.text] = [at.x, at.y]
	var move := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	JavaScriptBridge.eval("window.starworldTouch = " + JSON.stringify({"profile":"apk-1.0.42", "controlsVisible":_free(), "menuOpen":panel.visible or content.ui._menu_open,"move":[move.x,move.y],"yaw":world.player.cam_yaw,"grounded":world.player.is_on_floor(),"jumps":world.player.jumps_completed,"joystick":[150.0,pad.size.y-140.0],"buttons":shown,"focus":_focus,"fps":Engine.get_frames_per_second()}))
