extends RefCounted

# Optional adapter seam. No provider, network requests or placements are active.
func is_available() -> bool:
	return false

func show_optional(_placement: StringName) -> bool:
	return false
