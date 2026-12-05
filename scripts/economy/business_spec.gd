class_name BusinessSpec
extends Resource
## Data-driven business definition.

@export var id := "repair_shop"
@export var display_name := "Ironline Repairs"
@export var category := "repair"
@export var district := "industrial"
@export var price := 12000
@export var base_income := 900
@export var daily_expense := 250
@export var upgrade_cost := 9000
@export var max_level := 5
@export var employees := 2
@export var description := "A working repair bay. Steady money if you keep parts on the shelf."
@export var position := Vector3(0, 0, 0)

func income_at(level: int) -> int:
	return int(round(base_income * (1.0 + 0.45 * (level - 1))))

func expense_at(level: int) -> int:
	return int(round(daily_expense * (1.0 + 0.22 * (level - 1))))

func upgrade_price(level: int) -> int:
	return int(round(upgrade_cost * pow(1.6, level - 1)))
