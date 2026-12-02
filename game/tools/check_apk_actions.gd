extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func frames(n: int) -> void:
	for i in n:await process_frame
func run() -> void:
	root.size=Vector2i(1280,720)
	var w=load("res://main.tscn").instantiate()
	root.add_child(w)
	await frames(60)
	var c=w.content
	assert(not c.state.persistent)
	c.state.data.mode="free"
	c.ui.close_panel()
	c.ui.title_card.hide()
	c.opening.playing=false
	w.player.controls_locked=false
	w.interactions.mode="idle"
	var touch=w.get_node("TouchControls")
	w.player.global_position=w.activities.GARDEN+Vector3.UP*.1
	w.player.velocity=Vector3.ZERO
	await frames(5)
	touch._layout()
	assert(touch.buttons.any(func(b):return b.id=="plant"),"No nearby garden action")
	var flowers=int(w.activities.progress.flowers)
	touch.press(KEY_R)
	await frames(8)
	assert(w.activities.progress.flowers>flowers,"Touch plant did not plant")
	for i in 600:
		if not w.performance.busy:break
		await process_frame
	touch._layout()
	assert(touch.buttons.any(func(b):return b.id=="water"),"No water after planting")
	touch.press(KEY_U)
	await frames(8)
	assert(w.activities.progress.watered,"Touch water did not water")
	for i in 600:
		if not w.performance.busy:break
		await process_frame
	touch.press(KEY_O)
	await frames(8)
	assert(w.activities.photo,"Photo mode did not open")
	touch._layout()
	assert(touch.buttons.any(func(b):return b.id=="shoot") and touch.buttons.any(func(b):return b.id=="leave"),"Missing phone camera controls")
	touch.press(KEY_ENTER)
	await frames(8)
	assert(w.activities.studio.thumb.texture != null and touch.pad.visible,"Phone camera shutter did not return")
	touch.press(KEY_O)
	await frames(8)
	assert(not w.activities.photo,"Photo did not close")
	touch.panel.show()
	var outside := InputEventScreenTouch.new()
	outside.pressed = true
	outside.position = Vector2(640,360)
	touch._unhandled_input(outside)
	assert(not touch.panel.visible,"Touch outside did not dismiss more menu")
	print("APK_ACTIONS_PASS plant water photo")
	quit()
