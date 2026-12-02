#define WEATHER_ALERT_CLEAR 0
#define WEATHER_ALERT_INCOMING 1
#define WEATHER_ALERT_ACTIVE 2

/***********************Mining radio**********************/
/obj/item/radio/weather_monitor
	name = "mining weather radio"
	icon = 'icons/obj/miningradio.dmi'
	icon_state = "miningradio"
	desc = "Метеорологическое радио, предназначенное для использования в неблагоприятных условиях. Подает звуковые предупреждения о приближении шторма. Имеет доступ к каналу карго."
	freqlock = TRUE
	luminosity = 1
	light_range = 1.6
	/// Currently displayed warning level
	var/warning_level = WEATHER_ALERT_CLEAR
	/// Type path of the weather the radio is reporting.
	var/datum/weather/reported_weather_type
	/// Whether the incoming weather is actually going to harm you
	var/is_weather_dangerous = TRUE
	/// Overlay added when things are alright
	var/state_normal = "weatherwarning"
	/// Overlay added when you should start looking for shelter
	var/state_warning = "urgentwarning"
	/// Overlay added when you are in danger
	var/state_danger = "direwarning"
	light_system = OVERLAY_LIGHT

/obj/item/radio/weather_monitor/get_ru_names()
	return alist(
		NOMINATIVE = "метеорологическое радио",
		GENITIVE = "метеорологического радио",
		DATIVE = "метеорологическому радио",
		ACCUSATIVE = "метеорологическое радио",
		INSTRUMENTAL = "метеорологическим радио",
		PREPOSITIONAL = "метеорологическом радио",
	)

/obj/item/radio/weather_monitor/Initialize(mapload)
	. = ..()
	START_PROCESSING(SSprocessing, src)
	set_frequency(SUP_FREQ)
	update_light_color()
	update_icon(UPDATE_OVERLAYS)

/obj/item/radio/weather_monitor/Destroy()
	. = ..()
	STOP_PROCESSING(SSprocessing, src)

/obj/item/radio/weather_monitor/process()
	var/previous_level = warning_level
	var/previous_weather_type = reported_weather_type
	set_current_alert_level()
	if(previous_level == warning_level && previous_weather_type == reported_weather_type)
		return // No change
	atom_say(get_warning_message())
	update_icon(UPDATE_OVERLAYS)
	update_light_color()

/obj/item/radio/weather_monitor/update_overlays()
	. = ..()
	switch(warning_level)
		if(WEATHER_ALERT_CLEAR)
			. += state_normal
		if(WEATHER_ALERT_INCOMING)
			. += state_warning
		if(WEATHER_ALERT_ACTIVE)
			. += is_weather_dangerous ? state_danger : state_warning

/obj/item/radio/weather_monitor/proc/update_light_color()
	switch(warning_level)
		if(WEATHER_ALERT_CLEAR)
			light_color = LIGHT_COLOR_GREEN
		if(WEATHER_ALERT_INCOMING)
			light_color = LIGHT_COLOR_DIM_YELLOW
		if(WEATHER_ALERT_ACTIVE)
			light_color = is_weather_dangerous ? LIGHT_COLOR_INTENSE_RED : LIGHT_COLOR_DIM_YELLOW
	set_light_color(light_color)

/obj/item/radio/weather_monitor/examine(mob/user)
	. = ..()
	. += span_notice(get_warning_message())

/obj/item/radio/weather_monitor/proc/get_warning_message()
	switch(warning_level)
		if(WEATHER_ALERT_CLEAR)
			return "Текущая погода на Лаваленде не представляет угрозы."
		if(WEATHER_ALERT_INCOMING)
			return initial(reported_weather_type.mining_radio_forecast)
		if(WEATHER_ALERT_ACTIVE)
			return initial(reported_weather_type.mining_radio_warning)

/obj/item/radio/weather_monitor/proc/set_current_alert_level()
	warning_level = WEATHER_ALERT_CLEAR
	reported_weather_type = null
	is_weather_dangerous = FALSE

	var/datum/weather/active_weather = SSweather.active_lavaland_weather
	if(active_weather?.barometer_predictable && (active_weather.stage == STARTUP_STAGE || active_weather.stage == MAIN_STAGE))
		warning_level = active_weather.stage == MAIN_STAGE ? WEATHER_ALERT_ACTIVE : WEATHER_ALERT_INCOMING
		reported_weather_type = active_weather.type
		is_weather_dangerous = !active_weather.aesthetic
		return

	if(!SSweather.lavaland_weather_enabled || active_weather || SSweather.lavaland_weather_forecast_at - world.time >= 1 MINUTES)
		return
	var/datum/weather/forecast = SSweather.next_lavaland_weather
	if(forecast && initial(forecast.barometer_predictable))
		warning_level = WEATHER_ALERT_INCOMING
		reported_weather_type = forecast
		is_weather_dangerous = !initial(forecast.aesthetic)

#undef WEATHER_ALERT_CLEAR
#undef WEATHER_ALERT_INCOMING
#undef WEATHER_ALERT_ACTIVE
