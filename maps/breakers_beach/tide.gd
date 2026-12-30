class_name BeachTide
extends Node3D
## The tide of the solo job. The sea lifts and runs up the beach as a gently sloping sheet;
## its edge crosses the hull and stops short of the lower road. Deeper water slows cars.

## Where the edge lies in world z when the job starts, and when time is up.
const LOW := -56.0
const HIGH := 12.0
## Fall of the sheet for each metre toward the sea.
const TILT := 0.019
## The sheet is hinged here, on the sea.
const HINGE := -62.0
const SHEET := Vector2(1400, 84)
const DRAG := 0.62
const MOST_DRAG := 0.38

var edge := LOW

var _sea: MeshInstance3D
var _sheet: MeshInstance3D
var _spray := {}


func setup(map: GameMap) -> void:
	_sea = map.find_child("Sea", true, false)
	var plane := PlaneMesh.new()
	plane.size = Vector2(SHEET.x, 640)
	_sea.mesh = plane
	var top := PlaneMesh.new()
	top.size = SHEET
	_sheet = TownKit.place(self, top, Transform3D.IDENTITY, MatLib.get_material(&"sea"))
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flow(0.0)


## share: 0 at low water, 1 when the job is lost.
func flow(share: float) -> void:
	edge = lerpf(LOW, HIGH, clampf(share, 0.0, 1.0))
	var high := level(HINGE)
	_sea.position = Vector3(0, high, HINGE - 320.0)
	var tilt := Basis(Vector3.RIGHT, atan(TILT))
	_sheet.transform = Transform3D(tilt, Vector3(0, high, HINGE) + tilt * Vector3(0, 0, SHEET.y * 0.5))


## Height of the water at world z.
func level(z: float) -> float:
	return (edge - z) * TILT


func wade(car: Car, dt: float) -> void:
	var at := car.global_position
	var deep := level(at.z) - maxf(at.y - 0.45, 0.0)
	if deep < 0.04 or at.z > edge:
		return
	car.drag_factor = maxf(car.drag_factor, minf(deep * DRAG, MOST_DRAG))
	_spray[car] = float(_spray.get(car, 0.0)) - dt
	if _spray[car] <= 0.0 and car.linear_velocity.length() > 7.0:
		_spray[car] = 0.16
		var from := at + car.global_basis.z * 1.5
		Fx.splash(get_parent(), Vector3(from.x, level(from.z) + 0.1, from.z), Color(0.78, 0.86, 0.82), 12)
