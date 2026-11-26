extends Node3D
## Taxi Nocturno orchestrator. Wires authored scenes and gameplay services
## together. Business rules live in src/gameplay; this file only coordinates.

const CITY_SCENE := preload("res://scenes/world/City.tscn")
const TAXI_SCENE := preload("res://scenes/vehicles/Taxi.tscn")
const CHASE_SCENE := preload("res://scenes/camera/ChaseCamera.tscn")
const PASSENGER_SCENE := preload("res://scenes/actors/Passenger.tscn")
const MARKER_SCENE := preload("res://scenes/actors/DestinationMarker.tscn")
const HUD_SCENE := preload("res://scenes/ui/HUD.tscn")

const TrafficManager := preload("res://src/vehicles/traffic_manager.gd")
const GpsDirector := preload("res://src/navigation/gps_director.gd")
const AudioDirector := preload("res://src/audio/audio_director.gd")
const Economy := preload("res://src/gameplay/economy.gd")
const ShiftManager := preload("res://src/gameplay/shift_manager.gd")
const FareService := preload("res://src/gameplay/fare_service.gd")
const SaveService := preload("res://src/app/save_service.gd")

const ECONOMY_PATH := "res://resources/config/economy.tres"
const AMBER := Color(1.0, 0.73, 0.25)
const RED := Color(1.0, 0.28, 0.24)

enum State { MENU, INTRO, PLAYING, RESULTS }

var state := State.MENU
var profile
var economy
var shift
var fares
var save_service

var city
var taxi
var chase
var traffic
var audio
var hud
var gps
var _hud_canvas: CanvasLayer

var _record := 0.0
var _record_at_start := 0.0


func _ready() -> void:
	randomize()

	profile = load(ECONOMY_PATH)
	if profile == null:
		profile = load("res://src/data/economy_profile.gd").new()

	save_service = SaveService.new()
	_record = save_service.load_record()
	_record_at_start = _record

	economy = Economy.new(profile)

	city = CITY_SCENE.instantiate()
	add_child(city)

	taxi = TAXI_SCENE.instantiate()
	taxi.position = Vector3(1.8, 0.0, 46.0)
	taxi.controls_enabled = false
	add_child(taxi)
	taxi.crashed.connect(_on_taxi_crashed)

	chase = CHASE_SCENE.instantiate()
	chase.target = taxi
	chase.attract_mode = true
	add_child(chase)

	traffic = TrafficManager.new()
	traffic.taxi = taxi
	add_child(traffic)

	audio = AudioDirector.new()
	add_child(audio)

	_hud_canvas = CanvasLayer.new()
	_hud_canvas.name = "HUDLayer"
	add_child(_hud_canvas)

	hud = HUD_SCENE.instantiate()
	_hud_canvas.add_child(hud)
	hud.play_pressed.connect(_on_play_pressed)
	hud.restart_pressed.connect(_on_restart_pressed)

	shift = ShiftManager.new()
	shift.name = "Shift"
	add_child(shift)
	shift.finished.connect(_on_shift_finished)
	shift.warning.connect(_on_shift_warning)

	fares = FareService.new()
	fares.name = "Fares"
	add_child(fares)
	fares.setup(taxi, city, economy, profile, PASSENGER_SCENE, MARKER_SCENE)
	fares.fare_started.connect(_on_fare_started)
	fares.fare_completed.connect(_on_fare_completed)
	fares.hint_requested.connect(_on_fare_hint)

	gps = GpsDirector.new()
	gps.name = "GPS"
	add_child(gps)
	gps.setup(taxi, fares)

	hud.bind(taxi, chase, economy, shift, fares, gps)
	fares.spawn_waiting()

	state = State.MENU

	if Engine.has_meta("taxi_autostart"):
		Engine.remove_meta("taxi_autostart")
		await get_tree().process_frame
		await get_tree().process_frame
		start_shift()

	if "--autostart" in OS.get_cmdline_user_args():
		await get_tree().process_frame
		await get_tree().process_frame
		start_shift()

	if "--demo" in OS.get_cmdline_user_args():
		var demo = load("res://tools/demo_driver.gd").new()
		add_child(demo)

	if "--crashprobe" in OS.get_cmdline_user_args():
		var probe = load("res://tools/crash_probe.gd").new()
		add_child(probe)

	if "--driftprobe" in OS.get_cmdline_user_args():
		var drift_probe = load("res://tools/drift_probe.gd").new()
		add_child(drift_probe)


func _process(delta: float) -> void:
	if city == null or taxi == null:
		return
	city.update_focus(taxi.global_position)

	if state == State.PLAYING:
		taxi.input_steer = hud.steer_value
		taxi.input_throttle = 1.0 if hud.gas_pressed else 0.0
		taxi.input_brake = 1.0 if hud.brake_pressed else 0.0
		taxi.input_handbrake = 1.0 if hud.handbrake_pressed else 0.0
		audio.set_engine(taxi.get_engine_speed(), taxi.get_speed_ratio(), true)
		audio.set_skid(taxi.is_drifting(), taxi.get_slip_ratio())
		if fares != null:
			fares.tick(delta)
	else:
		taxi.input_steer = 0.0
		taxi.input_throttle = 0.0
		taxi.input_brake = 0.0
		taxi.input_handbrake = 0.0
		audio.set_skid(false, 0.0)


func _on_play_pressed() -> void:
	start_shift()


func start_shift() -> void:
	if state != State.MENU:
		return
	state = State.INTRO
	hud.hide_menu()
	chase.attract_mode = false
	chase.play_intro()
	audio.start_ambience()
	taxi.controls_enabled = false

	await get_tree().create_timer(2.35).timeout
	if state != State.INTRO:
		return
	state = State.PLAYING
	taxi.controls_enabled = true
	hud.show_gameplay()
	shift.begin(float(profile.shift_duration))
	fares.start()
	hud.toast("TURNO INICIADO", "Recoge pasajeros y llévalos a su destino", AMBER, 2.6)
	audio.ui_click()


func _on_shift_finished() -> void:
	if state != State.PLAYING:
		return
	_end_shift()


func _on_shift_warning() -> void:
	hud.toast("QUEDA POCO TIEMPO", "Termina las carreras que puedas", RED, 3.0)
	audio.warning()


func _on_fare_started(_fare: Dictionary) -> void:
	audio.pickup()
	hud.flash(Color(0.4, 0.9, 1.0), 0.12)


func _on_fare_completed(result: Dictionary) -> void:
	economy.register(result)
	hud.show_fare_card(result)
	hud.flash(Color(1.0, 0.8, 0.35), 0.20)
	hud.toast("COBRO +$%0.2f" % float(result["total"]), "Propina $%0.2f" % float(result["tip"]), AMBER, 2.2)
	audio.fare_complete()
	chase.celebrate()


func _on_fare_hint(title: String, subtitle: String, color: Color, duration: float) -> void:
	hud.toast(title, subtitle, color, duration)


func _on_taxi_crashed(strength: float) -> void:
	economy.register_crash()
	if fares != null:
		fares.register_crash()
	audio.crash()
	chase.shake(0.5 + strength * 0.5)
	hud.flash(RED, 0.16)
	if strength > 0.62:
		hud.toast("¡GOLPE FUERTE!", "Daño en la carrocería · propina reducida", RED, 2.0)
	else:
		hud.toast("¡GOLPE!", "La propina de esta carrera baja", RED, 1.8)


func _end_shift() -> void:
	if state == State.RESULTS:
		return
	state = State.RESULTS
	shift.stop()
	taxi.stop_controls()
	fares.clear()
	audio.set_engine(0.0, 0.0, false)
	audio.set_skid(false, 0.0)
	audio.shift_end()
	chase.attract_mode = true

	var is_record: bool = economy.money > _record_at_start
	if economy.money > _record:
		_record = economy.money
		save_service.save_record(_record)

	hud.show_results({
		"total": economy.money,
		"fares": economy.fares_completed,
		"crashes": economy.crashes,
		"best": economy.best_fare,
		"tips": economy.tips_total,
		"record": is_record,
		"record_value": _record,
	})


func _on_restart_pressed() -> void:
	if state != State.RESULTS:
		return
	Engine.set_meta("taxi_autostart", true)
	await hud.fade_to_black(0.45)
	get_tree().reload_current_scene()
