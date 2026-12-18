class_name SystemFormation
extends RefCounted
## Formazione di un sistema planetario dalle leggi fisiche (vedi Astro). Matematica pura, ripetibile dal seme.
##
## 1. Le orbite sono spaziate in proporzione (come nei sistemi veri) e scalano con la luce della stella.
## 2. Dentro la linea della neve c'è solo roccia: pianeti piccoli. Oltre, il ghiaccio fa crescere nuclei grossi
##    che, se c'è gas, diventano giganti gassosi; altrimenti giganti di ghiaccio o mondi ghiacciati.
## 3. Il raggio viene dalla massa (Chen e Kipping). La temperatura dall'equilibrio con la stella.
## 4. L'atmosfera è quella che il corpo riesce a trattenere (criterio di Jeans) e che il vento della stella non strappa.
##    L'effetto serra viene dai gas rimasti. Dove c'è acqua liquida l'anidride carbonica finisce nelle rocce (come sulla Terra);
##    dove non c'è resta nell'aria (come su Venere).
## 5. Le lune stanno tra il limite di Roche e metà del raggio di Hill. Quelle dei giganti sono piccole
##    (circa 2 decimillesimi della massa del pianeta) e le maree le scaldano. Dentro il limite di Roche nasce un anello.

const MAX_PLANETS: int = 6
## Fascia di detriti dell'ultimo sistema costruito (UA dal centro; 0 = nessuna). La legge chi ha chiamato build().
static var last_belt_au: float = 0.0
const MAX_MOONS: int = 5
const LETTERS: Array[String] = ["a", "b", "c", "d"]
const ROMAN: Array[String] = ["I", "II", "III", "IV", "V", "VI", "VII"]


static func build(star: StarData, matter: PackedFloat32Array, rng: RandomNumberGenerator) -> Array[PlanetData]:
	var lum: float = star.luminosity_solar
	var remnant: bool = star.remnant
	# Attorno a un resto stellare restano pochi mondi sopravvissuti, su orbite che non dipendono più dalla luce.
	var scale: float = rng.randf_range(0.25, 0.6) if remnant else sqrt(lum)
	var snow: float = scale * 2.7
	var solids: float = (matter[BigBangSim.Element.SILICON] + matter[BigBangSim.Element.METAL]) * 0.5
	var richness: float = clampf(solids - 0.5, 0.0, 1.0)
	# Il caso decide se il disco di polvere attorno alla stella neonata dura abbastanza da fare pianeti.
	# Spesso non dura: una stella vicina lo spazza via, la stella stessa lo soffia, o la polvere era troppo poca.
	# Con poca polvere di stelle (silicio e metallo) è più probabile che non nasca niente.
	var no_disk: float = clampf(0.42 - 0.5 * (solids - 0.5), 0.06, 0.5) + (0.2 if star.mass_solar > 3.0 else 0.0)
	if remnant:
		no_disk = 0.6
	var count: int = 0
	last_belt_au = 0.0
	if rng.randf() >= no_disk:
		count = clampi(roundi(rng.randf_range(0.6, 5.6) * lerpf(0.75, 1.25, richness)), 1, MAX_PLANETS)
		if remnant:
			count = clampi(count - 2, 1, 4)
	elif rng.randf() < 0.55:
		# Niente pianeti, ma restano i detriti: una fascia di sassi e polvere che non si è mai unita.
		last_belt_au = scale * rng.randf_range(0.8, 3.0)
	var planets: Array[PlanetData] = []
	var a: float = scale * rng.randf_range(0.2, 0.6)
	for i: int in count:
		var p := PlanetData.new()
		var mass: float
		if a > snow:
			var core: float = rng.randf_range(1.0, 16.0) * (solids + matter[BigBangSim.Element.ICE]) * 0.5
			# I giganti gassosi sono più rari attorno alle stelle piccole (lo dicono i censimenti dei pianeti).
			var gas_chance: float = clampf(0.9 * matter[BigBangSim.Element.GAS], 0.0, 0.95) * (1.0 if a < snow * 6.0 else 0.35) * clampf(0.35 + star.mass_solar, 0.4, 1.0)
			if core > 5.0 and rng.randf() < gas_chance and not remnant:
				p.kind = PlanetData.Kind.GAS_GIANT
				mass = exp(rng.randf_range(log(40.0), log(1300.0)))
			elif core > 4.0:
				p.kind = PlanetData.Kind.ICE_GIANT
				mass = rng.randf_range(9.0, 26.0)
			else:
				mass = exp(rng.randf_range(log(0.03), log(1.5)))
		else:
			mass = exp(rng.randf_range(log(0.1), log(6.0))) * lerpf(0.7, 1.3, richness)
		p.mass_earth = mass
		p.semi_major_axis_au = a
		p.eccentricity = rng.randf_range(0.0, 0.1) if rng.randf() < 0.75 else rng.randf_range(0.1, 0.3)
		planets.append(p)
		a *= rng.randf_range(1.55, 2.4) * (1.2 if p.kind == PlanetData.Kind.GAS_GIANT else 1.0)
	# Giove caldo: a volte un gigante migra fino a ridosso della stella.
	if not remnant and rng.randf() < 0.1:
		for p: PlanetData in planets:
			if p.kind == PlanetData.Kind.GAS_GIANT:
				p.semi_major_axis_au = scale * rng.randf_range(0.04, 0.09)
				p.eccentricity = rng.randf_range(0.0, 0.04)
				break
	planets.sort_custom(func(x: PlanetData, y: PlanetData) -> bool: return x.semi_major_axis_au < y.semi_major_axis_au)
	# Fascia di asteroidi: appena dentro l'orbita del primo gigante gassoso la sua gravità impedisce ai sassi di unirsi
	# (è quello che ha fatto Giove con la fascia tra Marte e lui).
	for i: int in range(1, planets.size()):
		if planets[i].kind == PlanetData.Kind.GAS_GIANT and planets[i].semi_major_axis_au > planets[i - 1].semi_major_axis_au * 1.7:
			last_belt_au = planets[i].semi_major_axis_au * 0.62
			break
	for i: int in planets.size():
		var p: PlanetData = planets[i]
		# Le maree rendono circolari le orbite strette (periodi sotto qualche giorno): niente orbite schiacciate a ridosso della stella.
		var period_days: float = 365.25 * OrbitMath.period_years(p.semi_major_axis_au, star.mass_solar)
		p.eccentricity *= smoothstep(4.0, 30.0, period_days)
		p.display_name = "%s %s" % [star.display_name, ROMAN[i]]
		_finish(p, star, matter, snow, rng, 0.0)
	# Lune.
	var moons: Array[PlanetData] = []
	for i: int in planets.size():
		if moons.size() >= MAX_MOONS:
			break
		var parent: PlanetData = planets[i]
		var wanted: int = 0
		match parent.kind:
			PlanetData.Kind.GAS_GIANT:
				wanted = rng.randi_range(1, 3)
			PlanetData.Kind.ICE_GIANT:
				wanted = rng.randi_range(0, 2)
			_:
				wanted = 1 if parent.mass_earth > 0.3 and rng.randf() < 0.3 else 0
		var hill_km: float = Astro.hill_radius_au(_periapsis(parent), parent.mass_earth, star.mass_solar) / Astro.EARTH_RADIUS_AU * Astro.EARTH_RADIUS_KM
		var radius_km: float = parent.radius_earth * Astro.EARTH_RADIUS_KM
		var giant: bool = parent.kind != PlanetData.Kind.ROCKY
		var distance: float = radius_km * (rng.randf_range(5.0, 8.0) if giant else rng.randf_range(25.0, 60.0))
		var letter: int = 0
		for k: int in wanted:
			if moons.size() >= MAX_MOONS or distance > hill_km * 0.45:
				break
			var m := PlanetData.new()
			m.parent = i
			# Massa: una grande luna da impatto per i pianeti rocciosi; per i giganti circa 2/10.000 del pianeta in tutto.
			if giant:
				m.mass_earth = parent.mass_earth * 2.0e-4 * rng.randf_range(0.15, 1.0)
			else:
				m.mass_earth = parent.mass_earth * rng.randf_range(0.004, 0.02)
			var icy: bool = parent.semi_major_axis_au > snow * 0.8
			var moon_density: float = rng.randf_range(1.6, 2.2) if icy else rng.randf_range(3.0, 3.6)
			m.radius_earth = Astro.radius_from_density(m.mass_earth, moon_density)
			m.moon_distance_km = distance
			# Lune vicine in risonanza tra loro restano su orbite un po' schiacciate: è questo che le scalda.
			m.moon_eccentricity = rng.randf_range(0.002, 0.007) if giant and wanted > 1 else rng.randf_range(0.0, 0.06) * (0.3 if giant else 1.0)
			var roche_km: float = radius_km * Astro.roche_limit_radii(Astro.density(parent.mass_earth, parent.radius_earth), moon_density)
			if distance < roche_km:
				parent.rings = true
				distance *= 1.6
				continue
			m.semi_major_axis_au = parent.semi_major_axis_au
			m.eccentricity = parent.eccentricity
			m.display_name = "%s%s" % [parent.display_name, LETTERS[letter]]
			letter += 1
			var tidal: float = Astro.tidal_heat_wm2(parent.mass_earth, m.radius_earth, distance, m.moon_eccentricity)
			_finish(m, star, matter, snow, rng, tidal)
			moons.append(m)
			# 1,59 volte più lontano = periodo doppio (risonanza 2:1, come Io, Europa e Ganimede).
			distance *= 1.59 if giant else 2.0
		if giant and not parent.rings and rng.randf() < 0.3:
			parent.rings = true
	planets.append_array(moons)
	return planets


static func _periapsis(p: PlanetData) -> float:
	return p.semi_major_axis_au * (1.0 - p.eccentricity)


## Completa un corpo: raggio, temperatura, gas trattenuti, acqua, colore.
static func _finish(p: PlanetData, star: StarData, matter: PackedFloat32Array, snow: float, rng: RandomNumberGenerator, tidal_wm2: float) -> void:
	var lum: float = star.luminosity_solar
	var a: float = p.semi_major_axis_au
	var beyond: bool = a > snow
	var moon: bool = p.parent >= 0
	var m: float = p.mass_earth
	p.phase_at_epoch = rng.randf_range(0.0, TAU)
	p.obliquity_deg = rng.randf_range(0.0, 35.0)
	p.eccentricity_amplitude = minf(p.eccentricity * 0.5, 0.06) + rng.randf_range(0.0, 0.03)
	p.eccentricity_period_years = rng.randf_range(55000.0, 120000.0)
	p.obliquity_amplitude_deg = rng.randf_range(1.0, 6.0)
	p.obliquity_period_years = rng.randf_range(28000.0, 48000.0)
	p.periapsis_deg = rng.randf_range(0.0, 360.0)
	p.precession_period_years = rng.randf_range(140000.0, 420000.0) * (1.0 if rng.randf() < 0.5 else -1.0)
	p.inclination_deg = rng.randf_range(-5.0, 5.0)
	p.tidal_heat_wm2 = tidal_wm2
	if not moon:
		# Anche la stella scalda con le maree i pianeti vicini su orbite schiacciate.
		p.tidal_heat_wm2 = Astro.tidal_heat_wm2(star.mass_solar / Astro.EARTH_MASS_IN_SUNS, Astro.planet_radius(m),
			a / Astro.EARTH_RADIUS_AU * Astro.EARTH_RADIUS_KM, p.eccentricity)
	if p.kind != PlanetData.Kind.ROCKY:
		_finish_giant(p, lum, rng)
		return
	if not moon:
		p.radius_earth = (Astro.radius_from_density(m, 2.2) if beyond and m < 0.15 else Astro.planet_radius(m)) * rng.randf_range(0.96, 1.04)
	var water_raw: float = matter[BigBangSim.Element.ICE] * (rng.randf_range(0.5, 1.0) if beyond
		else rng.randf_range(0.5, 1.3) * lerpf(0.08, 0.6, clampf(a / snow, 0.0, 1.0)))
	var carbon: float = matter[BigBangSim.Element.CARBON]
	p.volcanism = clampf((0.12 + 0.3 * sqrt(m) + rng.randf_range(-0.08, 0.2)) * lerpf(0.7, 1.3, clampf(matter[BigBangSim.Element.METAL] - 0.5, 0.0, 1.0))
		+ 0.6 * smoothstep(0.05, 2.0, p.tidal_heat_wm2), 0.02, 1.0)
	p.minerals = clampf(matter[BigBangSim.Element.SILICON] * rng.randf_range(0.1, 0.9), 0.0, 1.0)
	p.hydrocarbons = clampf(carbon * (rng.randf_range(0.3, 1.0) if beyond else rng.randf_range(0.0, 0.25)), 0.0, 1.0)
	# L'ammoniaca condensa solo al freddo, insieme ai ghiacci; lo zolfo esce dai vulcani.
	p.ammonia = clampf(matter[BigBangSim.Element.ICE] * (0.6 if beyond else 0.06), 0.0, 1.0)
	p.sulfur = clampf(p.volcanism * 1.2 * lerpf(0.6, 1.4, clampf(matter[BigBangSim.Element.METAL] - 0.5, 0.0, 1.0)), 0.0, 1.0)
	# Quanto di ogni gas il corpo ha ricevuto e quanto ne trattiene (Jeans + vento della stella).
	var t_bare: float = Astro.equilibrium_temperature_k(lum, a, 0.2)
	var exo: float = maxf(t_bare * 1.8, 60.0)
	var wind: float = (0.3 + star.radiation * 3.0) * minf(lum, 4.0) / (a * a) if lum > 0.0005 else star.radiation / (a * a)
	# Una luna è riparata dal campo magnetico del suo pianeta.
	var keep: float = 1.0 / (1.0 + wind / (4.0 * m * m) * (0.15 if moon else 1.0))
	var r: float = p.radius_earth
	var n2: float = rng.randf_range(0.4, 1.6) * (3.0 if beyond else 1.0) * Astro.gas_retention(m, r, exo, 28.0) * keep
	var co2_max: float = carbon * p.volcanism * rng.randf_range(20.0, 120.0) * Astro.gas_retention(m, r, exo, 44.0) * keep
	var h2: float = (matter[BigBangSim.Element.GAS] * rng.randf_range(0.0, 3.0) if m > 2.0 else 0.0) * Astro.gas_retention(m, r, exo, 2.3) * keep
	var ch4: float = p.hydrocarbons * 0.4 * Astro.gas_retention(m, r, exo, 16.0) * keep
	var vapor_keep: float = Astro.gas_retention(m, r, exo, 18.0) * keep
	# Termostato del carbonio (ciclo carbonati-silicati): dove l'acqua può restare liquida, la pioggia porta
	# l'anidride carbonica nelle rocce e i vulcani la restituiscono. Qui si calcolano i due estremi (quasi niente CO2
	# nell'aria, tutta la CO2 nell'aria) e il punto di partenza con la stella giovane e debole; poi è la simulazione
	# a muoverlo nel tempo (vedi AtmosphereSystem).
	var young: float = lum if star.remnant else lum * Astro.brightening(0.0)
	var ice_albedo: float = lerpf(0.3, 0.6, smoothstep(0.1, 0.4, water_raw))
	var co2_floor: float = minf(0.0003, co2_max)
	var wet: bool = water_raw > 0.1 and n2 + co2_max > 0.006 and p.volcanism > 0.1
	# Al freddo più di 8 bar di CO2 non restano nell'aria: condensano in nubi e ghiaccio secco. È il limite esterno della zona abitabile.
	var co2_snow: float = minf(co2_max, Astro.CO2_LIMIT_BAR)
	var co2: float = co2_max
	if wet:
		var low: Array = _climate(young, a, n2, co2_floor, ch4, h2, water_raw, vapor_keep, ice_albedo)
		if (low[0] as float) >= 278.0:
			co2 = co2_floor
		elif (_climate(young, a, n2, co2_snow, ch4, h2, water_raw, vapor_keep, ice_albedo)[0] as float) >= 278.0:
			var lo: float = co2_floor
			var hi: float = co2_snow
			for step: int in 14:
				var mid: float = sqrt(lo * hi)
				if (_climate(young, a, n2, mid, ch4, h2, water_raw, vapor_keep, ice_albedo)[0] as float) < 280.0:
					lo = mid
				else:
					hi = mid
			co2 = hi
		else:
			co2 = co2_snow
	var now: Array = _climate(young, a, n2, co2, ch4, h2, water_raw, vapor_keep, ice_albedo)
	var surface: float = now[0]
	var pressure: float = now[2]
	var tau: float = now[3]
	var gases := PackedFloat32Array([h2, now[5], now[4], n2, now[6]])
	# Riferimento: spessore 0,5.
	var to_ref: float = 0.5 / maxf(pressure / (pressure + 1.0), 0.001)
	p.albedo = now[7]
	p.ice_albedo = ice_albedo
	p.gases = gases
	p.atmosphere_start = pressure / (pressure + 1.0)
	p.greenhouse_tau = tau * to_ref if pressure > 0.0001 else 0.0
	if wet:
		p.greenhouse_tau_min = minf(p.greenhouse_tau, Astro.optical_depth(h2, 0.0, 0.0, n2, co2_floor) * to_ref)
		p.greenhouse_tau_snow = maxf(p.greenhouse_tau_min, Astro.optical_depth(h2, ch4, 0.0, n2, co2_snow) * to_ref)
		p.greenhouse_tau_max = maxf(p.greenhouse_tau, Astro.optical_depth(h2, ch4, vapor_keep * water_raw * 0.07, n2, co2_max) * to_ref)
	p.water_start = clampf(water_raw, 0.0, 1.0)
	# Oceano sotto il ghiaccio: serve ghiaccio in superficie e calore da sotto (maree o radioattività della roccia).
	var inner_heat: float = p.tidal_heat_wm2 + 0.087 * m / (p.radius_earth * p.radius_earth) * 0.5
	p.subsurface_ocean = smoothstep(0.004, 0.06, inner_heat) if surface < 260.0 and water_raw > 0.25 else 0.0
	# Colore della roccia: rossiccia e chiara al caldo, grigio-bruna nel mezzo, azzurro-grigia al gelo.
	if surface > 330.0:
		p.base_color = Color.from_hsv(rng.randf_range(0.02, 0.11), rng.randf_range(0.35, 0.6), rng.randf_range(0.5, 0.72))
	elif surface > 230.0:
		p.base_color = Color.from_hsv(rng.randf_range(0.06, 0.16), rng.randf_range(0.25, 0.5), rng.randf_range(0.45, 0.65))
	else:
		p.base_color = Color.from_hsv(rng.randf_range(0.5, 0.66), rng.randf_range(0.12, 0.35), rng.randf_range(0.5, 0.72))


## Clima di un corpo roccioso per una data quantità di gas:
## [temperatura al suolo, albedo con i ghiacci, pressione, tau, vapore, metano, CO2 nell'aria, albedo senza ghiacci].
static func _climate(lum: float, a: float, n2: float, co2: float, ch4: float, h2: float, water_raw: float,
		vapor_keep: float, ice_albedo: float) -> Array:
	var albedo: float = 0.2
	var bare: float = 0.2
	var surface: float = Astro.equilibrium_temperature_k(lum, a, albedo)
	var pressure: float = 0.0
	var tau: float = 0.0
	var vapor: float = 0.0
	var methane: float = 0.0
	var dioxide: float = 0.0
	for pass_index: int in 4:
		vapor = Astro.water_vapor_bar(water_raw, minf(surface, 420.0)) * vapor_keep
		# Sopra i 220 K circa il metano viene distrutto dalla luce; sotto i 195 K la CO2 gela in ghiaccio secco.
		methane = ch4 * (1.0 - smoothstep(120.0, 220.0, surface))
		dioxide = co2 * (0.02 + 0.98 * smoothstep(150.0, 195.0, surface))
		pressure = h2 + methane + vapor + n2 + dioxide
		tau = Astro.optical_depth(h2, methane, vapor, n2, dioxide)
		# Nubi e aria densa riflettono più luce.
		bare = 0.12 + 0.18 * smoothstep(0.02, 0.6, pressure) + 0.45 * smoothstep(3.0, 40.0, pressure)
		albedo = maxf(bare, ice_albedo) if surface < 265.0 and water_raw > 0.1 else bare
		surface = Astro.equilibrium_temperature_k(lum, a, albedo) * Astro.greenhouse_factor(tau)
	return [surface, albedo, pressure, tau, vapor, methane, dioxide, bare]


static func _finish_giant(p: PlanetData, lum: float, rng: RandomNumberGenerator) -> void:
	var gas: bool = p.kind == PlanetData.Kind.GAS_GIANT
	p.radius_earth = Astro.planet_radius(p.mass_earth) * rng.randf_range(0.95, 1.08)
	p.albedo = rng.randf_range(0.3, 0.5)
	p.atmosphere_start = 1.0
	p.greenhouse_tau = 0.0
	p.water_start = 0.0
	p.volcanism = 0.0
	p.minerals = 0.0
	p.hydrocarbons = 0.6 if not gas else 0.2
	p.gases = PackedFloat32Array([1.0, 0.02 if gas else 0.15, 0.0, 0.0, 0.0])
	# Colore delle nubi dalla temperatura (classi di Sudarsky): ammoniaca beige, acqua bianca, cielo blu senza nubi,
	# poi grigio scuro e infine silicati roventi. I giganti di ghiaccio sono azzurri per il metano.
	var t: float = Astro.equilibrium_temperature_k(lum, p.semi_major_axis_au, p.albedo)
	if not gas:
		p.base_color = Color.from_hsv(rng.randf_range(0.5, 0.6), rng.randf_range(0.35, 0.6), rng.randf_range(0.7, 0.9))
	elif t < 150.0:
		p.base_color = Color.from_hsv(rng.randf_range(0.06, 0.11), rng.randf_range(0.3, 0.5), rng.randf_range(0.75, 0.9))
	elif t < 250.0:
		p.base_color = Color.from_hsv(rng.randf_range(0.1, 0.16), rng.randf_range(0.05, 0.2), rng.randf_range(0.88, 0.97))
	elif t < 800.0:
		p.base_color = Color.from_hsv(rng.randf_range(0.58, 0.64), rng.randf_range(0.55, 0.75), rng.randf_range(0.55, 0.75))
	elif t < 1400.0:
		p.base_color = Color.from_hsv(rng.randf_range(0.6, 0.7), rng.randf_range(0.1, 0.25), rng.randf_range(0.3, 0.45))
	else:
		p.base_color = Color.from_hsv(rng.randf_range(0.03, 0.08), rng.randf_range(0.5, 0.7), rng.randf_range(0.6, 0.8))


## Quanto il sistema, appena formato, offre alla vita: 0..1. Serve alla galassia per i sistemi che nessuno guarda.
static func habitability(data: SystemData) -> float:
	var best: float = 0.0
	var lum: float = data.star.luminosity_solar
	for p: PlanetData in data.planets:
		var t_eq: float = Astro.equilibrium_temperature_k(lum, p.semi_major_axis_au, p.albedo)
		var score: float = 0.0
		if p.kind != PlanetData.Kind.ROCKY:
			score = 0.45 if t_eq * 1.1 < 330.0 else 0.0
		else:
			var t: float = t_eq * Astro.greenhouse_factor(p.greenhouse_tau * p.atmosphere_start / 0.5)
			if p.water_start > 0.1 and p.atmosphere_start > 0.006:
				# Con il termostato del carbonio il mondo regge un intervallo largo di luce.
				var reach: float = 0.85 if p.greenhouse_tau_max > p.greenhouse_tau_min else 0.0
				score = maxf(score, maxf(reach * smoothstep(250.0, 275.0, t) * (1.0 - smoothstep(320.0, 360.0, t)), exp(-pow((t - 288.0) / 30.0, 2.0))))
			score = maxf(score, 0.7 * p.subsurface_ocean)
			score = maxf(score, 0.8 * p.hydrocarbons * exp(-pow((t - 105.0) / 25.0, 2.0)) * smoothstep(0.02, 0.2, p.atmosphere_start))
			score = maxf(score, 0.5 * p.minerals * exp(-pow((t - 230.0) / 130.0, 2.0)))
			score = maxf(score, 0.7 * p.ammonia * exp(-pow((t - 215.0) / 22.0, 2.0)) * smoothstep(0.02, 0.2, p.atmosphere_start))
			score = maxf(score, 0.6 * p.sulfur * exp(-pow((t - 400.0) / 90.0, 2.0)) * smoothstep(0.2, 0.5, p.atmosphere_start))
		best = maxf(best, score)
	return best
