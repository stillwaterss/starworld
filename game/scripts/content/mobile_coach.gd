extends CanvasLayer
# Phone controls recovered from the user-provided Android 1.0.42 APK.
# Web changes are gated by the single play-device.js decision.

var content
var step: = -1
var clock: = 0.0
var start_pos: = Vector3.ZERO
var start_yaw: = 0.0
var shade: ColorRect
var shade_mat: ShaderMaterial
var pill: PanelContainer
var words: Label
var finger: Control
var _hole: = Vector2.ZERO
var _box: = Vector2.ZERO
var _radius: = 120.0
var _done_at: = -1.0

const STEPS: = [
	["按住这里，拖动 —— 走路", "move"],
	["在屏幕右边滑动 —— 转动视角", "look"],
	["这里写着现在要做的事\n跟着地上的光点和发光的星星走", "goal"],
	["到了！点互动 —— 看看它", "e"],
]

func _ready() -> void :
	name = "Coach"
	layer = 40
	shade = ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh: = Shader.new()
	sh.code = "shader_type canvas_item;\nuniform vec2 hole = vec2(0.0);\nuniform float radius = 120.0;\nuniform vec2 half_box = vec2(0.0);   // > 0: a rounded box instead of a circle\nuniform float dim = 0.6;\nuniform vec2 size = vec2(1200.0, 540.0);\nvoid fragment() {\n\tvec2 p = UV * size;\n\tfloat d = distance(p, hole);\n\tif (half_box.x > 0.0) {\n\t\tvec2 q = abs(p - hole) - half_box;\n\t\td = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) + radius;\n\t}\n\tfloat a = smoothstep(radius, radius + 26.0, d) * dim;\n\tfloat ring = (1.0 - smoothstep(0.0, 5.0, abs(d - radius - 4.0))) * 0.9;\n\tCOLOR = mix(vec4(0.02, 0.02, 0.05, a), vec4(1.0, 0.85, 0.45, 1.0), ring);\n}\n"

	shade_mat = ShaderMaterial.new()
	shade_mat.shader = sh
	shade.material = shade_mat
	add_child(shade)
	pill = PanelContainer.new()
	var box: = StyleBoxFlat.new()
	box.bg_color = Color(0.08, 0.1, 0.2, 0.92)
	box.border_color = Color("ffd76a")
	box.set_border_width_all(3)
	box.set_corner_radius_all(18)
	box.content_margin_left = 26
	box.content_margin_right = 26
	box.content_margin_top = 14
	box.content_margin_bottom = 14
	pill.add_theme_stylebox_override("panel", box)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pill)
	words = Label.new()
	words.add_theme_font_override("font", preload("res://assets/fonts/LXGWWenKai-Regular.ttf"))
	words.add_theme_font_size_override("font_size", 34)
	words.add_theme_color_override("font_color", Color("fff4dc"))
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pill.add_child(words)
	finger = Control.new()
	finger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	finger.draw.connect(_draw_finger)
	add_child(finger)
	visible = false

func running() -> bool:
	return step >= 0 and step < STEPS.size()

func start() -> void :
	if content.state.flag("tutorial_done"): return
	step = 0
	_begin()

func _begin() -> void :
	if step >= STEPS.size():
		content.state.set_flag("tutorial_done")
		content.state.save()
		visible = false
		return
	clock = 0.0
	_done_at = -1.0
	start_pos = content.world.player.global_position
	start_yaw = content.world.player.cam_yaw
	words.text = String(STEPS[step][0])
	words.add_theme_color_override("font_color", Color("fff4dc"))

func _free() -> bool:
	var world = content.world
	var ui = content.ui
	return world.interactions.mode == "idle" and ui.open_panel == "" and not ui.title_card.visible and not ui.showing_card()\
	and not world.player.controls_locked and not (world.get("performance") and world.performance.busy)

func _process(delta: float) -> void :
	if not running():
		visible = false
		return
	var kind: = String(STEPS[step][1])
	var size: Vector2 = get_viewport().get_visible_rect().size
	_box = Vector2.ZERO
	var touch = content.world.get_node_or_null("TouchControls")

	var wanted: bool = _free() and not content.ui._menu_open and not (touch != null and touch.panel.visible) and not (kind == "e" and (String(content.examine_target) == "" or touch == null or touch._focus != "e"))
	visible = wanted
	if not wanted:

		if kind == "e" and content.world.interactions.mode == "dialogue": _next()
		return
	clock += delta
	var player: CharacterBody3D = content.world.player
	var done: = false
	match kind:
		"move":
			_hole = Vector2(150, size.y - 140)
			_radius = 118.0
			done = player.global_position.distance_to(start_pos) > 2.5
		"look":
			_hole = Vector2(size.x * 0.66, size.y * 0.48)
			_radius = 170.0
			done = absf(angle_difference(player.cam_yaw, start_yaw)) > 0.6 or clock > 12.0
		"goal":
			var chip: Control = content.ui.chip
			if is_instance_valid(chip) and chip.visible:
				var r: = chip.get_global_rect()
				_hole = r.get_center()
				_radius = 14.0
				_box = r.size * 0.5 + Vector2(4, 4)
			else:
				_hole = Vector2(size.x * 0.5, 70)
				_radius = 160.0
			done = clock > 5.5 or player.global_position.distance_to(start_pos) > 5.0
		"e":
			_hole = Vector2(size.x - 84, size.y - 84)
			if touch:
				for b in touch.buttons:
					if b.id == "e": _hole = b.at
			_radius = 78.0
			done = clock > 25.0
	shade_mat.set_shader_parameter("hole", _hole)
	shade_mat.set_shader_parameter("radius", _radius + sin(clock * 4.0) * 5.0)
	shade_mat.set_shader_parameter("size", size)
	shade_mat.set_shader_parameter("half_box", _box)
	shade_mat.set_shader_parameter("dim", 0.62 if kind != "goal" else 0.5)

	var ps: = pill.get_combined_minimum_size()
	var at: = _hole + Vector2(_radius + 30.0, - ps.y * 0.5) if _hole.x < size.x * 0.5 else _hole + Vector2( - _radius - 30.0 - ps.x, - ps.y * 0.5)
	if kind == "goal": at = Vector2(_hole.x - ps.x * 0.5, _hole.y + _box.y + 40.0)
	if kind == "e": at = Vector2(_hole.x - ps.x - _radius - 20.0, _hole.y - ps.y - 30.0)
	pill.position = at.clamp(Vector2(10, 10), size - ps - Vector2(10, 10))
	finger.queue_redraw()
	if done and _done_at < 0.0:
		_done_at = clock
		words.text = String(STEPS[step][0]).split("\n")[0] + "  ✓"
		words.add_theme_color_override("font_color", Color("b8f0a8"))
	if _done_at >= 0.0 and clock - _done_at > 0.9: _next()

func _next() -> void :
	step += 1
	_begin()

func _draw_finger() -> void :
	if not running(): return
	var kind: = String(STEPS[step][1])
	var t: = fmod(clock, 1.6) / 1.6
	var p: = _hole
	match kind:
		"move": p = _hole + Vector2(0, -1).rotated(0.5) * 60.0 * sin(t * PI)
		"look": p = _hole + Vector2(lerpf(-110.0, 110.0, 0.5 + 0.5 * sin(clock * 2.4)), 0)
		"goal": return
		"e": p = _hole + Vector2(0, -6.0 * absf(sin(clock * 5.0)))
	finger.draw_circle(p, 26.0, Color(1, 1, 1, 0.85))
	finger.draw_arc(p, 30.0, 0, TAU, 32, Color(1, 0.84, 0.4, 0.95), 4.0, true)
	if kind == "look":
		for k in [-1.0, 1.0]:
			var tip: = _hole + Vector2(k * 150.0, 0)
			finger.draw_line(tip - Vector2(k * 22.0, 14), tip, Color(1, 0.9, 0.6, 0.9), 5.0, true)
			finger.draw_line(tip - Vector2(k * 22.0, -14), tip, Color(1, 0.9, 0.6, 0.9), 5.0, true)
