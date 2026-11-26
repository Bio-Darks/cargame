extends Control
## Touch HUD: steering pad, pedals, speedometer, objective compass, fare card,
## intro menu and end-of-shift summary. Everything is drawn in code.

signal play_pressed
signal restart_pressed

const MatLib := preload("res://src/gfx/material_library.gd")
const Minimap := preload("res://src/ui/minimap.gd")
const OVERLAY_SHADER := preload("res://src/gfx/shaders/overlay.gdshader")
const HUD_GRADIENT_SHADER := preload("res://src/gfx/shaders/hud_gradient.gdshader")

const AMBER := Color(1.0, 0.73, 0.25)
const CYAN := Color(0.28, 0.88, 1.0)
const WHITE := Color(0.93, 0.94, 0.96)
const GREY := Color(0.60, 0.64, 0.70)
const RED := Color(1.0, 0.28, 0.24)

var economy
var shift
var fares
var taxi
var chase
var gps
var _playing := false

var steer_value := 0.0
var gas_pressed := false
var brake_pressed := false
var handbrake_pressed := false

var _steer_touch := -1
var _steer_origin := 0.0
var _gas_touch := -1
var _brake_touch := -1
var _handbrake_touch := -1
var _controls_visible := false
var _menu_visible := true
var _results_visible := false

var _font: Font
var _font_bold: Font

var _vignette: ColorRect
var _flash_rect: ColorRect
var _black_rect: ColorRect
var _hud_layer: Control
var _menu_layer: Control
var _results_layer: Control
var _fare_card: PanelContainer
var _fare_amount: Label
var _fare_breakdown: Label
var _fare_tween: Tween

var _toast_title: Label
var _toast_sub: Label
var _toast_tween: Tween

var _money_label: Label
var _fares_label: Label
var _timer_label: Label
var _speed_label: Label
var _objective_title: Label
var _objective_value: Label
var _objective_hint: Label
var _minimap: Control
var _gps_label: Label

var _results_total: Label
var _results_detail: Label
var _results_record: Label

var _display_money := 0.0
var _time := 0.0
var _objective := {}
var _speed_ratio := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = MatLib.ui_font()
	_font_bold = MatLib.ui_font(true)

	_build_vignette()
	_build_hud()
	_build_menu()
	_build_results()
	_build_fare_card()
	_build_toast()
	_build_fade_layers()

	get_viewport().size_changed.connect(_on_viewport_resized)


func _build_vignette() -> void:
	_vignette = ColorRect.new()
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.z_index = -1
	var mat := ShaderMaterial.new()
	mat.shader = OVERLAY_SHADER
	_vignette.material = mat
	add_child(_vignette)


func _build_hud() -> void:
	_hud_layer = Control.new()
	_hud_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.visible = false
	add_child(_hud_layer)

	var top_gradient := ColorRect.new()
	top_gradient.anchor_right = 1.0
	top_gradient.offset_bottom = 170
	top_gradient.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gradient_mat := ShaderMaterial.new()
	gradient_mat.shader = HUD_GRADIENT_SHADER
	top_gradient.material = gradient_mat
	_hud_layer.add_child(top_gradient)

	var brand := _label("TURNO NOCTURNO", 13, Color(AMBER, 0.75), true)
	brand.position = Vector2(54, 20)
	_hud_layer.add_child(brand)

	_money_label = _label("$0.00", 40, AMBER, true)
	_money_label.position = Vector2(52, 36)
	_hud_layer.add_child(_money_label)

	_fares_label = _label("0 carreras  ·  0 golpes", 14, Color(GREY, 0.9))
	_fares_label.position = Vector2(54, 84)
	_hud_layer.add_child(_fares_label)

	var timer_caption := _label("TIEMPO", 13, Color(GREY, 0.85), true)
	timer_caption.anchor_left = 1.0
	timer_caption.anchor_right = 1.0
	timer_caption.anchor_top = 0.0
	timer_caption.offset_left = -260
	timer_caption.offset_right = -54
	timer_caption.offset_top = 20
	timer_caption.offset_bottom = 38
	timer_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hud_layer.add_child(timer_caption)

	_timer_label = _label("04:00", 40, WHITE, true)
	_timer_label.anchor_left = 1.0
	_timer_label.anchor_right = 1.0
	_timer_label.offset_left = -260
	_timer_label.offset_right = -54
	_timer_label.offset_top = 36
	_timer_label.offset_bottom = 84
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hud_layer.add_child(_timer_label)

	_objective_title = _label("", 13, Color(AMBER, 0.9), true)
	_objective_title.anchor_left = 0.5
	_objective_title.anchor_right = 0.5
	_objective_title.offset_left = -380
	_objective_title.offset_right = 380
	_objective_title.offset_top = 16
	_objective_title.offset_bottom = 34
	_objective_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_layer.add_child(_objective_title)

	_objective_value = _label("", 30, WHITE, true)
	_objective_value.anchor_left = 0.5
	_objective_value.anchor_right = 0.5
	_objective_value.offset_left = -380
	_objective_value.offset_right = 380
	_objective_value.offset_top = 32
	_objective_value.offset_bottom = 70
	_objective_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_layer.add_child(_objective_value)

	_objective_hint = _label("", 15, Color(GREY, 0.92))
	_objective_hint.anchor_left = 0.5
	_objective_hint.anchor_right = 0.5
	_objective_hint.offset_left = -380
	_objective_hint.offset_right = 380
	_objective_hint.offset_top = 68
	_objective_hint.offset_bottom = 88
	_objective_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_layer.add_child(_objective_hint)

	_speed_label = _label("0", 44, WHITE, true)
	_speed_label.anchor_left = 0.5
	_speed_label.anchor_right = 0.5
	_speed_label.anchor_top = 1.0
	_speed_label.anchor_bottom = 1.0
	_speed_label.offset_left = -100
	_speed_label.offset_right = 100
	_speed_label.offset_top = -104
	_speed_label.offset_bottom = -56
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_layer.add_child(_speed_label)

	var unit := _label("km/h", 12, Color(GREY, 0.85), true)
	unit.anchor_left = 0.5
	unit.anchor_right = 0.5
	unit.anchor_top = 1.0
	unit.anchor_bottom = 1.0
	unit.offset_left = -100
	unit.offset_right = 100
	unit.offset_top = -58
	unit.offset_bottom = -40
	unit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_layer.add_child(unit)

	_minimap = Minimap.new()
	_minimap.anchor_left = 1.0
	_minimap.anchor_right = 1.0
	_minimap.offset_left = -204
	_minimap.offset_right = -54
	_minimap.offset_top = 100
	_minimap.offset_bottom = 250
	_hud_layer.add_child(_minimap)

	_gps_label = _label("", 13, Color(CYAN, 0.95), true)
	_gps_label.anchor_left = 1.0
	_gps_label.anchor_right = 1.0
	_gps_label.offset_left = -300
	_gps_label.offset_right = -54
	_gps_label.offset_top = 258
	_gps_label.offset_bottom = 312
	_gps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_gps_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gps_label.add_theme_constant_override("outline_size", 4)
	_gps_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	_hud_layer.add_child(_gps_label)


func _build_menu() -> void:
	_menu_layer = Control.new()
	_menu_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_menu_layer)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.012, 0.025, 0.52)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_layer.add_child(dim)

	var bar_top := ColorRect.new()
	bar_top.anchor_right = 1.0
	bar_top.offset_bottom = 38
	bar_top.color = Color(0.0, 0.0, 0.0, 0.92)
	bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_layer.add_child(bar_top)

	var bar_bottom := ColorRect.new()
	bar_bottom.anchor_top = 1.0
	bar_bottom.anchor_right = 1.0
	bar_bottom.anchor_bottom = 1.0
	bar_bottom.offset_top = -38
	bar_bottom.color = Color(0.0, 0.0, 0.0, 0.92)
	bar_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_layer.add_child(bar_bottom)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_layer.add_child(center)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(660, 0)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 2)
	center.add_child(box)

	var kicker := _label("UNA NOCHE AL VOLANTE", 15, Color(AMBER, 0.9), true)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(kicker)

	var title := _label("TAXI", 104, WHITE, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 4)
	box.add_child(title)

	var title2 := _label("NOCTURNO", 47, AMBER, true)
	title2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title2)

	var line_box := CenterContainer.new()
	line_box.custom_minimum_size = Vector2(0, 22)
	var line := ColorRect.new()
	line.color = Color(AMBER, 0.7)
	line.custom_minimum_size = Vector2(240, 2)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line_box.add_child(line)
	box.add_child(line_box)

	var tagline := _label("Recoge. Conduce. Cobra.", 19, Color(WHITE, 0.86))
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(tagline)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 26)
	box.add_child(spacer)

	var button_center := CenterContainer.new()
	box.add_child(button_center)
	var play := Button.new()
	play.text = "COMENZAR TURNO"
	play.custom_minimum_size = Vector2(340, 62)
	_style_button(play, AMBER, Color(0.08, 0.05, 0.01))
	play.pressed.connect(func() -> void: play_pressed.emit())
	button_center.add_child(play)

	var hint := _label("4 minutos  ·  volante, pedales y freno de mano", 13, Color(GREY, 0.9))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)

	var bottom_air := Control.new()
	bottom_air.custom_minimum_size = Vector2(0, 84)
	box.add_child(bottom_air)

	_menu_layer.modulate.a = 1.0


func _build_results() -> void:
	_results_layer = Control.new()
	_results_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_results_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_results_layer.visible = false
	add_child(_results_layer)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.005, 0.008, 0.018, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_results_layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_results_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.045, 0.06, 0.94)))
	panel.custom_minimum_size = Vector2(540, 0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 44)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 32)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)

	var kicker := _label("FIN DEL TURNO", 14, Color(GREY, 0.9), true)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(kicker)

	_results_total = _label("$0.00", 58, AMBER, true)
	_results_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_results_total)

	var caption := _label("RECAUDADO ESTA NOCHE", 12, Color(GREY, 0.8), true)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(caption)

	var sep := ColorRect.new()
	sep.color = Color(1, 1, 1, 0.10)
	sep.custom_minimum_size = Vector2(0, 1)
	box.add_child(sep)

	_results_detail = _label("", 15, Color(WHITE, 0.9))
	_results_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_results_detail)

	_results_record = _label("", 13, CYAN, true)
	_results_record.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_results_record)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 16)
	box.add_child(spacer)

	var button_center := CenterContainer.new()
	box.add_child(button_center)
	var button := Button.new()
	button.text = "OTRO TURNO"
	button.custom_minimum_size = Vector2(330, 60)
	_style_button(button, AMBER, Color(0.08, 0.05, 0.01))
	button.pressed.connect(func() -> void: restart_pressed.emit())
	button_center.add_child(button)


func _build_fare_card() -> void:
	_fare_card = PanelContainer.new()
	_fare_card.add_theme_stylebox_override("panel", _panel_style(Color(0.02, 0.03, 0.04, 0.9)))
	_fare_card.anchor_left = 0.5
	_fare_card.anchor_right = 0.5
	_fare_card.anchor_top = 0.0
	_fare_card.anchor_bottom = 0.0
	_fare_card.offset_left = -285
	_fare_card.offset_right = 285
	_fare_card.offset_top = 228
	_fare_card.offset_bottom = 388
	_fare_card.modulate.a = 0.0
	_fare_card.visible = false
	_fare_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fare_card.z_index = 5
	add_child(_fare_card)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 0)
	_fare_card.add_child(box)

	var kicker := _label("CARRERA COMPLETADA", 13, Color(AMBER, 0.9), true)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(kicker)

	_fare_amount = _label("+$0.00", 40, AMBER, true)
	_fare_amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_fare_amount)

	_fare_breakdown = _label("", 12, Color(WHITE, 0.75))
	_fare_breakdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_fare_breakdown)


func _build_toast() -> void:
	_toast_title = _label("", 26, WHITE, true)
	_toast_title.anchor_left = 0.5
	_toast_title.anchor_right = 0.5
	_toast_title.offset_left = -420
	_toast_title.offset_right = 420
	_toast_title.offset_top = 140
	_toast_title.offset_bottom = 176
	_toast_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_title.modulate.a = 0.0
	_toast_title.z_index = 6
	add_child(_toast_title)

	_toast_sub = _label("", 15, Color(WHITE, 0.8))
	_toast_sub.anchor_left = 0.5
	_toast_sub.anchor_right = 0.5
	_toast_sub.offset_left = -420
	_toast_sub.offset_right = 420
	_toast_sub.offset_top = 176
	_toast_sub.offset_bottom = 202
	_toast_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_sub.modulate.a = 0.0
	_toast_sub.z_index = 6
	add_child(_toast_sub)


func _build_fade_layers() -> void:
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(1, 1, 1, 0)
	_flash_rect.z_index = 50
	add_child(_flash_rect)

	_black_rect = ColorRect.new()
	_black_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black_rect.color = Color(0, 0, 0, 1)
	_black_rect.z_index = 100
	add_child(_black_rect)

	var tween := create_tween()
	tween.tween_property(_black_rect, "color:a", 0.0, 1.2)
	tween.tween_callback(func() -> void: _black_rect.visible = false)


# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

func bind(taxi_ref, chase_ref, economy_ref, shift_ref, fares_ref, gps_ref = null) -> void:
	taxi = taxi_ref
	chase = chase_ref
	economy = economy_ref
	shift = shift_ref
	fares = fares_ref
	gps = gps_ref
	if _minimap != null:
		_minimap.bind(taxi_ref, fares_ref, gps_ref)


func show_gameplay() -> void:
	_playing = true
	_hud_layer.visible = true
	_controls_visible = true
	_display_money = 0.0


func hide_menu() -> void:
	if not _menu_visible:
		return
	_menu_visible = false
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_menu_layer, "modulate:a", 0.0, 0.45)
	tween.chain().tween_callback(func() -> void: _menu_layer.visible = false)


func show_results(data: Dictionary) -> void:
	_playing = false
	_results_visible = true
	_controls_visible = false
	_hud_layer.visible = false
	_clear_touches()
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_title.modulate.a = 0.0
	_toast_sub.modulate.a = 0.0
	_fare_card.visible = false
	_results_total.text = "$%0.2f" % float(data.get("total", 0.0))
	var fare_word := "carrera" if int(data.get("fares", 0)) == 1 else "carreras"
	var crash_word := "golpe" if int(data.get("crashes", 0)) == 1 else "golpes"
	_results_detail.text = "%d %s  ·  %d %s\nMejor carrera: $%0.2f\nPropinas: $%0.2f" % [
		int(data.get("fares", 0)),
		fare_word,
		int(data.get("crashes", 0)),
		crash_word,
		float(data.get("best", 0.0)),
		float(data.get("tips", 0.0)),
	]
	var record: bool = data.get("record", false)
	if record:
		_results_record.text = "NUEVO RÉCORD PERSONAL"
		_results_record.add_theme_color_override("font_color", AMBER)
	else:
		_results_record.text = "Récord: $%0.2f" % float(data.get("record_value", 0.0))
		_results_record.add_theme_color_override("font_color", CYAN)
	_results_layer.visible = true
	_results_layer.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_results_layer, "modulate:a", 1.0, 0.5)


func show_fare_card(data: Dictionary) -> void:
	_fare_card.visible = true
	_fare_amount.text = "+$%0.2f" % float(data.get("total", 0.0))
	var penalty := float(data.get("penalty", 0.0))
	var line := "Base $%0.2f   ·   Ruta $%0.2f\nPropina $%0.2f" % [
		float(data.get("base", 0.0)),
		float(data.get("distance_pay", 0.0)),
		float(data.get("tip", 0.0)),
	]
	if penalty > 0.0:
		line += "   ·   Golpes -$%0.2f" % penalty
	_fare_breakdown.text = line

	_fare_card.pivot_offset = Vector2(285, 80)
	_fare_card.scale = Vector2(0.92, 0.92)
	_fare_card.modulate.a = 0.0
	if _fare_tween != null and _fare_tween.is_valid():
		_fare_tween.kill()
	_fare_tween = create_tween()
	_fare_tween.set_parallel(true)
	_fare_tween.tween_property(_fare_card, "modulate:a", 1.0, 0.25)
	_fare_tween.tween_property(_fare_card, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_fare_tween.chain()
	_fare_tween.tween_interval(2.6)
	_fare_tween.tween_property(_fare_card, "modulate:a", 0.0, 0.4)
	_fare_tween.tween_callback(func() -> void: _fare_card.visible = false)


func toast(title: String, subtitle := "", color := WHITE, duration := 2.4) -> void:
	_toast_title.text = title
	_toast_title.add_theme_color_override("font_color", color)
	_toast_sub.text = subtitle
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_title.modulate.a = 0.0
	_toast_sub.modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.set_parallel(true)
	_toast_tween.tween_property(_toast_title, "modulate:a", 1.0, 0.18)
	_toast_tween.tween_property(_toast_sub, "modulate:a", 1.0, 0.22)
	_toast_tween.set_parallel(false)
	_toast_tween.tween_interval(duration)
	_toast_tween.set_parallel(true)
	_toast_tween.tween_property(_toast_title, "modulate:a", 0.0, 0.5)
	_toast_tween.tween_property(_toast_sub, "modulate:a", 0.0, 0.5)


func flash(color := Color(1.0, 0.85, 0.5), strength := 0.22) -> void:
	_flash_rect.color = Color(color.r, color.g, color.b, strength)
	var tween := create_tween()
	tween.tween_property(_flash_rect, "color:a", 0.0, 0.45)


func fade_to_black(duration := 0.4) -> void:
	_black_rect.visible = true
	_black_rect.color = Color(0, 0, 0, 0)
	var tween := create_tween()
	tween.tween_property(_black_rect, "color:a", 1.0, duration)
	await tween.finished


# ---------------------------------------------------------------------------
# Frame updates
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	if economy == null or shift == null or fares == null:
		return

	if _playing:
		if not _hud_layer.visible:
			_hud_layer.visible = true
		_update_hud(delta)
	queue_redraw()


func _update_hud(delta: float) -> void:
	var target_money: float = economy.money
	var diff := target_money - _display_money
	if absf(diff) > 0.01:
		_display_money = move_toward(_display_money, target_money, maxf(24.0, absf(diff) * 5.0) * delta)
	else:
		_display_money = target_money
	_money_label.text = "$%0.2f" % _display_money
	var fare_word := "carrera" if economy.fares_completed == 1 else "carreras"
	var crash_word := "golpe" if economy.crashes == 1 else "golpes"
	_fares_label.text = "%d %s  ·  %d %s" % [economy.fares_completed, fare_word, economy.crashes, crash_word]

	var remaining: float = shift.time_left
	var minutes := int(remaining) / 60
	var seconds := int(remaining) % 60
	_timer_label.text = "%02d:%02d" % [minutes, seconds]
	if remaining < 30.0:
		_timer_label.add_theme_color_override("font_color", RED)
	else:
		_timer_label.add_theme_color_override("font_color", WHITE)

	if taxi != null and is_instance_valid(taxi):
		_speed_label.text = str(taxi.get_speed_kmh())
		_speed_ratio = taxi.get_speed_ratio()
		var shader_mat := _vignette.material as ShaderMaterial
		if shader_mat != null:
			shader_mat.set_shader_parameter("vignette_strength", 0.62 + _speed_ratio * 0.22)

	_objective = fares.objective()
	if _objective.is_empty():
		_objective_title.text = "SIN OBJETIVO"
		_objective_value.text = "—"
		_objective_hint.text = "Espera una nueva carrera"
	else:
		_objective_title.text = _objective.get("title", "")
		_objective_value.text = "%d m" % int(_objective.get("distance", 0.0))
		if bool(_objective.get("no_distance", false)):
			_objective_value.text = "—"
		_objective_hint.text = _objective.get("hint", "")
		if _objective.has("fare_running"):
			var dest_name: String = str(_objective.get("destination_name", "destino"))
			_objective_hint.text = "Tarifa $%0.2f  ·  %s" % [float(_objective["fare_running"]), dest_name]
		var color: Color = _objective.get("color", AMBER)
		_objective_title.add_theme_color_override("font_color", Color(color, 0.95))
		_objective_value.add_theme_color_override("font_color", color)

	if gps != null and _gps_label != null:
		if gps.next_instruction == "":
			_gps_label.text = ""
		else:
			if gps.route_remaining > 1.0:
				_gps_label.text = "%s\nRuta %d m" % [gps.next_instruction, int(round(gps.route_remaining))]
			else:
				_gps_label.text = gps.next_instruction
			_gps_label.add_theme_color_override("font_color", Color(CYAN, 0.95))


func _on_viewport_resized() -> void:
	queue_redraw()


# ---------------------------------------------------------------------------
# Touch controls
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not _controls_visible:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_start_touch(touch.index, touch.position)
		else:
			_end_touch(touch.index)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		_move_touch(drag.index, drag.position)


func _zone_scale() -> float:
	return clampf(size.y / 720.0, 0.75, 1.7)


func _steer_center() -> Vector2:
	var s := _zone_scale()
	return Vector2(128.0 * s, size.y - 108.0 * s)


func _gas_center() -> Vector2:
	var s := _zone_scale()
	return Vector2(size.x - 92.0 * s, size.y - 102.0 * s)


func _brake_center() -> Vector2:
	var s := _zone_scale()
	return Vector2(size.x - 212.0 * s, size.y - 120.0 * s)


func _handbrake_center() -> Vector2:
	var s := _zone_scale()
	return Vector2(size.x - 296.0 * s, size.y - 178.0 * s)


func _start_touch(index: int, pos: Vector2) -> void:
	var s := _zone_scale()
	if _steer_touch == -1 and pos.distance_to(_steer_center()) < 118.0 * s:
		_steer_touch = index
		_steer_origin = pos.x
		steer_value = 0.0
		return
	if _gas_touch == -1 and pos.distance_to(_gas_center()) < 88.0 * s:
		_gas_touch = index
		gas_pressed = true
		return
	if _brake_touch == -1 and pos.distance_to(_brake_center()) < 70.0 * s:
		_brake_touch = index
		brake_pressed = true
		return
	if _handbrake_touch == -1 and pos.distance_to(_handbrake_center()) < 56.0 * s:
		_handbrake_touch = index
		handbrake_pressed = true
		return


func _move_touch(index: int, pos: Vector2) -> void:
	var s := _zone_scale()
	if index == _steer_touch:
		steer_value = clampf((pos.x - _steer_origin) / (64.0 * s), -1.0, 1.0)


func _end_touch(index: int) -> void:
	if index == _steer_touch:
		_steer_touch = -1
		steer_value = 0.0
	elif index == _gas_touch:
		_gas_touch = -1
		gas_pressed = false
	elif index == _brake_touch:
		_brake_touch = -1
		brake_pressed = false
	elif index == _handbrake_touch:
		_handbrake_touch = -1
		handbrake_pressed = false


func _clear_touches() -> void:
	_steer_touch = -1
	_gas_touch = -1
	_brake_touch = -1
	_handbrake_touch = -1
	steer_value = 0.0
	gas_pressed = false
	brake_pressed = false
	handbrake_pressed = false


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _draw() -> void:
	if not _controls_visible or not _playing:
		return
	var s := _zone_scale()

	_draw_steering(s)
	_draw_pedals(s)
	_draw_speed_arc(s)
	_draw_objective(s)


func _draw_steering(s: float) -> void:
	var c := _steer_center()
	var r := 58.0 * s
	draw_circle(c, r, Color(0.02, 0.03, 0.04, 0.30))
	draw_arc(c, r, 0.0, TAU, 48, Color(1, 1, 1, 0.28), 2.0 * s, true)
	draw_arc(c, r * 0.82, 0.0, TAU, 40, Color(1, 1, 1, 0.10), 1.5 * s, true)

	var knob_x := c.x + steer_value * r * 0.58
	var pressed := _steer_touch != -1
	var knob_color := Color(AMBER, 0.92) if pressed else Color(AMBER, 0.55)
	draw_circle(Vector2(knob_x, c.y), 25.0 * s, knob_color)
	draw_circle(Vector2(knob_x, c.y), 25.0 * s, Color(1, 1, 1, 0.08))
	draw_string(_font_bold, c + Vector2(-60 * s, r + 20 * s), "VOLANTE", HORIZONTAL_ALIGNMENT_CENTER, 120 * s, int(11 * s), Color(1, 1, 1, 0.45))


func _draw_pedals(s: float) -> void:
	var gas := _gas_center()
	var g_r := 52.0 * s
	draw_circle(gas, g_r, Color(0.03, 0.035, 0.04, 0.32))
	draw_circle(gas, g_r, Color(AMBER, 0.32 if not gas_pressed else 0.62))
	draw_arc(gas, g_r, 0.0, TAU, 40, Color(AMBER, 0.7 if gas_pressed else 0.4), 2.0 * s, true)
	var chevron := PackedVector2Array([
		gas + Vector2(-15, 8) * s,
		gas + Vector2(0, -12) * s,
		gas + Vector2(15, 8) * s,
		gas + Vector2(0, 2) * s,
	])
	draw_colored_polygon(chevron, Color(1, 1, 1, 0.9))
	draw_string(_font_bold, gas + Vector2(-50 * s, g_r + 20 * s), "GAS", HORIZONTAL_ALIGNMENT_CENTER, 100 * s, int(11 * s), Color(1, 1, 1, 0.5))

	var brake := _brake_center()
	var b_r := 39.0 * s
	draw_circle(brake, b_r, Color(0.03, 0.035, 0.04, 0.32))
	draw_circle(brake, b_r, Color(RED, 0.28 if not brake_pressed else 0.55))
	draw_arc(brake, b_r, 0.0, TAU, 36, Color(RED, 0.6 if brake_pressed else 0.35), 2.0 * s, true)
	var square := Rect2(brake - Vector2(10, 10) * s, Vector2(20, 20) * s)
	draw_rect(square, Color(1, 1, 1, 0.85))
	draw_string(_font_bold, brake + Vector2(-50 * s, b_r + 18 * s), "FRENO", HORIZONTAL_ALIGNMENT_CENTER, 100 * s, int(10 * s), Color(1, 1, 1, 0.45))

	var hand := _handbrake_center()
	var h_r := 31.0 * s
	draw_circle(hand, h_r, Color(0.03, 0.035, 0.04, 0.32))
	draw_circle(hand, h_r, Color(0.85, 0.45, 0.14, 0.34 if not handbrake_pressed else 0.62))
	draw_arc(hand, h_r, 0.0, TAU, 32, Color(1.0, 0.6, 0.2, 0.65 if handbrake_pressed else 0.4), 2.0 * s, true)
	draw_string(_font_bold, hand + Vector2(-h_r, 6 * s), "P", HORIZONTAL_ALIGNMENT_CENTER, h_r * 2.0, int(19 * s), Color(1, 1, 1, 0.85))
	draw_string(_font_bold, hand + Vector2(-44 * s, h_r + 16 * s), "DRIFT", HORIZONTAL_ALIGNMENT_CENTER, 88 * s, int(9 * s), Color(1, 1, 1, 0.42))


func _draw_speed_arc(s: float) -> void:
	var c := Vector2(size.x * 0.5, size.y - 62.0 * s)
	var r := 52.0 * s
	var start := deg_to_rad(140.0)
	var end := deg_to_rad(400.0)
	draw_circle(c, 62.0 * s, Color(0.015, 0.02, 0.03, 0.42))
	draw_arc(c, 61.0 * s, 0.0, TAU, 48, Color(1, 1, 1, 0.07), 1.0 * s, true)
	draw_arc(c, r, start, end, 36, Color(1, 1, 1, 0.13), 4.0 * s, true)
	var speed_t := clampf(_speed_ratio, 0.0, 1.0)
	if speed_t > 0.005:
		var col := AMBER.lerp(RED, clampf((speed_t - 0.65) / 0.35, 0.0, 1.0))
		draw_arc(c, r, start, lerpf(start, end, speed_t), 36, Color(col, 0.9), 4.0 * s, true)
	draw_circle(c, 2.5 * s, Color(AMBER, 0.6))


func _draw_objective(s: float) -> void:
	if _objective.is_empty():
		return
	if chase == null or chase.camera == null:
		return
	if not is_instance_valid(chase.camera):
		return

	var word_pos := Vector3.ZERO
	var raw_pos: Vector3 = _objective.get("pos", Vector3.ZERO)
	word_pos = raw_pos + Vector3.UP * 2.6
	var cam: Camera3D = chase.camera
	var sp := cam.unproject_position(word_pos)
	var center := size * 0.5
	var behind := cam.is_position_behind(word_pos)
	var dir := sp - center
	if behind:
		dir = -dir
	if dir.length() < 0.001:
		dir = Vector2(0, 1)
	dir = dir.normalized()

	var margin_x := 100.0 * s
	var margin_top := 150.0 * s
	var margin_bottom := 185.0 * s
	var on_screen := not behind and sp.x > margin_x and sp.x < size.x - margin_x and sp.y > margin_top and sp.y < size.y - margin_bottom
	var color: Color = _objective.get("color", AMBER)
	var kind: String = _objective.get("kind", "pickup")
	var last_point := sp

	if on_screen:
		last_point = sp
		draw_circle(sp, 17.0 * s, Color(color, 0.18))
		draw_arc(sp, 17.0 * s, 0.0, TAU, 24, Color(color, 0.8), 2.0 * s, true)
		if kind == "dropoff":
			draw_arc(sp, 8.0 * s, 0.0, TAU, 20, color, 2.0 * s, true)
		else:
			var diamond := PackedVector2Array([
				sp + Vector2(0, -8) * s, sp + Vector2(8, 0) * s,
				sp + Vector2(0, 8) * s, sp + Vector2(-8, 0) * s,
			])
			draw_colored_polygon(diamond, Color(color, 0.9))
	else:
		var center_y := center.y + (margin_top - margin_bottom) * 0.5
		var half := Vector2(size.x * 0.5 - margin_x, size.y * 0.5 - (margin_top + margin_bottom) * 0.5)
		var ratio := minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
		var point := Vector2(center.x, center_y) + dir * ratio
		last_point = point
		draw_set_transform(point, dir.angle() + PI * 0.5, Vector2.ONE)
		var arrow := PackedVector2Array([
			Vector2(0, -18) * s, Vector2(13, 8) * s,
			Vector2(0, 2) * s, Vector2(-13, 8) * s,
		])
		draw_colored_polygon(arrow, Color(color, 0.92))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var dist := float(_objective.get("distance", 0.0))
	var text := "%d m" % int(round(dist))
	var text_pos := last_point + Vector2(-70, 30) * s
	draw_string(_font_bold, text_pos, text, HORIZONTAL_ALIGNMENT_CENTER, 140 * s, int(15 * s), Color(color, 0.95))


# ---------------------------------------------------------------------------
# UI helpers
# ---------------------------------------------------------------------------

func _label(text: String, font_size: int, color: Color, bold := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", _font_bold if bold else _font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	var outline := 2
	if font_size >= 20:
		outline = 3
	if font_size >= 34:
		outline = 5
	label.add_theme_constant_override("outline_size", outline)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _panel_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(AMBER, 0.55)
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 12
	return style


func _style_button(button: Button, color: Color, text_color: Color) -> void:
	button.add_theme_font_override("font", _font_bold)
	button.add_theme_font_size_override("font_size", 21)
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_hover_color", text_color)
	button.add_theme_color_override("font_pressed_color", text_color)

	var normal := StyleBoxFlat.new()
	normal.bg_color = color
	normal.corner_radius_top_left = 8
	normal.corner_radius_top_right = 8
	normal.corner_radius_bottom_left = 8
	normal.corner_radius_bottom_right = 8
	normal.content_margin_left = 24
	normal.content_margin_right = 24
	normal.content_margin_top = 14
	normal.content_margin_bottom = 14
	normal.shadow_color = Color(color.r, color.g, color.b, 0.25)
	normal.shadow_size = 10

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = color.lightened(0.12)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = color.darkened(0.12)

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
