/// Used for all kinds of weather, ex. lavaland ash storms.
SUBSYSTEM_DEF(weather)
	name = "Weather"
	ss_flags = SS_BACKGROUND
	dependencies = list(
		/datum/controller/subsystem/mapping,
	)
	wait = 1 SECONDS
	runlevels = RUNLEVEL_GAME

	var/list/processing = list()
	var/list/eligible_zlevels = list()
	var/list/next_hit_by_zlevel = list() //Used by barometers to know when the next storm is coming
	var/lavaland_weather_enabled = TRUE
	var/list/lavaland_weather_weights = list()
	/// Reserved while area generation can yield, before the storm is visible.
	var/datum/weather/pending_lavaland_weather
	var/datum/weather/active_lavaland_weather
	/// An admin's replacement waits for the current weather to finish winding down.
	var/datum/weather/queued_lavaland_weather
	var/list/queued_lavaland_z_levels
	/// Type path chosen when the previous weather ends, so the radio can name the forecast.
	var/datum/weather/next_lavaland_weather
	/// The automatic event is scheduled separately from the earliest manual start.
	var/lavaland_weather_forecast_at = 0
	var/lavaland_weather_available_at = 0

/datum/controller/subsystem/weather/get_metrics()
	. = ..()
	var/list/custom_data = list()
	custom_data["processing"] = length(processing)
	.["custom"] = custom_data

/datum/controller/subsystem/weather/fire()
	// process active weather
	for(var/V in processing)
		var/datum/weather/our_event = V
		if(our_event.aesthetic || our_event.stage != MAIN_STAGE)
			continue
		our_event.fire()
		if(our_event.self_fire)
			continue
		for(var/mob/living/act_on as anything in GLOB.mob_living_list)
			if(our_event.can_weather_act(act_on))
				our_event.weather_act(act_on)

	// start random weather on relevant levels
	for(var/z in eligible_zlevels)
		var/possible_weather = eligible_zlevels[z]
		var/datum/weather/weather = pickweight(possible_weather)
		eligible_zlevels -= z
		if(run_weather(weather, list(text2num(z))))
			var/cooldown = rand(weather.weather_cooldown_lower, weather.weather_cooldown_upper) + initial(weather.weather_duration_upper)
			addtimer(CALLBACK(src, PROC_REF(make_eligible), z, possible_weather), cooldown, TIMER_UNIQUE)
			next_hit_by_zlevel[z] = world.time + cooldown

	if(lavaland_weather_enabled && queued_lavaland_weather && !active_lavaland_weather && !pending_lavaland_weather)
		run_weather(queued_lavaland_weather, queued_lavaland_z_levels, admin_override = TRUE)

	if(length(lavaland_weather_weights) && world.time >= lavaland_weather_forecast_at && can_start_lavaland_weather())
		var/weather_to_start = next_lavaland_weather || pickweight(lavaland_weather_weights)
		if(!run_weather(weather_to_start) && can_start_lavaland_weather())
			// A Lavaland level without matching areas should be retried at a lower rate.
			next_lavaland_weather = null
			lavaland_weather_forecast_at = world.time + 1 MINUTES

/datum/controller/subsystem/weather/Initialize()
	for(var/V in subtypesof(/datum/weather))
		var/datum/weather/W = V
		var/probability = initial(W.probability)
		var/target_trait = initial(W.target_trait)

		// any weather with a probability set may occur at random
		if(!probability)
			continue
		if(target_trait == ZTRAIT_ASHSTORM)
			if(length(levels_by_trait(target_trait)))
				lavaland_weather_weights[W] = probability
			continue
		for(var/z in levels_by_trait(target_trait))
			LAZYINITLIST(eligible_zlevels["[z]"])
			eligible_zlevels["[z]"][W] = probability
	return SS_INIT_SUCCESS

/datum/controller/subsystem/weather/proc/run_weather(datum/weather/weather_datum_type, z_levels, admin_override = FALSE)
	if(istext(weather_datum_type))
		for(var/V in subtypesof(/datum/weather))
			var/datum/weather/W = V
			if(initial(W.name) == weather_datum_type)
				weather_datum_type = V
				break
	if(!ispath(weather_datum_type, /datum/weather))
		CRASH("run_weather called with invalid weather_datum_type: [weather_datum_type || "null"]")

	if(isnull(z_levels))
		z_levels = levels_by_trait(initial(weather_datum_type.target_trait))
	else if(isnum(z_levels))
		z_levels = list(z_levels)
	else if(!islist(z_levels))
		CRASH("run_weather called with invalid z_levels: [z_levels || "null"]")

	var/is_lavaland_weather = initial(weather_datum_type.target_trait) == ZTRAIT_ASHSTORM
	if(is_lavaland_weather)
		if(!length(z_levels) || !lavaland_weather_enabled || (!admin_override && !can_start_lavaland_weather()))
			return FALSE
		if(admin_override)
			if(active_lavaland_weather)
				queued_lavaland_weather = weather_datum_type
				var/list/replacement_z_levels = z_levels
				queued_lavaland_z_levels = replacement_z_levels.Copy()
				if(active_lavaland_weather.stage < WIND_DOWN_STAGE)
					active_lavaland_weather.wind_down()
				return TRUE
			queued_lavaland_weather = null
			queued_lavaland_z_levels = null

	var/datum/weather/W = new weather_datum_type(z_levels)
	if(is_lavaland_weather)
		pending_lavaland_weather = W
	. = W.telegraph()
	if(pending_lavaland_weather == W)
		pending_lavaland_weather = null
	if(!. && W.stage == END_STAGE)
		qdel(W)

/datum/controller/subsystem/weather/proc/can_start_lavaland_weather()
	return lavaland_weather_enabled && !queued_lavaland_weather && !pending_lavaland_weather && !active_lavaland_weather && world.time >= lavaland_weather_available_at

/datum/controller/subsystem/weather/proc/begin_lavaland_weather(datum/weather/starting_weather)
	if(!lavaland_weather_enabled || active_lavaland_weather || pending_lavaland_weather != starting_weather)
		return FALSE

	active_lavaland_weather = starting_weather
	pending_lavaland_weather = null
	next_lavaland_weather = null
	return TRUE

/datum/controller/subsystem/weather/proc/finish_lavaland_weather(datum/weather/finished_weather)
	if(active_lavaland_weather != finished_weather)
		return
	lavaland_weather_available_at = world.time + finished_weather.weather_cooldown_lower
	lavaland_weather_forecast_at = world.time + rand(finished_weather.weather_cooldown_lower, finished_weather.weather_cooldown_upper)
	next_lavaland_weather = length(lavaland_weather_weights) ? pickweight(lavaland_weather_weights) : null
	active_lavaland_weather = null

/datum/controller/subsystem/weather/proc/set_lavaland_weather_enabled(enabled)
	lavaland_weather_enabled = enabled
	if(enabled)
		return
	pending_lavaland_weather = null
	queued_lavaland_weather = null
	queued_lavaland_z_levels = null
	if(active_lavaland_weather && !active_lavaland_weather.aesthetic)
		active_lavaland_weather.wind_down()

/datum/controller/subsystem/weather/proc/get_next_weather_time(z_level)
	if(check_level_trait(z_level, ZTRAIT_ASHSTORM))
		return lavaland_weather_enabled && next_lavaland_weather ? lavaland_weather_forecast_at : null
	return next_hit_by_zlevel["[z_level]"]

/datum/controller/subsystem/weather/proc/is_lavaland_headset_jammed(atom/headset)
	var/turf/ground = get_turf(headset)
	if(!ground || !istype(ground.loc, /area/lavaland/surface/outdoors))
		return FALSE
	var/datum/weather/storm = get_weather(ground.z, /area/lavaland/surface/outdoors, /datum/weather/lavaland/magnetic_storm)
	return storm?.stage == MAIN_STAGE && (ground.loc in storm.impacted_areas)

/datum/controller/subsystem/weather/proc/make_eligible(z, possible_weather)
	eligible_zlevels[z] = possible_weather
	next_hit_by_zlevel["[z]"] = null

/datum/controller/subsystem/weather/proc/get_weather(z, area_path, weather_type = /datum/weather)
	var/datum/weather/A
	for(var/V in processing)
		var/datum/weather/W = V
		if(istype(W, weather_type) && (z in W.impacted_z_levels) && W.area_type == area_path)
			A = W
			break
	return A

