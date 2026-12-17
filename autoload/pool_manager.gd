extends Node

func smooth() -> bool:
	return SaveData.quality == 0

func fx_cap() -> int:
	return 28 if smooth() else 96

func ember_cap() -> int:
	return 10 if smooth() else 36

func parallax_layers() -> int:
	return 3 if smooth() else 4

func shake_scale() -> float:
	if not SaveData.shake:
		return 0.0
	return 0.45 if smooth() else 1.0
