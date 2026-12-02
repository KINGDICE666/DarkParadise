/datum/custom_outfit
	var/list/draft_baseline
	var/list/draft_history = list()
	var/static/list/draft_fields = list(
		"external_augmentations", "internal_augmentations", "arm_implants", "implant_changes",
		"limb_changes", "organ_changes", "removed_organ_slots", "reagent_volumes", "id_card_data",
		"body_dirty", "backpack_dirty", "belt_dirty", "dental_dirty", "belt_contents",
		"nested_storage_contents", "mod_module_paths", "mod_active_modules", "mod_deployed_parts",
		"mod_suit_active", "mod_configured_for", "inventory_moves",
	)

/datum/custom_outfit/proc/snapshot_draft()
	. = list("outfit" = deep_copy_list(edited_outfit.get_json_data()))
	for(var/field in draft_fields)
		.[field] = deep_copy_list(vars[field])
	var/list/organs = list()
	var/list/limbs = list()
	var/mob/living/carbon/human/target = target_mob
	if(ishuman(target) && !QDELETED(target))
		for(var/obj/item/organ/internal/organ as anything in target.internal_organs)
			if(organ.slot && !istype(organ, /obj/item/organ/internal/cyberimp))
				organs[organ.slot] = organ.type
		for(var/slot in organ_changes)
			organs[slot] = target.dna?.species?.has_organ[slot]
		for(var/zone in target.dna?.species?.has_limbs)
			if(target.get_organ(zone) || (zone in limb_changes))
				limbs += zone
	.["live_organs"] = organs
	.["live_limbs"] = limbs

/datum/custom_outfit/proc/remember_draft(list/snapshot)
	draft_history += list(snapshot)
	if(length(draft_history) > 20)
		draft_history.Cut(1, 2)

/datum/custom_outfit/proc/undo_draft()
	var/last = length(draft_history)
	if(!last)
		return FALSE
	var/list/snapshot = draft_history[last]
	draft_history.Cut(last)
	var/list/outfit_data = snapshot["outfit"]
	for(var/field in outfit_data)
		if(field != "outfit_type")
			edited_outfit.vars[field] = outfit_data[field]
	for(var/field in draft_fields)
		vars[field] = snapshot[field]
	refresh_dental_holder()
	if(!QDELETED(id_card_editor))
		SStgui.update_uis(id_card_editor)
	if(!QDELETED(mod_editor))
		SStgui.update_uis(mod_editor)
	return TRUE

/datum/custom_outfit/proc/remember_changed_draft(list/snapshot)
	if(json_encode(snapshot) != json_encode(snapshot_draft()))
		remember_draft(snapshot)

/datum/custom_outfit/proc/reset_draft_history(mob/living/carbon/human/target, applied)
	draft_history.Cut()
	if(applied)
		draft_baseline = snapshot_draft()
		return
	var/datum/custom_outfit/current = new(target)
	draft_baseline = current.draft_baseline
	qdel(current)

/datum/custom_outfit/proc/draft_changes()
	. = list()
	var/list/before = draft_review_rows(draft_baseline)
	var/list/after = draft_review_rows(snapshot_draft())
	for(var/key in before | after)
		var/list/old_row = before[key]
		var/list/new_row = after[key]
		if(old_row?["value"] == new_row?["value"])
			continue
		var/old_text = old_row?["text"]
		var/new_text = new_row?["text"]
		. += list(list(
			"id" = key,
			"label" = new_row?["label"] || old_row?["label"],
			"before" = old_text,
			"after" = old_text == new_text && new_text ? "[new_text] · изменено" : new_text,
		))

/datum/custom_outfit/proc/draft_review_rows(list/snapshot)
	. = list()
	var/list/items = snapshot["outfit"]
	for(var/slot in slot_to_human_var)
		if(items[slot])
			draft_review_item(., "slot|[slot]", slot, items[slot])
	draft_review_container(., "backpack", items["backpack_contents"])
	draft_review_container(., "belt", snapshot["belt_contents"])
	var/list/nested = snapshot["nested_storage_contents"]
	for(var/location in nested)
		var/list/boxes = nested[location]
		for(var/parent_path in boxes)
			draft_review_container(., location, boxes[parent_path], text2path(parent_path))

	for(var/path in items["implants"])
		draft_review_item(., "implant|[path]", "Биочип", path)
	for(var/path in items["cybernetic_implants"])
		draft_review_item(., "implant|[path]", "Имплант · [parse_zone(get_implant_zone(path))]", path)
	var/list/arms = snapshot["arm_implants"]
	for(var/side in arms)
		for(var/path in arms[side])
			draft_review_item(., "implant|[side]|[path]", "Имплант · [parse_zone(side)]", path)
	var/list/limbs = snapshot["external_augmentations"]
	for(var/zone in snapshot["live_limbs"])
		.["limb|[zone]"] = list("label" = parse_zone(zone), "text" = "Обычная", "value" = "natural")
	for(var/zone in limbs)
		var/list/limb = limbs[zone]
		var/status = limb["status"]
		var/company = limb["company"]
		var/text = "Аугментация"
		switch(status)
			if(CUSTOM_OUTFIT_LIMB_STATUS_AMPUTATED)
				text = "Удалена"
			if(CUSTOM_OUTFIT_LIMB_STATUS_PROSTHETIC)
				text = "Протез"
		.["limb|[zone]"] = list("label" = parse_zone(zone), "text" = company ? "[text] · [company]" : text, "value" = "[status]|[company]")
	var/list/natural_organs = snapshot["live_organs"]
	for(var/slot in natural_organs)
		var/path = natural_organs[slot]
		if(path)
			draft_review_item(., "organ|[slot]", "Орган · [parse_zone(get_implant_zone(path))]", path)
	for(var/obj/item/organ/internal/path as anything in snapshot["internal_augmentations"])
		draft_review_item(., "organ|[initial(path.slot)]", "Орган · [parse_zone(get_implant_zone(path))]", path)
	for(var/slot in snapshot["removed_organ_slots"])
		var/list/existing = .["organ|[slot]"]
		.["organ|[slot]"] = list("label" = existing?["label"] || "Орган · [slot]", "text" = "Удалён", "value" = "removed")
	var/list/reagents = snapshot["reagent_volumes"]
	for(var/datum/reagent/path as anything in reagents)
		var/volume = reagents[path]
		.["reagent|[path]"] = list("label" = "Зубной имплант", "text" = "[initial(path.name)] · [volume] ед.", "value" = volume)
	if(snapshot["id_card_data"])
		var/list/details = snapshot["id_card_data"]
		.["id"] = list("label" = "Настройки ID-карты", "text" = "[details["name"] || "Без имени"] · [details["assignment"] || "Без должности"] · допусков: [length(details["access"])]", "value" = json_encode(details))
	if(snapshot["mod_configured_for"])
		var/state = snapshot["mod_suit_active"] ? "включён" : "выключен"
		var/list/modules = list()
		for(var/obj/item/mod/module/path as anything in snapshot["mod_module_paths"])
			modules += initial(path.name)
		.["mod"] = list("label" = "Настройки MOD", "text" = "[state] · [length(modules) ? modules.Join(", ") : "без модулей"]", "value" = json_encode(list(state, snapshot["mod_module_paths"], snapshot["mod_deployed_parts"])))

/datum/custom_outfit/proc/draft_review_item(list/rows, key, label, obj/item/path, count = 1)
	var/name = initial(path.name) || "[path]"
	rows[key] = list("label" = label, "text" = count > 1 ? "[name] ×[count]" : name, "value" = "[path]|[count]")

/datum/custom_outfit/proc/draft_review_container(list/rows, location, list/items, obj/item/parent_path)
	var/label = location
	switch(location)
		if(CUSTOM_OUTFIT_CONTAINER_BACKPACK)
			label = "Рюкзак"
		if(CUSTOM_OUTFIT_CONTAINER_BELT)
			label = "Пояс"
	if(parent_path)
		label += " / [initial(parent_path.name)]"
	for(var/path, count in items)
		draft_review_item(rows, "container|[location]|[parent_path]|[path]", label, path, count)
