#define CUSTOM_OUTFIT_REGION_USSP 10
#define CUSTOM_OUTFIT_REGION_OTHER 11

/proc/get_custom_outfit_access_regions()
	var/static/list/regions
	if(regions)
		return regions
	var/list/station = get_all_accesses() | list(
		ACCESS_EMERGENCY_STORAGE, ACCESS_CARGO_BOT, ACCESS_MANUFACTURING,
		ACCESS_MINING_OFFICE, ACCESS_MINT, ACCESS_MINT_VAULT,
	)
	var/list/syndicate = get_all_syndicate_access() | get_taipan_syndicate_access() | list(ACCESS_SYNDICATE_CONTAINER)
	regions = list(
		custom_outfit_access_region(REGION_ALL, "Станция", station),
		custom_outfit_access_region(REGION_TAIPAN, "Синдикат / Тайпан", syndicate),
		custom_outfit_access_region(REGION_CENTCOMM, "Центком", get_all_centcom_access()),
		custom_outfit_access_region(CUSTOM_OUTFIT_REGION_USSP, "СССП", list(
			ACCESS_USSP_TOURIST, ACCESS_USSP_CONSCRIPT, ACCESS_USSP_SOLDIER, ACCESS_USSP_OFFICER,
			ACCESS_USSP_MARINE, ACCESS_USSP_MARINE_CAPTAIN, ACCESS_USSP_MARINE_ADMIRAL, ACCESS_USSP_MEDICAL,
			ACCESS_USSP_SECURITY, ACCESS_USSP_COMAND, ACCESS_USSP_ENGINEERING, ACCESS_USSP_SCIENTIST,
		)),
		custom_outfit_access_region(CUSTOM_OUTFIT_REGION_OTHER, "Другие локации", get_all_misc_access() | list(
			ACCESS_FREE_GOLEMS, ACCESS_CAPTAIN_REAL, ACCESS_ARMORY_REAL, ACCESS_HERETIC,
			// Some maps assign access directly without a corresponding ACCESS_* constant.
			90, 161, 162, 165, 201, 666,
		)),
	)
	regions += get_accesslist_static_data(REGION_GENERAL, REGION_COMMAND)
	return regions

/proc/custom_outfit_access_region(region_id, name, list/codes)
	var/list/accesses = list()
	for(var/code in codes)
		var/description = custom_outfit_access_description(region_id, code)
		accesses += list(list("ref" = code, "desc" = replacetext(description, "&nbsp", " ")))
	return list("regid" = region_id, "name" = name, "accesses" = accesses)

/proc/custom_outfit_access_description(region_id, code)
	switch(code)
		if(ACCESS_SYNDICATE_CONTAINER)
			return "Контейнер Синдиката"
		if(ACCESS_USSP_TOURIST)
			return "Турист"
		if(ACCESS_USSP_CONSCRIPT)
			return "Призывник"
		if(ACCESS_USSP_SOLDIER)
			return "Солдат"
		if(ACCESS_USSP_OFFICER)
			return "Офицер"
		if(ACCESS_USSP_MARINE)
			return "Морпех"
		if(ACCESS_USSP_MARINE_CAPTAIN)
			return "Капитан морпехов"
		if(ACCESS_USSP_MARINE_ADMIRAL)
			return "Адмирал морпехов"
		if(ACCESS_USSP_MEDICAL)
			return "Медицинский отдел"
		if(ACCESS_USSP_SECURITY)
			return "Служба безопасности"
		if(ACCESS_USSP_COMAND)
			return "Командование"
		if(ACCESS_USSP_ENGINEERING)
			return "Инженерный отдел"
		if(ACCESS_USSP_SCIENTIST)
			return "Научный отдел"
		if(ACCESS_SALVAGE_CAPTAIN)
			return "Каюта капитана корабля утилизаторов"
		if(ACCESS_TRADE_SOL)
			return "Торговая станция"
		if(ACCESS_CRATE_CASH)
			return "Денежный ящик"
		if(ACCESS_AWAY01)
			return "Внеземные миссии"
		if(ACCESS_FREE_GOLEMS)
			return "Свободные големы"
		if(ACCESS_CAPTAIN_REAL)
			return "Каюта капитана «Кербероса»"
		if(ACCESS_ARMORY_REAL)
			return "Оружейная «Кербероса»"
		if(ACCESS_HERETIC)
			return "Еретик"
		if(90)
			return "Холодная колония"
		if(161)
			return "Пиратская база"
		if(162)
			return "Пиратская база (доступ 162)"
		if(165)
			return "Пиратский торговый транзит"
		if(201)
			return "Подземные аванпосты"
		if(666)
			return "Особый доступ (666)"
	return get_region_access_desc(region_id, code) || "Доступ №[code]"

/// Keep individual edits, bulk edits, and imported outfits in sync with the displayed catalog.
/// A null region includes all known accesses.
/proc/get_custom_outfit_access_codes(region_id = null)
	. = list()
	for(var/list/region as anything in get_custom_outfit_access_regions())
		if(!isnull(region_id) && region["regid"] != region_id)
			continue
		for(var/list/access as anything in region["accesses"])
			. |= access["ref"]

/datum/custom_outfit/proc/can_edit_id_card()
	return !edited_outfit.id || CUSTOM_OUTFIT_IS_ID_CARD_PATH(edited_outfit.id) || islist(id_card_data)

/datum/custom_outfit/proc/prepare_id_card()
	if(!can_edit_id_card())
		return FALSE
	if(!edited_outfit.id)
		remember_draft(snapshot_draft())
		edited_outfit.id = /obj/item/card/id
		initialize_id_card_data(edited_outfit.id)
	else if(!id_card_data)
		initialize_id_card_data(edited_outfit.id)
	return TRUE

/datum/custom_outfit/proc/set_id_region_access(region_id, grant)
	var/list/region_accesses = get_custom_outfit_access_codes(region_id)
	if(!length(region_accesses))
		return FALSE
	ensure_id_card_data()
	if(grant)
		id_card_data["access"] |= region_accesses
	else
		id_card_data["access"] -= region_accesses
	return TRUE

#undef CUSTOM_OUTFIT_REGION_USSP
#undef CUSTOM_OUTFIT_REGION_OTHER
