extends RefCounted
## Fare maths and run totals.

var profile
var money := 0.0
var fares_completed := 0
var crashes := 0
var tips_total := 0.0
var best_fare := 0.0


func _init(economy_profile = null) -> void:
	profile = economy_profile


func quote(distance: float, ride_time: float, fare_crashes: int) -> Dictionary:
	var base: float = profile.base_fare if profile != null else 4.0
	var rate: float = profile.per_meter if profile != null else 0.022
	var expected_speed: float = profile.expected_speed if profile != null else 9.0
	var padding: float = profile.expected_padding if profile != null else 4.5
	var tip_rate: float = profile.tip_rate if profile != null else 0.55
	var max_tip: float = profile.max_tip if profile != null else 9.0
	var crash_penalty: float = profile.crash_penalty if profile != null else 1.5
	var minimum: float = profile.min_fare if profile != null else 2.0

	var distance_pay := distance * rate
	var expected_time := distance / maxf(expected_speed, 0.1) + padding
	var tip := clampf((expected_time - ride_time) * tip_rate, 0.0, max_tip)
	var penalty := float(fare_crashes) * crash_penalty
	var total := maxf(minimum, base + distance_pay + tip - penalty)

	return {
		"base": snappedf(base, 0.01),
		"distance_pay": snappedf(distance_pay, 0.01),
		"tip": snappedf(tip, 0.01),
		"penalty": snappedf(penalty, 0.01),
		"total": snappedf(total, 0.01),
	}


func estimate(distance: float) -> float:
	var base: float = profile.base_fare if profile != null else 4.0
	var rate: float = profile.per_meter if profile != null else 0.022
	var expected_speed: float = profile.expected_speed if profile != null else 9.0
	var expected_padding: float = profile.expected_padding if profile != null else 4.5
	var tip_rate: float = profile.tip_rate if profile != null else 0.55
	var max_tip: float = profile.max_tip if profile != null else 9.0
	var value := base + distance * rate + clampf((distance / expected_speed + expected_padding) * 0.5, 0.5, max_tip)
	return snappedf(value, 0.5)


func register(result: Dictionary) -> void:
	money += float(result.get("total", 0.0))
	tips_total += float(result.get("tip", 0.0))
	fares_completed += 1
	best_fare = maxf(best_fare, float(result.get("total", 0.0)))


func register_crash() -> void:
	crashes += 1


func reset() -> void:
	money = 0.0
	fares_completed = 0
	crashes = 0
	tips_total = 0.0
	best_fare = 0.0
