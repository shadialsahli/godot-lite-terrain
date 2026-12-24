@tool
extends EditorPlugin

const Terrain = preload("terrain.gd")
const GeneratorWindow = preload("generator_window.gd")
const Inspector = preload("inspector.gd")
var inspector: EditorInspectorPlugin
var terrain: Node3D
var left: VBoxContainer
var bottom: VBoxContainer
var settings_bar: HBoxContainer
var quick_textures: Array[Button] = []
var touch_buttons: Array[Button] = []
var assets: ScrollContainer
var textures_dialog: AcceptDialog
var top: HBoxContainer
var language := "ar"
var tool := 0
var shape := 0
var layer := 0
var radius := 6.0
var strength := 0.5
var target_height := 0.0
var drawing := false
var before: Dictionary
var native_touch_until := 0
var last_point := Vector3.ZERO
var buttons: Array[Button] = []
var labels: Array = []
var shape_picker: OptionButton
var height_input: SpinBox
var file_dialog: EditorFileDialog
var texture_target: Node3D
var texture_slot := -1
var texture_error: Label
var texture_buttons: Array[Button] = []
var settings_popup: AcceptDialog
var settings_grid: GridContainer
var radius_input: SpinBox
var touch_invert := false
var touch_smooth := false
var navigation := false
var last_stamp_ms := 0
var active_touch := -1
var edited_data: Array[Resource] = []
var strength_input: SpinBox
var stroke_spacing := 0.4
var distance_to_next := 0.4
var flush_elapsed := 0.0
var generator_dialog: ConfirmationDialog

func words(ar: String, en: String) -> String:
	return ar if language == "ar" else en

func _enter_tree() -> void:
	var settings := get_editor_interface().get_editor_settings()
	if settings.has_setting("lite_terrain/language"):
		language = settings.get_setting("lite_terrain/language")
	add_custom_type("LiteTerrain", "Node3D", Terrain, get_editor_interface().get_base_control().get_theme_icon("MeshInstance3D", "EditorIcons"))
	left = VBoxContainer.new()
	left.name = "LiteTerrainTools"
	var names := [["رفع / خفض", "Raise / Lower"], ["تسوية الارتفاع", "Height"], ["تنعيم", "Smooth"], ["رسم خامة", "Paint Texture"], ["رش خامة", "Spray Texture"]]
	var symbols := ["↥", "━", "≈", "▧", "⁙"]
	var keys := ["R", "H", "Shift", "B", "V"]
	var short_names := [["رفع", "Raise"], ["تسوية", "Height"], ["تنعيم", "Smooth"], ["رسم", "Paint"], ["رش", "Spray"]]
	for i in names.size():
		var button := Button.new()
		button.text = symbols[i]
		button.custom_minimum_size = Vector2(48, 40)
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(select_tool.bind(i))
		left.add_child(button)
		buttons.append(button)
		labels.append([button, names[i][0] + " (" + keys[i] + ")", names[i][1] + " (" + keys[i] + ")", "tooltip_text"])
		labels.append([button, symbols[i] + " " + short_names[i][0], symbols[i] + " " + short_names[i][1], "text"])
	add_control_to_container(CONTAINER_SPATIAL_EDITOR_SIDE_LEFT, left)
	var foliage_button := Button.new()
	foliage_button.text = "🌿"
	foliage_button.custom_minimum_size = Vector2(48, 40)
	foliage_button.toggle_mode = true
	foliage_button.pressed.connect(func():
		if is_instance_valid(terrain) and terrain.foliage_mode == 0:
			change_property(terrain, "foliage_mode", 1)
			terrain.notify_property_list_changed()
		select_tool(5))
	left.add_child(foliage_button)
	buttons.append(foliage_button)
	labels.append([foliage_button, "🌿 عشب / نباتات", "🌿 Foliage brush", "text"])
	top = HBoxContainer.new()
	var title := Label.new()
	title.text = "LiteTerrain"
	top.add_child(title)
	var languages := OptionButton.new()
	languages.add_item("العربية")
	languages.add_item("English")
	languages.selected = 0 if language == "ar" else 1
	languages.item_selected.connect(func(index: int):
		language = "ar" if index == 0 else "en"
		settings.set_setting("lite_terrain/language", language)
		translate_ui())
	top.add_child(languages)
	var assets_button := Button.new()
	assets_button.custom_minimum_size.y = 40
	labels.append([assets_button, "تعديل الصور", "Edit images", "text"])
	assets_button.pressed.connect(open_texture_editor)
	top.add_child(assets_button)
	var generator_button := Button.new()
	generator_button.custom_minimum_size.y = 40
	labels.append([generator_button, "توليد تضاريس", "Generate terrain", "text"])
	generator_button.pressed.connect(open_generator)
	top.add_child(generator_button)
	for redo in [false, true]:
		var history_button := Button.new()
		history_button.text = "↷" if redo else "↶"
		history_button.custom_minimum_size = Vector2(44, 40)
		labels.append([history_button, "إعادة" if redo else "تراجع", "Redo" if redo else "Undo", "tooltip_text"])
		history_button.pressed.connect(func():
			finish_stroke()
			if is_instance_valid(terrain):
				var history := get_undo_redo().get_history_undo_redo(get_undo_redo().get_object_history_id(terrain))
				if redo: history.redo()
				else: history.undo())
		top.add_child(history_button)
	add_control_to_container(CONTAINER_SPATIAL_EDITOR_MENU, top)
	bottom = VBoxContainer.new()
	var texture_row := HBoxContainer.new()
	bottom.add_child(texture_row)
	for i in 4:
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(72, 48)
		swatch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		swatch.toggle_mode = true
		swatch.focus_mode = Control.FOCUS_NONE
		swatch.expand_icon = true
		swatch.add_theme_constant_override("icon_max_width", 28)
		swatch.pressed.connect(select_layer.bind(i))
		texture_row.add_child(swatch)
		quick_textures.append(swatch)
	settings_bar = HBoxContainer.new()
	bottom.add_child(settings_bar)
	settings_popup = AcceptDialog.new()
	settings_popup.force_native = false
	settings_popup.min_size = Vector2i(300, 230)
	get_editor_interface().get_base_control().add_child(settings_popup)
	labels.append([settings_popup, "إعدادات الفرشاة", "Brush settings", "title"])
	settings_grid = GridContainer.new()
	settings_grid.columns = 2
	settings_popup.add_child(settings_grid)
	radius_input = add_setting("الحجم", "Radius", 1.0, 24.0, radius, func(v: float): radius = v)
	strength_input = add_setting("القوة", "Strength", 0.01, 1000.0, strength, func(v: float): strength = v)
	strength_input.allow_greater = true
	strength_input.step = 0.01
	strength_input.tooltip_text = words("حتى 1000، ويمكن إدخال قيمة أكبر يدويًا", "Up to 1000; larger values can be typed")
	var strength_label := Label.new()
	labels.append([strength_label, "تغيير سريع للقوة", "Quick strength", "text"])
	settings_grid.add_child(strength_label)
	var strength_slider := HSlider.new()
	strength_slider.custom_minimum_size = Vector2(150, 44)
	strength_slider.min_value = 0.01
	strength_slider.max_value = 1000.0
	strength_slider.step = 0.01
	strength_slider.exp_edit = true
	strength_slider.value = strength
	strength_slider.value_changed.connect(func(value: float): strength_input.value = value)
	strength_input.value_changed.connect(func(value: float): strength_slider.set_value_no_signal(value))
	settings_grid.add_child(strength_slider)
	height_input = add_setting("الارتفاع", "Height", -200.0, 200.0, target_height, func(v: float): target_height = v)
	var shape_label := Label.new()
	settings_grid.add_child(shape_label)
	labels.append([shape_label, "شكل الفرشاة", "Brush shape", "text"])
	shape_picker = OptionButton.new()
	shape_picker.custom_minimum_size.y = 44
	shape_picker.item_selected.connect(func(i: int): shape = i)
	settings_grid.add_child(shape_picker)
	var brush_settings := Button.new()
	brush_settings.custom_minimum_size.y = 44
	labels.append([brush_settings, "الفرشاة…", "Brush…", "text"])
	brush_settings.pressed.connect(func(): settings_popup.popup_centered())
	settings_bar.add_child(brush_settings)
	add_touch_toggle("عكس", "Invert", func(on: bool): touch_invert = on)
	add_touch_toggle("تنعيم", "Smooth", func(on: bool): touch_smooth = on)
	add_touch_toggle("تحريك الكاميرا", "Navigate", func(on: bool):
		navigation = on
		finish_stroke()
		if is_instance_valid(terrain): terrain.material.set_shader_parameter("brush_visible", false))
	add_control_to_container(CONTAINER_SPATIAL_EDITOR_BOTTOM, bottom)
	assets = ScrollContainer.new()
	assets.custom_minimum_size.y = 114
	assets.name = "LiteTerrainTextures"
	var asset_row := GridContainer.new()
	asset_row.columns = 2
	asset_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	assets.add_child(asset_row)
	for i in 4:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		asset_row.add_child(column)
		var button := Button.new()
		button.custom_minimum_size = Vector2(94, 62)
		button.toggle_mode = true
		button.expand_icon = true
		button.pressed.connect(select_layer.bind(i))
		column.add_child(button)
		texture_buttons.append(button)
		var edit := Button.new()
		edit.custom_minimum_size.y = 44
		column.add_child(edit)
		labels.append([edit, "اختيار صورة…", "Choose image…", "text"])
		edit.pressed.connect(choose_texture.bind(i))
	textures_dialog = AcceptDialog.new()
	textures_dialog.force_native = false
	textures_dialog.min_size = Vector2i(360, 220)
	textures_dialog.get_ok_button().custom_minimum_size.y = 44
	labels.append([textures_dialog, "تعديل صور الخامات", "Edit terrain textures", "title"])
	labels.append([textures_dialog.get_ok_button(), "إغلاق", "Close", "text"])
	get_editor_interface().get_base_control().add_child(textures_dialog)
	var content := VBoxContainer.new()
	textures_dialog.add_child(content)
	assets.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(assets)
	texture_error = Label.new()
	texture_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texture_error.hide()
	content.add_child(texture_error)
	file_dialog = EditorFileDialog.new()
	file_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	file_dialog.access = EditorFileDialog.ACCESS_RESOURCES
	file_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp, *.svg, *.bmp, *.tga, *.dds, *.exr, *.hdr, *.ktx; Textures"])
	file_dialog.file_selected.connect(assign_texture)
	file_dialog.canceled.connect(clear_texture_target)
	EditorInterface.get_resource_filesystem().resources_reimported.connect(refresh_imports, CONNECT_DEFERRED)
	textures_dialog.add_child(file_dialog)
	translate_ui()
	_make_visible(false)
	create_generator_dialog()
	inspector = Inspector.new()
	inspector.host = self
	add_inspector_plugin(inspector)

func create_generator_dialog() -> void:
	generator_dialog = GeneratorWindow.new()
	get_editor_interface().get_base_control().add_child(generator_dialog)
	generator_dialog.setup()
	generator_dialog.localize(language)
	generator_dialog.applied.connect(apply_generator)

func open_texture_editor() -> void:
	finish_stroke()
	if not is_instance_valid(terrain): return
	refresh_textures()
	texture_error.hide()
	assets.show()
	textures_dialog.popup_centered(Vector2i(640, 440))

func open_generator() -> void:
	finish_stroke()
	if is_instance_valid(terrain): generator_dialog.open_for(terrain.data.snapshot(), language)

func apply_generator(heights: PackedFloat32Array, resolution: int) -> void:
	if not is_instance_valid(terrain): return
	var before_state: Dictionary = terrain.data.snapshot()
	# The preview already contains the chosen expansion and edge blending.
	terrain.apply_generated(heights, resolution, true)
	var after_state: Dictionary = terrain.data.snapshot()
	var undo := get_undo_redo()
	undo.create_action(words("توليد تضاريس إجرائي", "Procedural terrain generation"), UndoRedo.MERGE_DISABLE, terrain)
	undo.add_do_method(terrain, "restore", after_state)
	undo.add_undo_method(terrain, "restore", before_state)
	undo.commit_action(false)
	get_editor_interface().mark_scene_as_unsaved()
	terrain.notify_property_list_changed()

func restore_property(object: Node3D, property: String, value: Variant, state: Dictionary) -> void:
	if not is_instance_valid(object): return
	object.set(property, value)
	object.restore(state)
	object.notify_property_list_changed()
	if property == "textures": refresh_textures()

func change_property(object: Node3D, property: String, value: Variant) -> void:
	if not is_instance_valid(object) or object.get(property) == value: return
	finish_stroke()
	var previous: Variant = object.get(property)
	var before_state: Dictionary = object.data.snapshot()
	object.set(property, value)
	if property in ["foliage_mode", "foliage_texture", "foliage_scene"]:
		object.distribute_foliage()
	var after_state: Dictionary = object.data.snapshot()
	var undo := get_undo_redo()
	undo.create_action(words("إعدادات التضاريس", "Terrain settings"), UndoRedo.MERGE_DISABLE, object)
	undo.add_do_method(self, "restore_property", object, property, value, after_state)
	undo.add_undo_method(self, "restore_property", object, property, previous, before_state)
	undo.commit_action(false)
	get_editor_interface().mark_scene_as_unsaved()

func add_setting(ar: String, en: String, minimum: float, maximum: float, initial: float, callback: Callable) -> SpinBox:
	var label := Label.new()
	settings_grid.add_child(label)
	labels.append([label, ar, en, "text"])
	var spin := SpinBox.new()
	spin.min_value = minimum
	spin.max_value = maximum
	spin.step = 0.05
	spin.value = initial
	spin.custom_minimum_size = Vector2(125, 44)
	spin.value_changed.connect(callback)
	settings_grid.add_child(spin)
	return spin

func add_touch_toggle(ar: String, en: String, callback: Callable) -> void:
	var button := Button.new()
	button.toggle_mode = true
	button.custom_minimum_size = Vector2(48, 44)
	button.focus_mode = Control.FOCUS_NONE
	button.toggled.connect(callback)
	labels.append([button, ar, en, "text"])
	settings_bar.add_child(button)
	touch_buttons.append(button)

func translate_ui() -> void:
	for item in labels:
		item[0].set(item[3], words(item[1], item[2]))
	shape_picker.clear()
	for pair in [["دائرية ناعمة", "Soft circle"], ["دائرية صلبة", "Hard circle"], ["مربعة", "Square"], ["معيّن", "Diamond"], ["صخرية", "Rocky"]]:
		shape_picker.add_item(words(pair[0], pair[1]))
	shape_picker.selected = shape
	select_tool(tool)
	refresh_textures()
	if is_instance_valid(generator_dialog):
		generator_dialog.localize(language)
	if is_instance_valid(terrain): terrain.notify_property_list_changed()

func select_tool(index: int) -> void:
	if drawing:
		finish_stroke()
	tool = index
	for i in buttons.size():
		buttons[i].button_pressed = i == tool
	if height_input:
		height_input.editable = tool == 1

func select_layer(index: int) -> void:
	finish_stroke()
	layer = index
	# A layer tap must immediately paint, even after navigating or smoothing.
	navigation = false
	touch_smooth = false
	touch_invert = false
	for button in touch_buttons:
		button.set_pressed_no_signal(false)
	select_tool(4 if tool == 4 else 3)
	refresh_textures()

func refresh_textures() -> void:
	var ar := ["عشب", "صخر", "رمل", "ثلج"]
	var en := ["Grass", "Rock", "Sand", "Snow"]
	for i in texture_buttons.size():
		texture_buttons[i].text = words(ar[i], en[i])
		texture_buttons[i].button_pressed = layer == i
		if is_instance_valid(terrain) and terrain.material:
			texture_buttons[i].icon = terrain.material.get_shader_parameter("layer_%d" % i)
			var tex: Texture2D = terrain.textures[i] if i < terrain.textures.size() else null
			texture_buttons[i].tooltip_text = tex.resource_path if tex else ""
		var swatch := quick_textures[i]
		swatch.text = ("✓ " if layer == i else "") + words(ar[i], en[i])
		swatch.button_pressed = layer == i
		swatch.icon = texture_buttons[i].icon
		swatch.tooltip_text = words("المس للرسم بهذه الخامة", "Tap to paint with this texture")

func choose_texture(index: int) -> void:
	if not is_instance_valid(terrain): return
	select_layer(index)
	texture_target = terrain
	texture_slot = index
	texture_error.hide()
	file_dialog.current_file = ""
	file_dialog.popup_centered_ratio(0.65)

func clear_texture_target() -> void:
	texture_target = null
	texture_slot = -1

func assign_texture(path: String) -> void:
	var target := texture_target
	var slot := texture_slot
	clear_texture_target()
	if not is_instance_valid(target) or target != terrain or slot < 0: return
	var tex := ResourceLoader.load(path, "Texture2D") as Texture2D if ResourceLoader.exists(path) else null
	if tex == null:
		texture_error.text = words("تعذّر تحميل الصورة. تأكد من استيرادها كخامة في المشروع.", "Cannot load image. Import it as a texture in this project.")
		texture_error.show()
		return
	select_layer(slot)
	var old: Array[Texture2D] = target.textures.duplicate()
	if slot < old.size() and old[slot] == tex:
		target.update_layer(slot)
		refresh_textures()
		return
	var next := old.duplicate()
	if next.size() < 4: next.resize(4)
	next[slot] = tex
	var undo := get_undo_redo()
	undo.create_action(words("تغيير خامة", "Change terrain texture"), UndoRedo.MERGE_DISABLE, target)
	undo.add_do_property(target, "textures", next)
	undo.add_undo_property(target, "textures", old)
	undo.add_do_method(self, "refresh_textures")
	undo.add_undo_method(self, "refresh_textures")
	undo.commit_action()
	EditorInterface.mark_scene_as_unsaved()

func refresh_imports(paths: PackedStringArray) -> void:
	for node in get_tree().get_nodes_in_group("_lite_terrain_editor"):
		if not _handles(node) or not node.material: continue
		for i in mini(4, node.textures.size()):
			var tex: Texture2D = node.textures[i]
			if tex and tex.resource_path in paths:
				node.update_layer(i)
				if node == terrain: refresh_textures()

func _handles(object: Object) -> bool:
	return object is Node3D and object.get_script() == Terrain

func _edit(object: Object) -> void:
	finish_stroke()
	if is_instance_valid(terrain) and terrain.material:
		terrain.material.set_shader_parameter("brush_visible", false)
	terrain = object as Node3D
	if is_instance_valid(terrain) and terrain.data != null and not edited_data.has(terrain.data):
		edited_data.append(terrain.data)
	refresh_textures()

func _make_visible(visible: bool) -> void:
	left.visible = visible
	bottom.visible = visible
	top.visible = visible
	if not visible:
		finish_stroke()
		if is_instance_valid(terrain) and terrain.material:
			terrain.material.set_shader_parameter("brush_visible", false)
		textures_dialog.hide()

func finish_stroke() -> void:
	if not drawing:
		return
	drawing = false
	active_touch = -1
	if not is_instance_valid(terrain):
		return
	var after: Dictionary = terrain.data.snapshot()
	if before == after:
		return
	terrain.flush_changes()
	terrain.rebuild_collision()
	terrain.rebuild_foliage()
	var undo := get_undo_redo()
	undo.create_action(words("رسم التضاريس", "Terrain stroke"), UndoRedo.MERGE_DISABLE, terrain)
	undo.add_do_method(terrain, "restore", after)
	undo.add_undo_method(terrain, "restore", before)
	undo.commit_action(false)
	get_editor_interface().mark_scene_as_unsaved()

func _save_external_data() -> void:
	finish_stroke()
	# Save edited resources even after another node has been selected.
	for resource in edited_data:
		if resource.resource_path != "" and not resource.is_built_in():
			var error := ResourceSaver.save(resource)
			if error != OK:
				push_error("LiteTerrain: could not save %s (%s)" % [resource.resource_path, error_string(error)])

func _forward_3d_gui_input(camera: Camera3D, event: InputEvent) -> int:
	if not is_instance_valid(terrain) or not left.visible:
		return AFTER_GUI_INPUT_PASS
	if navigation:
		return AFTER_GUI_INPUT_PASS
	# The Android editor may forward native touch or mouse-emulated touch.
	# Consume native events once; ignore their matching emulated mouse stream.
	if event is InputEventScreenTouch:
		native_touch_until = Time.get_ticks_msec() + 200
		if event.canceled:
			finish_stroke()
			active_touch = -1
			return AFTER_GUI_INPUT_STOP
		if event.pressed and active_touch == -1:
			active_touch = event.index
		elif event.index != active_touch:
			return AFTER_GUI_INPUT_STOP
		var mouse := InputEventMouseButton.new()
		mouse.position = event.position
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = event.pressed and not event.canceled
		return handle_mouse(camera, mouse)
	if event is InputEventScreenDrag:
		native_touch_until = Time.get_ticks_msec() + 200
		if event.index != active_touch:
			return AFTER_GUI_INPUT_STOP
		var mouse := InputEventMouseMotion.new()
		mouse.position = event.position
		return handle_mouse(camera, mouse)
	if event is InputEventMouse and (active_touch >= 0 or (event.device == InputEvent.DEVICE_ID_EMULATION and Time.get_ticks_msec() < native_touch_until)):
		return AFTER_GUI_INPUT_STOP
	if event is InputEventKey and event.pressed and not event.echo:
		if event.ctrl_pressed or event.meta_pressed or event.alt_pressed:
			return AFTER_GUI_INPUT_PASS
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			return AFTER_GUI_INPUT_PASS
		var shortcuts := {KEY_R: 0, KEY_H: 1, KEY_B: 3, KEY_V: 4}
		if shortcuts.has(event.keycode):
			select_tool(shortcuts[event.keycode])
			return AFTER_GUI_INPUT_STOP
		if event.keycode == KEY_BRACKETLEFT or event.keycode == KEY_BRACKETRIGHT:
			radius = clampf(radius + (-1 if event.keycode == KEY_BRACKETLEFT else 1), 1, 24)
			radius_input.value = radius
			return AFTER_GUI_INPUT_STOP
	return handle_mouse(camera, event)

func handle_mouse(camera: Camera3D, event: InputEvent) -> int:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if drawing:
			var end_hit: Variant = terrain.raycast(camera.project_ray_origin(event.position), camera.project_ray_normal(event.position))
			if end_hit != null and last_point.distance_to(end_hit) > 0.1:
				paint_segment(end_hit, event)
			finish_stroke()
			return AFTER_GUI_INPUT_STOP
		active_touch = -1
	if not (event is InputEventMouseMotion or event is InputEventMouseButton):
		return AFTER_GUI_INPUT_PASS
	if event.alt_pressed or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
		finish_stroke()
		terrain.material.set_shader_parameter("brush_visible", false)
		return AFTER_GUI_INPUT_PASS
	var hit: Variant = terrain.raycast(camera.project_ray_origin(event.position), camera.project_ray_normal(event.position))
	terrain.material.set_shader_parameter("brush_visible", hit != null)
	if hit == null:
		finish_stroke()
		return AFTER_GUI_INPUT_PASS
	terrain.material.set_shader_parameter("brush_center", Vector2(hit.x, hit.z))
	terrain.material.set_shader_parameter("brush_radius", radius)
	terrain.material.set_shader_parameter("brush_shape", shape)
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
			return AFTER_GUI_INPUT_PASS
		drawing = true
		before = terrain.data.snapshot()
		last_point = hit
		stroke_spacing = maxf(0.5, radius * 0.25) if tool == 5 else clampf(radius * 0.06, 0.2, 0.75)
		distance_to_next = stroke_spacing
		if tool == 1 and (touch_invert or event.ctrl_pressed or event.meta_pressed):
			target_height = hit.y
			height_input.value = target_height
		apply_stamp(hit, event)
		terrain.flush_changes()
		last_stamp_ms = Time.get_ticks_msec()
		return AFTER_GUI_INPUT_STOP
	if drawing:
		paint_segment(hit, event)
		return AFTER_GUI_INPUT_STOP
	return AFTER_GUI_INPUT_PASS

func paint_segment(hit: Vector3, event: InputEventWithModifiers) -> void:
	var distance := Vector2(hit.x - last_point.x, hit.z - last_point.z).length()
	if distance < 0.00001:
		return
	var traveled := distance_to_next
	while traveled <= distance + 0.00001:
		apply_stamp(last_point.lerp(hit, minf(traveled / distance, 1.0)), event)
		traveled += stroke_spacing
	distance_to_next = traveled - distance
	last_point = hit

func _process(delta: float) -> void:
	flush_elapsed += delta
	if drawing and is_instance_valid(terrain) and flush_elapsed >= 1.0 / 30.0:
		terrain.flush_changes()
		flush_elapsed = 0.0

func apply_stamp(point: Vector3, event: InputEventWithModifiers) -> void:
	if tool == 5:
		terrain.paint_foliage(point, radius, clampi(int(strength), 1, 64), touch_invert or event.ctrl_pressed or event.meta_pressed, shape)
		return
	terrain.stamp(point, radius, strength, shape, 2 if touch_smooth or event.shift_pressed else tool, layer, touch_invert or event.ctrl_pressed or event.meta_pressed, target_height, false)

func _exit_tree() -> void:
	EditorInterface.get_resource_filesystem().resources_reimported.disconnect(refresh_imports)
	finish_stroke()
	if is_instance_valid(terrain) and terrain.material:
		terrain.material.set_shader_parameter("brush_visible", false)
	remove_inspector_plugin(inspector)
	remove_custom_type("LiteTerrain")
	remove_control_from_container(CONTAINER_SPATIAL_EDITOR_SIDE_LEFT, left)
	remove_control_from_container(CONTAINER_SPATIAL_EDITOR_BOTTOM, bottom)
	remove_control_from_container(CONTAINER_SPATIAL_EDITOR_MENU, top)
	left.queue_free()
	bottom.queue_free()
	top.queue_free()
	textures_dialog.queue_free()
	settings_popup.queue_free()
	generator_dialog.queue_free()
