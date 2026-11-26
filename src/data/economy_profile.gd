extends Resource
class_name EconomyProfile
## Tunable economy and fare rules, editable as a .tres asset.

@export_group("Fare")
@export var base_fare := 4.0
@export var per_meter := 0.022
@export var expected_speed := 9.0
@export var expected_padding := 4.5
@export var tip_rate := 0.55
@export var max_tip := 9.0
@export var crash_penalty := 1.5
@export var min_fare := 2.0

@export_group("Shift")
@export var shift_duration := 240.0
@export var waiting_count := 3

@export_group("Pickup")
@export var pickup_radius := 9.5
@export var dropoff_radius_extra := 1.5
@export var pickup_speed := 1.8
