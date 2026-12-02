/datum/weather/lavaland
	area_type = /area/lavaland/surface/outdoors
	target_trait = ZTRAIT_ASHSTORM
	barometer_predictable = TRUE
	telegraph_duration = 20 SECONDS
	end_duration = 5 SECONDS

/// Mapped interiors, closed containers, and player-built airtight rooms provide shelter.
/proc/lavaland_weather_sheltered(atom/occupant, list/shelter_cache)
	var/turf/ground = get_turf(occupant)
	var/area/place = get_area(ground)
	if(!place)
		return FALSE
	if(!place.outdoors)
		return TRUE

	var/atom/container = occupant == ground ? null : occupant.loc
	while(container && container != ground)
		if(HAS_TRAIT(container, TRAIT_WEATHER_IMMUNE))
			return TRUE
		if(iscloset(container))
			var/obj/structure/closet/closet = container
			if(!closet.opened)
				return TRUE
		container = container.loc

	// Limit the search on the open wastes to the same room size as the blueprints.
	if(ground.blocks_air)
		return FALSE
	if(!isnull(shelter_cache?[ground]))
		return shelter_cache[ground]
	var/list/room = list()
	room[ground] = TRUE
	var/sheltered = TRUE
	for(var/index = 1; index <= length(room); index++)
		var/turf/tile = room[index]
		if(length(room) > 300 || is_space_or_openspace(tile) || istype(tile, /turf/simulated/floor/chasm) || istype(tile, /turf/simulated/floor/lava))
			sheltered = FALSE
			break
		if(!isnull(shelter_cache?[tile]))
			sheltered = shelter_cache[tile]
			break
		for(var/turf/adjacent as anything in tile.GetAtmosAdjacentTurfs())
			room[adjacent] = TRUE
	if(shelter_cache)
		for(var/turf/tile as anything in room)
			shelter_cache[tile] = sheltered
	return sheltered

/datum/weather/lavaland/acid_rain
	name = "acid rain"
	mining_radio_forecast = "Над Лавалендом сгущаются зелёные тучи. Ожидается кислотный дождь."
	mining_radio_warning = "На Лаваленде кислотный дождь. Капли разъедают снаряжение и постройки. Уходите под крышу!"
	desc = "Corrosive rain eats through exposed equipment and unsealed constructions."
	probability = 25
	telegraph_message = span_boldwarning_alt("Зеленоватые тучи сгущаются над Пустошью. Ищите укрытие!")
	weather_message = span_userdanger_alt("Начался кислотный дождь! Он разъедает снаряжение и постройки под открытым небом.")
	weather_sound = 'sound/ambience/weather/rain/rain_start.ogg'
	end_message = span_notice_alt("Кислотный дождь стихает.")
	weather_icon = 'icons/effects/acid_rain.dmi'
	telegraph_overlay = "drizzle"
	weather_overlay = "downpour"
	end_overlay = "drizzle"
	weather_duration_lower = 50 SECONDS
	weather_duration_upper = 75 SECONDS
	var/next_corrosion_row = 1

/datum/weather/lavaland/acid_rain/weather_act(mob/living/target)
	if(target.stat == DEAD || lavaland_weather_sheltered(target))
		return

	if(ishuman(target))
		var/mob/living/carbon/human/human = target
		var/obj/item/clothing/mask/mask = human.wear_mask
		if(mask && !(mask.resistance_flags & (ACID_PROOF | UNACIDABLE)))
			mask.take_damage(mask.max_integrity / 4, BURN, ACID, FALSE)

		var/obj/item/clothing/suit/suit = human.wear_suit
		if(suit)
			if(!(suit.resistance_flags & (ACID_PROOF | UNACIDABLE)) && suit.armor.getRating(ACID) <= 0)
				suit.take_damage(suit.max_integrity / 6, BURN, ACID, FALSE)
			if(!QDELETED(suit))
				return

	target.apply_damage(4, BURN, BODY_ZONE_CHEST)

/datum/weather/lavaland/acid_rain/fire()
	// Sweep the map over several subsystem ticks, including constructions made mid-storm.
	var/last_row = min(world.maxy, next_corrosion_row + CEILING(world.maxy / 10, 1) - 1)
	for(var/z_level in impacted_z_levels)
		for(var/turf/ground as anything in block(locate(1, next_corrosion_row, z_level), locate(world.maxx, last_row, z_level)))
			if(ground.loc in impacted_areas)
				corrode_turf(ground)
	next_corrosion_row = last_row == world.maxy ? 1 : last_row + 1

/datum/weather/lavaland/acid_rain/proc/corrode_turf(turf/ground)
	var/turf/simulated/wall/wall = ground
	if(istype(wall) && lavaland_acid_rain_can_corrode(wall))
		wall.take_damage(15)
		if(QDELETED(wall))
			return

	var/sheltered = null
	for(var/obj/fixture in ground)
		if(!lavaland_acid_rain_can_corrode(fixture))
			continue
		// Windows and doors seal rooms, but their outer faces are still exposed.
		if(!is_window(fixture) && !istype(fixture, /obj/machinery/door))
			if(isnull(sheltered))
				sheltered = lavaland_weather_sheltered(ground)
			if(sheltered)
				continue
		fixture.take_damage(20, BURN, ACID, FALSE)

/// Eligibility for corrosion and for a protective plastic coating.
/proc/lavaland_acid_rain_can_corrode(atom/target)
	if(HAS_TRAIT(target, TRAIT_ACID_RAIN_PROTECTED))
		return FALSE
	if(istype(target, /turf/simulated/wall))
		return !istype(target, /turf/simulated/wall/indestructible)
	if(!isstructure(target) && !istype(target, /obj/machinery/door))
		return FALSE
	var/obj/fixture = target
	return !HAS_TRAIT(fixture, TRAIT_UNDERFLOOR) && !(fixture.resistance_flags & (ACID_PROOF | UNACIDABLE | INDESTRUCTIBLE))

/datum/weather/lavaland/impacts
	self_fire = TRUE
	var/impact_interval = 1 SECONDS
	var/impacts_per_wave = 8
	var/impact_warning_time = 2 SECONDS
	var/impact_warning_name
	var/next_impact
	var/list/impact_turfs_by_z
	var/list/pending_impacts = list()

/datum/weather/lavaland/impacts/start()
	if(stage != STARTUP_STAGE)
		return

	// Sample open terrain across the entire affected level, even without players.
	var/list/targets_by_z = list()
	for(var/z_level in impacted_z_levels)
		var/list/targets = list()
		targets_by_z["[z_level]"] = targets
		for(var/area/exposed_area as anything in impacted_areas)
			for(var/turf/ground as anything in exposed_area.get_turfs_by_zlevel(z_level))
				if(is_open_impact_turf(ground))
					targets += ground
				CHECK_TICK
				if(stage != STARTUP_STAGE)
					return
	impact_turfs_by_z = targets_by_z
	return ..()

/datum/weather/lavaland/impacts/fire()
	if(world.time < next_impact)
		return
	next_impact = world.time + impact_interval
	launch_impacts()

/datum/weather/lavaland/impacts/proc/launch_impacts()
	// Bound the queue if timers fall behind, and reuse shelter checks within this wave.
	var/pending_limit = impacts_per_wave * 4 * length(impacted_z_levels)
	var/list/shelter_cache = list()
	for(var/z_level in impacted_z_levels)
		var/list/targets = impact_turfs_by_z["[z_level]"]
		if(!length(targets))
			continue
		var/impacts_queued = 0
		for(var/attempt in 1 to impacts_per_wave * 5)
			if(TICK_CHECK || length(pending_impacts) >= pending_limit)
				return
			if(!mark_impact(pick(targets), shelter_cache))
				continue
			impacts_queued++
			if(impacts_queued >= impacts_per_wave)
				break

/datum/weather/lavaland/impacts/proc/mark_impact(turf/ground, list/shelter_cache)
	if((locate(/obj/effect/lavaland_impact_warning) in ground) || !can_impact_turf(ground, shelter_cache))
		return FALSE
	new /obj/effect/lavaland_impact_warning(ground, src)
	return TRUE

/datum/weather/lavaland/impacts/proc/can_impact_turf(turf/ground, list/shelter_cache)
	return is_open_impact_turf(ground) && (ground.loc in impacted_areas) && (ground.z in impacted_z_levels) && !lavaland_weather_sheltered(ground, shelter_cache)

/datum/weather/lavaland/impacts/proc/is_open_impact_turf(turf/ground)
	return ground && !ground.density && !is_space_or_openspace(ground) && !istype(ground, /turf/simulated/floor/lava) && !istype(ground, /turf/simulated/floor/chasm)

/datum/weather/lavaland/impacts/proc/impact(turf/ground)
	return

/datum/weather/lavaland/impacts/wind_down()
	..()
	clear_impacts()

/datum/weather/lavaland/impacts/end()
	impact_turfs_by_z = null
	..()
	clear_impacts()

/datum/weather/lavaland/impacts/proc/clear_impacts()
	for(var/obj/effect/lavaland_impact_warning/warning as anything in pending_impacts.Copy())
		qdel(warning)

/datum/weather/lavaland/impacts/eruption
	name = "volcanic eruption"
	mining_radio_forecast = "Из-под земли доносится гул. На Лаваленде ожидается извержение вулкана."
	mining_radio_warning = "На Лаваленде извержение вулкана. Земля дрожит, с неба падают камни. Берегитесь!"
	desc = "Tremors shake Lavaland and scatter falling rocks across the wastes."
	probability = 20
	telegraph_message = span_boldwarning_alt("Из глубин доносится гул. Земля начинает дрожать.")
	weather_message = span_userdanger_alt("Началось извержение! С неба падают камни. Берегитесь!")
	end_message = span_notice_alt("Земля перестаёт дрожать, и камнепад стихает.")
	weather_duration_lower = 35 SECONDS
	weather_duration_upper = 55 SECONDS
	impact_warning_time = 2.5 SECONDS
	impact_warning_name = "место падения камня"
	var/next_tremor

/datum/weather/lavaland/impacts/eruption/launch_impacts()
	..()
	if(world.time < next_tremor || TICK_CHECK)
		return
	next_tremor = world.time + 5 SECONDS
	for(var/mob/living/player in GLOB.player_list)
		var/turf/ground = get_turf(player)
		if(player.stat == DEAD || !ground || !(ground.z in impacted_z_levels))
			continue
		shake_camera(player, 10, 1)

/datum/weather/lavaland/impacts/eruption/impact(turf/ground)
	playsound(ground, 'sound/effects/break_stone.ogg', 65, TRUE)
	var/occupied = FALSE
	for(var/mob/living/target in ground)
		occupied = TRUE
		if(target.stat == DEAD || !can_weather_act(target))
			continue
		to_chat(target, span_userdanger("На вас обрушивается камень!"))
		var/damage_applied = target.apply_damage(45, BRUTE, BODY_ZONE_CHEST, target.run_armor_check(BODY_ZONE_CHEST, MELEE))
		if(QDELETED(target))
			continue
		target.Knockdown(3 SECONDS)
		if(damage_applied && target.stat != DEAD && ishuman(target) && prob(60))
			fracture_random_bone(target)

	if(!occupied)
		place_fallen_rock(ground)

/datum/weather/lavaland/impacts/eruption/proc/fracture_random_bone(mob/living/carbon/human/target)
	var/list/breakable_bodyparts = list()
	for(var/obj/item/organ/external/bodypart as anything in target.bodyparts)
		if(QDELETED(bodypart) || bodypart.owner != target || bodypart.is_robotic() || bodypart.cannot_break || bodypart.has_fracture())
			continue
		breakable_bodyparts += bodypart
	if(length(breakable_bodyparts))
		var/obj/item/organ/external/struck_bodypart = pick(breakable_bodyparts)
		struck_bodypart.fracture()

/datum/weather/lavaland/impacts/eruption/proc/place_fallen_rock(turf/ground)
	// Keep existing flooring, structures, and items clear of the new diggable tile.
	if(!istype(ground, /turf/simulated/floor/plating/asteroid/basalt))
		return
	for(var/atom/movable/obstacle in ground)
		if(obstacle.density || isliving(obstacle) || isstructure(obstacle) || ismachinery(obstacle) || isitem(obstacle))
			return
	// Most falls leave plain basalt. Richer deposits stay rare at the higher rockfall rate.
	var/static/list/deposit_weights = list(
		/turf/simulated/mineral/volcanic/lava_land_surface = 880,
		/turf/simulated/mineral/iron/volcanic = 28,
		/turf/simulated/mineral/plasma/volcanic = 30,
		/turf/simulated/mineral/silver/volcanic = 11,
		/turf/simulated/mineral/titanium/volcanic = 10,
		/turf/simulated/mineral/gold/volcanic = 9,
		/turf/simulated/mineral/uranium/volcanic = 8,
		/turf/simulated/mineral/diamond/volcanic = 7,
		/turf/simulated/mineral/gem/volcanic = 5,
		/turf/simulated/mineral/bscrystal/volcanic = 3,
		/turf/simulated/mineral/magmite/volcanic = 3,
		/turf/simulated/mineral/gibtonite/volcanic = 2,
		/turf/simulated/mineral/clown/volcanic = 2,
		/turf/simulated/mineral/mime/volcanic = 2,
	)
	var/turf/simulated/mineral/deposit = pickweight(deposit_weights)
	var/original_floor = ground.type
	// Only gibtonite and magmite need their native turf behavior. Other veins must not spread.
	var/rock_type = /turf/simulated/mineral/volcanic/lava_land_surface
	if(ispath(deposit, /turf/simulated/mineral/gibtonite) || ispath(deposit, /turf/simulated/mineral/magmite))
		rock_type = deposit
	var/turf/simulated/mineral/rock = ground.ChangeTurf(rock_type)
	rock.turf_type = original_floor
	rock.mineralType = initial(deposit.mineralType)
	rock.scan_state = initial(deposit.scan_state)

/datum/weather/lavaland/impacts/thunderstorm
	name = "volcanic thunderstorm"
	mining_radio_forecast = "Над Лавалендом слышны раскаты грома. Приближается вулканическая гроза."
	mining_radio_warning = "На Лаваленде вулканическая гроза. Молнии бьют по Пустоши. Укройтесь в помещении!"
	desc = "Lightning strikes exposed ground after a brief warning."
	probability = 20
	telegraph_message = span_boldwarning_alt("Над Пустошью гремит гром. Ищите укрытие!")
	weather_message = span_userdanger_alt("Началась вулканическая гроза! Молнии бьют в землю. Укройтесь в помещении!")
	end_message = span_notice_alt("Гром стихает, и гроза уходит.")
	weather_duration_lower = 40 SECONDS
	weather_duration_upper = 60 SECONDS
	impact_warning_name = "место удара молнии"

/datum/weather/lavaland/impacts/thunderstorm/impact(turf/ground)
	new /obj/effect/temp_visual/thunderbolt/fancy(ground, FALSE, FALSE)
	for(var/mob/living/target in ground)
		if(target.stat == DEAD || !can_weather_act(target))
			continue
		to_chat(target, span_userdanger("В вас ударяет молния!"))
		target.electrocute_act(45, ground)

/obj/effect/lavaland_impact_warning
	icon = 'icons/obj/supplypods_32x32.dmi'
	icon_state = "LZ_Slider"
	layer = PROJECTILE_HIT_THRESHOLD_LAYER
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	var/datum/weather/lavaland/impacts/storm
	var/obj/effect/falling_rock
	var/impact_timer

/obj/effect/lavaland_impact_warning/Initialize(mapload, datum/weather/lavaland/impacts/active_storm)
	. = ..()
	if(!active_storm)
		return INITIALIZE_HINT_QDEL
	storm = active_storm
	storm.pending_impacts += src
	name = storm.impact_warning_name
	var/impact_delay = storm.impact_warning_time + rand(0, 0.9 SECONDS)
	transform = matrix() * 1.4
	animate(src, transform = matrix() * 0.65, time = impact_delay)
	if(istype(storm, /datum/weather/lavaland/impacts/eruption))
		falling_rock = new /obj/effect/lavaland_falling_rock(loc, impact_delay)
	impact_timer = addtimer(CALLBACK(src, PROC_REF(resolve)), impact_delay, TIMER_STOPPABLE)

/obj/effect/lavaland_impact_warning/Destroy()
	deltimer(impact_timer)
	if(storm)
		storm.pending_impacts -= src
	storm = null
	QDEL_NULL(falling_rock)
	return ..()

/obj/effect/lavaland_impact_warning/proc/resolve()
	var/turf/ground = get_turf(src)
	if(storm?.stage == MAIN_STAGE && storm.can_impact_turf(ground))
		storm.impact(ground)
	qdel(src)

/obj/effect/lavaland_falling_rock
	icon = 'icons/obj/meteor.dmi'
	icon_state = "small"
	layer = FLY_LAYER
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	pixel_z = 270

/obj/effect/lavaland_falling_rock/Initialize(mapload, fall_time = 1 SECONDS)
	. = ..()
	icon_state = pick("small", "large", "small1", "large1")
	animate(src, pixel_z = 0, time = fall_time, easing = QUAD_EASING | EASE_IN)
	if(icon_state == "small" || icon_state == "large")
		SpinAnimation(speed = fall_time, loops = 1, clockwise = prob(50))

/datum/weather/lavaland/magnetic_storm
	name = "magnetic storm"
	mining_radio_forecast = "В эфире нарастают помехи. К Лаваленду идёт магнитная буря."
	mining_radio_warning = "На Лаваленде магнитная буря. Гарнитуры в Пустоши заглушены. Унесите ручные телепортеры в укрытие!"
	desc = "Magnetic interference jams headsets and damages exposed hand teleporters."
	probability = 20
	telegraph_message = span_boldwarning_alt("Над Пустошью дрожит марево. Приближается магнитная буря.")
	weather_message = span_userdanger_alt("Магнитная буря глушит гарнитуры в Пустоши! Унесите ручные телепортеры в укрытие.")
	end_message = span_notice_alt("Магнитная буря стихает. Связь восстанавливается.")
	weather_duration_lower = 40 SECONDS
	weather_duration_upper = 60 SECONDS
	self_fire = TRUE
	var/next_pulse

/datum/weather/lavaland/magnetic_storm/fire()
	if(world.time < next_pulse)
		return
	next_pulse = world.time + 5 SECONDS
	for(var/mob/living/target as anything in GLOB.mob_living_list)
		if(target.stat == DEAD || !can_weather_act(target))
			continue
		var/list/teleporters = target.get_all_contents_type(/obj/item/hand_tele)
		if(!length(teleporters) || lavaland_weather_sheltered(target))
			continue
		for(var/obj/item/hand_tele/teleporter as anything in teleporters)
			teleporter.magnetic_storm_damage(target)
