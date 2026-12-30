extends RefCounted
## 다른 별의 진짜 행성 6천여 곳(data/cosmos/hosts.json, NASA Exoplanet Archive)을 천체 카탈로그의 꼴로 바꿔 준다.
## 자료에 없는 값은 null 로 두거나, 물리 법칙으로 셈하고 셈한 값이라고 적는다. 난수는 쓰지 않는다. 같은 이름이면 늘 같은 행성이다.
##
## id: 행성은 "exo:<공식 이름>"(exo:Kepler-186 f), 별은 "star:<공식 이름>".
## 이미 손으로 만든 식구(프록시마, 트라피스트-1…)의 행성은 카탈로그에 있던 id 를 그대로 쓴다.

const Say := preload("res://src/core/say.gd")
const Cosmos := preload("res://src/catalog/cosmos.gd")
const Terrain := preload("res://src/colony/terrain_generator.gd")

const PLANET := "exo:"
const STAR := "star:"
## 손으로 만든 식구의 별
const ROOTS := {"Proxima Cen": "proxima", "tau Cet": "tauceti", "TRAPPIST-1": "trappist1", "Kepler-16": "kepler16", "PSR B1257+12": "psr1257"}
## 그 식구에 이미 있는 행성
const KNOWN := {
	"Proxima Cen b": "proxima.b", "Proxima Cen d": "proxima.d",
	"TRAPPIST-1 b": "trappist1.b", "TRAPPIST-1 c": "trappist1.c", "TRAPPIST-1 d": "trappist1.d", "TRAPPIST-1 e": "trappist1.e",
	"TRAPPIST-1 f": "trappist1.f", "TRAPPIST-1 g": "trappist1.g", "TRAPPIST-1 h": "trappist1.h", "Kepler-16 b": "kepler16.b",
	"PSR B1257+12 b": "psr1257.b", "PSR B1257+12 c": "psr1257.c", "PSR B1257+12 d": "psr1257.d",
}
## 이웃과 이야기를 따로 지어 둔 곳. 여기서 만들지 않는다.
const OWN_WORLD: Array = ["proxima.b", "trappist1.e", "psr1257.c"]

const SIZED := 1               ## 별 앞을 지나는 것을 보고 크기를 쟀다
const WEIGHED := 2             ## 무게를 쟀다
const AT_LEAST := 4            ## 무게가 '적어도 이만큼'이다
const DOUBTED := 8             ## 정말 있는지 다투는 중이다
const AROUND_TWO := 16         ## 별 둘을 한꺼번에 돈다
const WARMTH_RECKONED := 32    ## 온도를 여기서 셈했다
const ROAD_RECKONED := 64      ## 궤도 크기나 주기를 여기서 셈했다

enum {NAME, PERIOD, RADIUS, WARMTH, YEAR, MASS, AWAY, ROUND, METHOD, FACILITY, FLAGS}   ## 행성 줄의 칸
enum {HOST_NAME, PLACE, KELVIN, STARS, PLANETS, STAR_RADIUS, STAR_MASS, STAR_LIGHT, SEEN}   ## 별 줄의 칸

const EARTH_KM := 6371.0084
const EARTH_KG := 5.9722e24
const EARTH_PULL := 9.80665
const SUN_KM := 695700.0
const AU_KM := 149597870.7
const GREEK := {"alf": "알파", "bet": "베타", "gam": "감마", "gam1": "감마1", "del": "델타", "eps": "엡실론", "zet": "제타", "eta": "에타", "tet": "세타", "iot": "요타",
		"kap": "카파", "lam": "람다", "mu": "뮤", "nu": "뉴", "xi": "크시", "omi": "오미크론", "pi": "파이", "rho": "로", "sig": "시그마", "sig1": "시그마1",
		"tau": "타우", "ups": "입실론", "phi": "피", "chi": "키", "psi": "프시", "psi1": "프시1", "ome": "오메가", "b": "b"}
const SKY := {"And": "안드로메다", "Aqr": "물병", "Aql": "독수리", "Ari": "양", "Aur": "마차부", "Boo": "목동", "Cnc": "게", "CMa": "큰개", "Cas": "카시오페이아",
		"Cen": "센타우루스", "Cep": "세페우스", "Cet": "고래", "Com": "머리털", "CrB": "북쪽왕관", "Cyg": "백조", "Del": "돌고래", "Dra": "용", "Eri": "에리다누스",
		"Gem": "쌍둥이", "Her": "헤라클레스", "Ind": "인디언", "Leo": "사자", "Lib": "천칭", "Lyn": "살쾡이", "Oct": "팔분의", "Oph": "뱀주인", "Peg": "페가수스",
		"Pic": "화가", "Psc": "물고기", "Sco": "전갈", "Ser": "뱀", "Sex": "육분의", "Tau": "황소", "UMa": "큰곰", "UMi": "작은곰", "Vir": "처녀"}
## 다른 말에서는 별자리의 라틴어 소유격으로 부른다
const GENITIVE := {"And": "Andromedae", "Aqr": "Aquarii", "Aql": "Aquilae", "Ari": "Arietis", "Aur": "Aurigae", "Boo": "Boötis", "Cnc": "Cancri", "CMa": "Canis Majoris",
		"Cas": "Cassiopeiae", "Cen": "Centauri", "Cep": "Cephei", "Cet": "Ceti", "Com": "Comae Berenices", "CrB": "Coronae Borealis", "Cyg": "Cygni", "Del": "Delphini",
		"Dra": "Draconis", "Eri": "Eridani", "Gem": "Geminorum", "Her": "Herculis", "Ind": "Indi", "Leo": "Leonis", "Lib": "Librae", "Lyn": "Lyncis", "Oct": "Octantis",
		"Oph": "Ophiuchi", "Peg": "Pegasi", "Pic": "Pictoris", "Psc": "Piscium", "Sco": "Scorpii", "Ser": "Serpentis", "Sex": "Sextantis", "Tau": "Tauri",
		"UMa": "Ursae Majoris", "UMi": "Ursae Minoris", "Vir": "Virginis"}
const GENITIVE_RU := {"And": "Андромеды", "Aqr": "Водолея", "Aql": "Орла", "Ari": "Овна", "Aur": "Возничего", "Boo": "Волопаса", "Cnc": "Рака", "CMa": "Большого Пса",
		"Cas": "Кассиопеи", "Cen": "Центавра", "Cep": "Цефея", "Cet": "Кита", "Com": "Волос Вероники", "CrB": "Северной Короны", "Cyg": "Лебедя", "Del": "Дельфина",
		"Dra": "Дракона", "Eri": "Эридана", "Gem": "Близнецов", "Her": "Геркулеса", "Ind": "Индейца", "Leo": "Льва", "Lib": "Весов", "Lyn": "Рыси", "Oct": "Октанта",
		"Oph": "Змееносца", "Peg": "Пегаса", "Pic": "Живописца", "Psc": "Рыб", "Sco": "Скорпиона", "Ser": "Змеи", "Sex": "Секстанта", "Tau": "Тельца",
		"UMa": "Большой Медведицы", "UMi": "Малой Медведицы", "Vir": "Девы"}
## 우리말로 부르는 이름이 있는 별과, 자료에 다른 이름으로 실린 별
const CALLED := {"Proxima Cen": "프록시마", "Barnard's star": "바너드별", "Teegarden's Star": "티가든별", "Kapteyn": "캅테인별", "KOI-351": "케플러-90",
		"alf Tau": "알데바란", "HD 62509": "폴룩스", "alf Ari": "하말", "bet UMi": "코카브", "gam1 Leo": "알기에바", "eps Tau": "아인", "8 UMi": "백두",
		"51 Peg": "페가수스자리 51", "TRAPPIST-1": "트라피스트-1"}
const NICKS := {"8 UMi b": "한라", "PSR B1257+12 b": "드라우그", "PSR B1257+12 d": "포베토르"}

static var _index: Dictionary = {}
static var _sorted: Dictionary = {}
static var _plains: Dictionary = {}     ## 공식 이름 → [별 번호, 행성 번호]
static var _stars: Dictionary = {}     ## 별의 이름 → 번호
static var _ids: Dictionary = {}       ## 손으로 만든 식구의 행성 id → 공식 이름
static var _traits: Dictionary = {}


static func _prepare() -> void:
	if not _index.is_empty():
		return
	var hosts := Cosmos.hosts()
	for at: int in range(hosts.size()):
		var host: Array = hosts[at]
		_stars[host[HOST_NAME]] = at
		for number: int in range((host[PLANETS] as Array).size()):
			_index[_full(host, host[PLANETS][number])] = [at, number]
	for name: String in KNOWN:
		_ids[KNOWN[name]] = name


## 공식 이름. 자료에는 별 이름과 겹치는 앞부분을 빼고 적어 두었다.
static func _full(host: Array, planet: Array) -> String:
	var label: String = planet[NAME]
	return "%s %s" % [host[HOST_NAME], label] if label.length() <= 4 else label


## 자료에 있는 외계행성인지(손으로 만든 곳도 포함한다)
static func is_real(id: Variant) -> bool:
	if not id is String:
		return false
	_prepare()
	return _index.has(id.trim_prefix(PLANET)) if id.begins_with(PLANET) else _ids.has(id)


## 여기서 마을을 만들어 주는 외계행성인지
static func has(id: Variant) -> bool:
	return is_real(id) and id not in OWN_WORLD and not (id.begins_with(PLANET) and KNOWN.has(id.trim_prefix(PLANET)))


static func official(id: String) -> String:
	_prepare()
	return id.trim_prefix(PLANET) if id.begins_with(PLANET) else str(_ids.get(id, id))


static func id_of(name: String) -> String:
	return KNOWN.get(name, PLANET + name)


## 별의 한 줄(cosmos hosts)과 그 안의 행성 한 줄에서 id 를 얻는다.
static func id_in(host: Array, planet: Array) -> String:
	return id_of(_full(host, planet))


static func star_id(host_name: String) -> String:
	return ROOTS.get(host_name, STAR + host_name)


static func count() -> int:
	_prepare()
	return _index.size()


## 손으로 만든 세 곳을 뺀, 마을을 만들어 주는 행성 모두(가까운 별부터)
static func ids() -> Array:
	_prepare()
	var out: Array = []
	for name: String in _index:
		var id := id_of(name)
		if id not in OWN_WORLD:
			out.append(id)
	return out


## 도감에서 넘겨 보는 차례. key: all, near, hot, cold, big, small. all 은 찾은 행성 모두를 가까운 별부터 늘어놓는다. 크기는 잰 것만, 온도는 아는 것만 넣는다.
static func sorted(key: String, most: int = 108) -> Array:
	if not _sorted.has(key):
		_prepare()
		var rows: Array = []
		for name: String in _index:
			var row := _row(name)
			var flags := int(row[FLAGS])
			if key in ["near", "all"]:
				rows.append([Cosmos.vector(Cosmos.hosts()[int(_index[name][0])][PLACE]).length() + float(_index[name][1]) * 1.0e-6, name])
			elif flags & DOUBTED:
				continue
			elif key in ["hot", "cold"] and row[WARMTH] != null and not flags & WARMTH_RECKONED:
				rows.append([float(row[WARMTH]) * (-1.0 if key == "hot" else 1.0), name])
			elif key in ["big", "small"] and row[RADIUS] != null and flags & SIZED:
				rows.append([float(row[RADIUS]) * (-1.0 if key == "big" else 1.0), name])
		rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		_sorted[key] = rows.map(func(entry: Array) -> String: return id_of(entry[1]))
	return (_sorted[key] as Array).duplicate() if key == "all" else (_sorted[key] as Array).slice(0, most)


static func _row(name: String) -> Array:
	return Cosmos.hosts()[int(_index[name][0])][PLANETS][int(_index[name][1])]


## 이름의 일부로 찾는다. 우리말 이름과 자료의 이름을 함께 보고, 빈칸과 줄표는 가리지 않는다.
static func search(words: String, most: int = 108) -> Array:
	_prepare()
	var key := _plain(words)
	var out: Array = []
	if key.is_empty():
		return out
	if _plains.is_empty():
		for name: String in _index:
			_plains[name] = _plain(name) + "|" + _plain(planet_name(id_of(name)))
	var ends := key.right(1).is_valid_int()
	for name: String in _plains:
		var at: int = _plains[name].find(key)
		if at < 0:
			continue
		# "케플러-9"를 적으면 케플러-9 b 가 케플러-93 b 보다 먼저 나온다
		var after: String = _plains[name].substr(at + key.length(), 1)
		var before: String = _plains[name].substr(at - 1, 1) if at > 0 else "|"
		out.append([(0 if before == "|" else 2) + (1 if ends and after.is_valid_int() else 0), name.length(), name])
	out.sort()
	return out.slice(0, most).map(func(entry: Array) -> String: return id_of(entry[2]))


static func _plain(words: String) -> String:
	return words.to_lower().replace(" ", "").replace("-", "")


static func host_index(id: String) -> int:
	_prepare()
	if id.begins_with(STAR):
		return int(_stars.get(id.trim_prefix(STAR), -1))
	for name: String in ROOTS:
		if ROOTS[name] == id.get_slice(".", 0):
			return int(_stars.get(name, -1))
	return int(_index[official(id)][0]) if _index.has(official(id)) else -1


static func host_of(id: String) -> Array:
	var at := host_index(id)
	return Cosmos.hosts()[at] if at >= 0 else []


static func row_of(id: String) -> Array:
	_prepare()
	var at: Array = _index.get(official(id), [])
	return Cosmos.hosts()[at[0]][PLANETS][at[1]] if not at.is_empty() else []


static func planets_of(at: int) -> Array:
	var host: Array = Cosmos.hosts()[at]
	return (host[PLANETS] as Array).map(func(planet: Array) -> String: return id_of(_full(host, planet)))


# ───────────────────────── 이름 ─────────────────────────

static func star_name(raw: String) -> String:
	if CALLED.has(raw):
		return Say.t(CALLED[raw])
	var words := raw.split(" ")
	if words.size() >= 2 and SKY.has(words[1]):
		# 별자리 이름이 들어 있는 별은 별자리부터 부른다: bet Pic → 화가자리 베타
		var first := Say.t(GREEK.get(words[0], words[0]))
		if Say.tongue != "ko" and Say.tongue not in Say.SQUARE:
			return " ".join([first, (GENITIVE_RU if Say.tongue == "ru" else GENITIVE)[words[1]]] + Array(words.slice(2)))      # 51 Pegasi, Beta Pictoris
		return " ".join([Say.t("%s자리 %s") % [Say.t(SKY[words[1]]), first]] + Array(words.slice(2)))
	for pair: Array in [["Kepler-", Say.t("케플러-")], ["TRAPPIST-", Say.t("트라피스트-")], ["GJ ", Say.t("글리제 ")], ["Gl ", Say.t("글리제 ")], ["Wolf ", Say.t("볼프 ")], ["Ross ", Say.t("로스 ")], ["Qatar-", Say.t("카타르-")]]:
		if raw.begins_with(pair[0]):
			return pair[1] + raw.trim_prefix(pair[0])
	return raw


static func planet_name(id: String) -> String:
	var name := official(id)
	if NICKS.has(name):
		return Say.t(NICKS[name])
	var host := host_of(id)
	var label: String = row_of(id)[NAME]
	if host[HOST_NAME] in ["TRAPPIST-1", "Kepler-16"]:
		return star_name(host[HOST_NAME]) + label
	return "%s %s" % [star_name(host[HOST_NAME]), label.get_slice(" ", label.get_slice_count(" ") - 1) if label.length() > 4 else label]


# ───────────────────────── 셈 ─────────────────────────

## 무게 → 크기의 어림(지구 = 1). 작은 돌, 중간, 큰 가스 행성으로 나눈 꺾은선이다(Chen & Kipping 2017 의 가운데 선).
static func guess_radius(mass: float) -> float:
	if mass < 2.04:
		return 1.008 * pow(mass, 0.279)
	if mass < 132.0:
		return 0.808 * pow(mass, 0.589)
	return 17.74 * pow(mass, -0.044)


static func guess_mass(radius: float) -> float:
	if radius < 1.23:
		return pow(radius / 1.008, 1.0 / 0.279)
	return pow(minf(radius, 14.0) / 0.808, 1.0 / 0.589)


## 행성 하나의 성질. 글과 그림이 모두 여기서 나온다.
static func traits(id: String) -> Dictionary:
	if _traits.has(id):
		return _traits[id]
	var host := host_of(id)
	var row := row_of(id)
	if host.is_empty() or row.is_empty():
		return {}
	var flags := int(row[FLAGS])
	var radius: Variant = row[RADIUS]
	var mass: Variant = row[MASS]
	var sized := bool(flags & SIZED) and radius != null
	if radius == null:
		radius = guess_radius(float(mass)) if mass != null else 11.0
	var weighed := bool(flags & (WEIGHED | AT_LEAST)) and mass != null
	if mass == null:
		mass = guess_mass(float(radius))
	var kelvin: Variant = host[KELVIN]
	var warmth: Variant = row[WARMTH]
	var away: Variant = row[AWAY]
	var period: Variant = row[PERIOD]
	var star_mass := float(host[STAR_MASS]) if host[STAR_MASS] != null else 1.0
	# 별에 바짝 붙은 행성은 달처럼 늘 한쪽만 별을 볼 것이라고 어림한다.
	var facing: bool = away != null and float(away) < 0.12 * pow(star_mass, 0.34) and float(row[ROUND] if row[ROUND] != null else 0.0) < 0.12
	var place := Cosmos.vector(host[PLACE])
	var made := {
		"id": id, "official": official(id), "host": host[HOST_NAME], "star_name": star_name(host[HOST_NAME]), "name": planet_name(id),
		"radius": float(radius), "sized": sized, "mass": float(mass), "weighed": weighed, "at_least": bool(flags & AT_LEAST),
		"pull": float(mass) / (float(radius) * float(radius)), "period": period, "away": away, "warmth": warmth,
		"warmth_reckoned": bool(flags & WARMTH_RECKONED), "round": row[ROUND], "year": int(row[YEAR]),
		"method": int(row[METHOD]), "facility": str(Cosmos.facilities()[int(row[FACILITY])]), "doubted": bool(flags & DOUBTED),
		"around_two": bool(flags & AROUND_TWO), "facing": facing, "place": place, "ly": place.length(),
		"kelvin": kelvin, "stars": int(host[STARS]), "family": (host[PLANETS] as Array).size(), "order": (host[PLANETS] as Array).find(row) + 1,
		"star_radius": host[STAR_RADIUS], "star_mass": host[STAR_MASS], "star_light": host[STAR_LIGHT], "seen": host[SEEN],
		"pulsar": int(row[METHOD]) == 8, "seed": Terrain.hash_string(official(id)),
	}
	made["density"] = 5.514 * float(mass) / pow(float(radius), 3.0) if sized and flags & WEIGHED else null
	made["young"] = int(row[METHOD]) == 3 and warmth != null and float(warmth) > 450.0
	made["climate"] = climate_of(made)
	_traits[id] = made
	return made


## 크기와 온도로 가른 열아홉 가지 날씨. 이름은 그림과 글에서 함께 쓴다.
static func climate_of(made: Dictionary) -> String:
	var radius: float = made["radius"]
	var warmth: Variant = made["warmth"]
	if made["pulsar"]:
		return "ash"
	if radius >= 3.5:
		if warmth == null:
			return "cloud_blue"
		for step: Array in [[1500.0, "cloud_fire"], [700.0, "cloud_ember"], [330.0, "cloud_dusk"], [170.0, "cloud_white"], [95.0, "cloud_cream"]]:
			if float(warmth) >= step[0]:
				return step[1]
		return "cloud_blue"
	if radius >= 1.8:
		# 바위가 녹을 만큼 뜨거운 데다 작거나 단단한 행성은 물 대신 용암이 어울린다.
		if warmth != null and float(warmth) >= 1200.0 and (radius < 2.2 or (made["density"] != null and float(made["density"]) >= 5.0)):
			return "lava"
		if warmth == null or float(warmth) < 240.0:
			return "sea_ice"
		return "sea_steam" if float(warmth) >= 480.0 else "sea_mist"
	if warmth == null:
		return "ice"
	if float(warmth) >= 1200.0:
		return "lava"
	if radius < 0.6:
		return "pebble"
	if float(warmth) >= 650.0:
		return "scorched"
	if float(warmth) >= 390.0:
		return "desert"
	if float(warmth) >= 310.0:
		return "dry"
	if float(warmth) >= 195.0:
		return "eyeball" if made["facing"] else "meadow"
	return "frost" if float(warmth) >= 120.0 else "ice"


## 우표값과 걸리는 시간. 멀수록 비싸지만, 열 배 멀어질 때마다 같은 만큼만 는다.
static func fare(id: String, rule: Dictionary) -> Dictionary:
	var place := Cosmos.vector(host_of(id)[PLACE])
	var steps := log(maxf(place.length(), 1.0)) / log(10.0)
	return {"fuel": int(round(float(rule.get("fuel", 120)) + float(rule.get("fuel_per_ten", 32)) * steps)),
			"ticks": int(round(float(rule.get("ticks", 32)) + float(rule.get("ticks_per_ten", 3)) * steps))}


# ───────────────────────── 카탈로그의 꼴 ─────────────────────────

## 이 별의 식구 가운데 카탈로그에 아직 없는 것들(별이 먼저 온다)
static func family_bodies(at: int) -> Array:
	var host: Array = Cosmos.hosts()[at]
	var out: Array = []
	if not ROOTS.has(host[HOST_NAME]):
		out.append(_star_body(host))
	for id: String in planets_of(at):
		if id.begins_with(PLANET):
			out.append(_planet_body(id, host))
	return out


static func _star_body(host: Array) -> Dictionary:
	var name: String = host[HOST_NAME]
	var known := {"distance_ly": "exoplanet_archive", "position": "exoplanet_archive", "landable": "game_rule"}
	var body := {
		"id": star_id(name), "parent_id": null, "name": "%s (%s)" % [star_name(name), name] if star_name(name) != name else name,
		"name_ko": star_name(name), "name_en": name, "kind": "star", "subtype": "host",
		"radius_km": float(host[STAR_RADIUS]) * SUN_KM if host[STAR_RADIUS] != null else null, "orbit_radius_km": null,
		"distance_ly": Cosmos.vector(host[PLACE]).length(), "galactic_ly": (host[PLACE] as Array).duplicate(), "landable": false,
		"mass_kg": float(host[STAR_MASS]) * 1.98847e30 if host[STAR_MASS] != null else null, "solar_masses": host[STAR_MASS],
		"temperature_k": host[KELVIN], "solar_radii": host[STAR_RADIUS], "solar_luminosities": host[STAR_LIGHT], "notes": [], "provenance": known,
	}
	for field: String in ["radius_km", "mass_kg", "temperature_k", "solar_luminosities"]:
		if body[field] != null:
			known[field] = "exoplanet_archive"
	return body


static func _planet_body(id: String, host: Array) -> Dictionary:
	var made := traits(id)
	var known := {"landable": "game_rule", "surface_gravity_ms2": "exoplanet_derived"}
	known["radius_km"] = "exoplanet_archive" if made["sized"] else "exoplanet_derived"
	known["mass_kg"] = "exoplanet_archive" if made["weighed"] else "exoplanet_derived"
	var notes: Array = [Say.t("궤도가 놓인 방향과 출발 위치는 알려지지 않아 그림용으로 정했습니다. 크기 비율과 도는 주기는 실제 값입니다.")]
	if not made["sized"]:
		notes.append(Say.t("반지름은 질량에서 어림한 값입니다."))
	if made["at_least"]:
		notes.append(Say.t("질량은 '적어도 이만큼'이라는 값입니다."))
	var body := {
		"id": id, "parent_id": star_id(host[HOST_NAME]), "name": "%s (%s)" % [made["name"], made["official"]] if made["name"] != made["official"] else made["name"],
		"name_ko": made["name"], "name_en": made["official"], "kind": "planet", "subtype": "gas" if made["radius"] >= 3.5 else "rocky",
		"radius_km": made["radius"] * EARTH_KM, "orbit_radius_km": null, "orbit_radius_au": made["away"], "distance_ly": null, "landable": true,
		"mass_kg": made["mass"] * EARTH_KG, "orbital_period_days": made["period"], "surface_gravity_ms2": made["pull"] * EARTH_PULL,
		"equilibrium_temperature_k": made["warmth"], "discovery_year": made["year"], "notes": notes, "provenance": known,
	}
	# 궤도를 모르는 몇 곳은 식구 그림에서만 쓸 자리를 순서대로 준다.
	var away: float = float(made["away"]) if made["away"] != null else 2.0 * float(made["order"])
	var days: float = float(made["period"]) if made["period"] != null else 365.25 * pow(away, 1.5)
	if made["away"] != null:
		body["orbit_radius_km"] = away * AU_KM
		known["orbit_radius_km"] = "exoplanet_archive"
	if made["period"] != null:
		known["orbital_period_days"] = "exoplanet_archive"
	body["elements"] = {"model": "kepler_fixed", "epoch_jd": 2451545.0, "a_km": away * AU_KM, "e": clampf(float(made["round"]) if made["round"] != null else 0.0, 0.0, 0.95),
			"i_deg": 0.0, "node_deg": 0.0, "arg_peri_deg": 0.0, "mean_anomaly_deg": float(int(made["seed"]) % 360), "period_days": days}
	known["elements"] = "exoplanet_derived"
	known["position"] = "exoplanet_derived"
	return body
