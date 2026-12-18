extends SceneTree
## Che sistemi nascono? Stampa stella, pianeti e lune di una galassia, con i valori fisici.
## Avvio: godot --headless --path . --script res://tests/formation_report.gd -- 7

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var seed_value: int = int(args[0]) if args.size() > 0 else 7
	var g := GalaxySim.new(load("res://data/galaxy/galassia_m2.tres"), seed_value, 0, RaiderMemory.new())
	for s: StarSystemState in g.systems:
		var data: SystemData = g.build_system_data(s.index)
		var life: String = "oltre il ciclo" if s.collapse_step > g.total_steps else SimClock.format_years(s.collapse_step * SimClock.STEP_YEARS)
		print("%s  %s  %.2f M  L %.4f  %d K  vita %s  adatto %.2f" % [s.display_name, StarCatalog.kind_name(s.star_kind),
			s.star_mass, data.star.luminosity_solar, roundi(data.star.temperature_k), life, s.orbit_fit])
		var sim := SolarSystemSim.new(data, s.seed_value, 0, RaiderMemory.new())
		for i: int in 250:
			sim.step()
		for p: PlanetState in sim.planets:
			var d: PlanetData = p.data
			var kind: String = ["roccia", "GAS", "GHIACCIO"][d.kind]
			var where: String = "  luna a %d km, marea %.2f W/m2" % [roundi(d.moon_distance_km), d.tidal_heat_wm2] if d.parent >= 0 else ""
			print("   %-12s %-8s %6.2f UA  %8.3f M  %5.2f R  %4d K  aria %.3f  tau %6.2f  acqua %.2f  oceano %.2f ghiaccio %.2f sotto %.2f  %s%s%s" % [
				d.display_name, kind, p.semi_major_axis_au, d.mass_earth, d.radius_earth, roundi(p.mean_temperature_k),
				p.atmosphere, p.greenhouse_tau_now(), p.water, p.ocean, p.ice_cover, p.subsurface,
				SurfaceSystem.world_type(p), " +anelli" if d.rings else "", where])
	quit(0)
