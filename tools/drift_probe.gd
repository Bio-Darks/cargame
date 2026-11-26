extends Node
## Developer drift probe: accelerates on a straight road, then pulls the
## handbrake and reports the slip angle. Run with `-- --autostart --driftprobe`.

var main


func _ready() -> void:
	main = get_parent()
	_run()


func _run() -> void:
	await get_tree().create_timer(3.6).timeout
	await get_tree().create_timer(1.5).timeout
	var taxi = main.taxi
	taxi.global_position = Vector3(0.0, 0.0, 170.0)
	taxi.stop_now()
	taxi.rotation.y = 0.0

	main.hud.gas_pressed = true
	await get_tree().create_timer(2.0).timeout
	print("DRIFTPROBE entry speed_kmh=", taxi.get_speed_kmh())

	main.hud.steer_value = 0.9
	main.hud.handbrake_pressed = true
	await get_tree().create_timer(0.45).timeout
	print("DRIFTPROBE t=0.45 drifting=", taxi.is_drifting(),
		" slip=", snappedf(taxi.get_slip_ratio(), 0.01),
		" speed=", taxi.get_speed_kmh())
	await get_tree().create_timer(0.45).timeout
	print("DRIFTPROBE t=0.90 drifting=", taxi.is_drifting(),
		" slip=", snappedf(taxi.get_slip_ratio(), 0.01),
		" speed=", taxi.get_speed_kmh())

	main.hud.steer_value = 0.0
	main.hud.handbrake_pressed = false
	main.hud.gas_pressed = false
	await get_tree().create_timer(1.0).timeout
	print("DRIFTPROBE end drifting=", taxi.is_drifting(),
		" speed=", taxi.get_speed_kmh(),
		" pos=", taxi.global_position)
	get_tree().quit()
