extends RefCounted
## 실제 좌표(km, 광년) → 화면 좌표 변환.
## 실제 거리와 크기는 차이가 너무 커서 그대로는 볼 수 없으므로 거듭제곱 압축을 쓴다.
## 방향(각도)은 실제 그대로 두고, 거리와 반지름만 압축한다. 화면에는 "축척 왜곡" 안내를 띄운다.

const EARTH_RADIUS_KM := 6371.0084
const ORBIT_UNIT := 40.0        # 1 au 가 화면 40 단위
const ORBIT_POWER := 0.5        # 거리 = 40 × au^0.5
const RADIUS_UNIT := 0.9        # 지구 반지름이 화면 0.9 단위
const RADIUS_POWER := 0.4       # 반지름 = 0.9 × (R/R지구)^0.4
const MOON_ORBIT_FACTOR := 4.2  # 위성은 모행성 화면 반지름의 4.2배 거리에 둔다
const LY_UNIT := 30.0           # 인근 항성 지도: 1 광년이 30 단위


static func body_radius(radius_km: Variant) -> float:
	if radius_km == null:
		return 0.6
	return RADIUS_UNIT * pow(float(radius_km) / EARTH_RADIUS_KM, RADIUS_POWER)


static func orbit_distance(au: float) -> float:
	return ORBIT_UNIT * pow(maxf(au, 0.0), ORBIT_POWER)


## 황도 좌표(x 춘분점, z 북극) → Godot 좌표(y 위). 방향만 바꾸고 크기는 그대로.
static func to_world(ecliptic: PackedFloat64Array) -> Vector3:
	return Vector3(ecliptic[0], ecliptic[2], -ecliptic[1])


## 태양 중심 위치(km)를 압축한 화면 위치.
static func compress(heliocentric_km: PackedFloat64Array, au_km: float) -> Vector3:
	var x := heliocentric_km[0]
	var y := heliocentric_km[1]
	var z := heliocentric_km[2]
	var distance := sqrt(x * x + y * y + z * z)
	if distance < 1.0:
		return Vector3.ZERO
	var scale := orbit_distance(distance / au_km) / distance
	return Vector3(x * scale, z * scale, -y * scale)


## 부모 기준 위치(km)의 방향만 살려 위성을 배치한다.
static func satellite_offset(relative_km: PackedFloat64Array, parent_radius: float) -> Vector3:
	var direction := to_world(relative_km)
	if direction.length() < 1.0:
		return Vector3.ZERO
	return direction.normalized() * parent_radius * MOON_ORBIT_FACTOR


## 인근 항성 위치(광년)를 화면 위치로.
static func star_position(position_ly: PackedFloat64Array) -> Vector3:
	return to_world(position_ly) * LY_UNIT
