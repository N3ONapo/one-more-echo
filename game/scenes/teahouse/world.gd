extends Node3D

## The encounter owns progression. The street curtain shows the same state as its barrier.
func set_exit_open(value: bool) -> void:
	$MarketGate/GateCurtain.visible = not value
	$MarketGate/OpenLanterns.visible = value
	$MarketGate/Barrier/Collider.set_deferred("disabled", value)
