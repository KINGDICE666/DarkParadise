#define CUSTOM_OUTFIT_INVENTORY_PAGE_SIZE 60

/datum/custom_outfit
	var/list/inventory_moves = list()
	var/list/inventory_catalog_page
	var/static/list/movable_inventory_slots = list(CUSTOM_OUTFIT_SLOT_L_HAND, CUSTOM_OUTFIT_SLOT_R_HAND, CUSTOM_OUTFIT_SLOT_L_POCKET, CUSTOM_OUTFIT_SLOT_R_POCKET)

/// Cache type metadata without creating any item instances for the picker.
/datum/custom_outfit/proc/get_inventory_catalog()
	var/static/list/catalog
	if(catalog)
		return catalog
	catalog = list()
	var/list/paths = sortTim(valid_subtypesof(/obj/item), GLOBAL_PROC_REF(cmp_init_name_asc))
	for(var/obj/item/path as anything in paths)
		if(!initial(path.name) || CUSTOM_OUTFIT_IS_HARDSUIT_HELMET_PATH(path))
			continue
		catalog[path] = "[initial(path.name)] [path]"
	return catalog

/datum/custom_outfit/proc/search_inventory_catalog(query, page, request)
	var/list/catalog = get_inventory_catalog()
	var/needle = istext(query) ? trim(copytext_char(query, 1, 129)) : ""
	var/last_page = CEILING(length(catalog) / CUSTOM_OUTFIT_INVENTORY_PAGE_SIZE, 1)
	var/page_number = isnum(page) ? clamp(round(page), 1, last_page) : 1
	var/skip = (page_number - 1) * CUSTOM_OUTFIT_INVENTORY_PAGE_SIZE
	var/list/items = list()
	var/has_more = FALSE
	for(var/path in catalog)
		if(needle && !findtext(catalog[path], needle))
			continue
		if(skip > 0)
			skip--
			continue
		if(length(items) == CUSTOM_OUTFIT_INVENTORY_PAGE_SIZE)
			has_more = TRUE
			break
		items += list(entry(path))
	return list("request" = request, "items" = items, "has_more" = has_more)

/// Stage the whole selection as one change, with no partial edits on invalid input.
/datum/custom_outfit/proc/add_inventory_items(container_key, storage_path, parent_path, list/items)
	if(QDELETED(target_mob) || !ishuman(target_mob) || !islist(items) || !length(items))
		return FALSE
	var/list/contents = draft_container(container_key)
	if(!contents)
		return FALSE
	var/current_storage = container_key == CUSTOM_OUTFIT_CONTAINER_BACKPACK ? edited_outfit.back : edited_outfit.belt
	if(storage_path != "[current_storage]")
		return FALSE
	var/list/nested = nested_storage_contents[container_key]
	if(!isnull(parent_path))
		var/parent_type = istext(parent_path) ? text2path(parent_path) : null
		if(!CUSTOM_OUTFIT_IS_STORAGE_PATH(parent_type) || !contents[parent_type])
			return FALSE
		parent_path = "[parent_type]"
		contents = nested[parent_path] || list()

	var/list/catalog = get_inventory_catalog()
	var/list/additions = list()
	for(var/entry in items)
		if(!islist(entry))
			return FALSE
		var/list/selection = entry
		var/path = istext(selection["path"]) ? text2path(selection["path"]) : null
		var/count = selection["count"]
		if(!(path in catalog) || !isnum(count) || count < 1 || count != round(count))
			return FALSE
		var/new_count = (contents[path] || 0) + (additions[path] || 0) + count
		if(new_count > CUSTOM_OUTFIT_MAX_ITEM_COUNT)
			return FALSE
		additions[path] = (additions[path] || 0) + count

	remember_draft(snapshot_draft())
	for(var/path in additions)
		contents[path] = (contents[path] || 0) + additions[path]
		if(isnull(parent_path) && CUSTOM_OUTFIT_IS_STORAGE_PATH(path))
			ensure_nested_presets(container_key, path)
	if(!isnull(parent_path))
		nested[parent_path] = contents
	mark_container_dirty(container_key)
	return TRUE

/datum/custom_outfit/proc/draft_container(location)
	switch(location)
		if(CUSTOM_OUTFIT_CONTAINER_BACKPACK)
			if(is_valid_back_item(edited_outfit.back))
				return edited_outfit.backpack_contents
		if(CUSTOM_OUTFIT_CONTAINER_BELT)
			if(CUSTOM_OUTFIT_IS_STORAGE_PATH(edited_outfit.belt))
				return belt_contents

#undef CUSTOM_OUTFIT_INVENTORY_PAGE_SIZE

/datum/custom_outfit/proc/draft_inventory_slot_available(location)
	if(!(location in movable_inventory_slots))
		return FALSE
	if(location == CUSTOM_OUTFIT_SLOT_L_POCKET || location == CUSTOM_OUTFIT_SLOT_R_POCKET)
		return !!edited_outfit.uniform
	return TRUE

/datum/custom_outfit/proc/move_draft_item(source_location, destination_location, path)
	if(!istext(source_location) || !istext(destination_location) || source_location == destination_location || !CUSTOM_OUTFIT_IS_ITEM_PATH(path) || CUSTOM_OUTFIT_IS_HARDSUIT_HELMET_PATH(path))
		return FALSE
	var/list/from_storage = draft_container(source_location)
	var/list/to_storage = draft_container(destination_location)
	if(from_storage)
		if(!(from_storage[path] > 0))
			return FALSE
	else if(!draft_inventory_slot_available(source_location) || edited_outfit.vars[source_location] != path)
		return FALSE
	if(!to_storage && !draft_inventory_slot_available(destination_location))
		return FALSE
	var/swapped = to_storage ? null : edited_outfit.vars[destination_location]
	if(swapped == path)
		return FALSE
	var/mob/living/carbon/human/target = target_mob
	if(ishuman(target) && !QDELETED(target))
		var/obj/item/live_item = find_inventory_item(target, source_location, path)
		var/obj/item/live_swap = find_inventory_item(target, destination_location, swapped)
		if((live_item && HAS_TRAIT(live_item, TRAIT_NODROP)) || (live_swap && HAS_TRAIT(live_swap, TRAIT_NODROP)))
			return FALSE
	if(to_storage && to_storage[path] >= CUSTOM_OUTFIT_MAX_ITEM_COUNT)
		return FALSE
	if(from_storage && swapped && from_storage[swapped] >= CUSTOM_OUTFIT_MAX_ITEM_COUNT)
		return FALSE
	if(!can_relocate_draft_box(path, source_location, destination_location, to_storage))
		return FALSE
	if(swapped && !can_relocate_draft_box(swapped, destination_location, source_location, from_storage))
		return FALSE

	remember_draft(snapshot_draft())
	if(from_storage)
		decrement_list_entry(from_storage, path)
		if(swapped)
			from_storage[swapped] = (from_storage[swapped] || 0) + 1
		mark_container_dirty(source_location)
	else
		edited_outfit.vars[source_location] = swapped
	if(to_storage)
		to_storage[path] = (to_storage[path] || 0) + 1
		mark_container_dirty(destination_location)
	else
		edited_outfit.vars[destination_location] = path
	relocate_draft_box(path, source_location, destination_location, from_storage)
	if(swapped)
		relocate_draft_box(swapped, destination_location, source_location, to_storage)
	inventory_moves += list(list("from" = source_location, "to" = destination_location, "path" = path, "swap" = swapped))
	return TRUE

/datum/custom_outfit/proc/can_relocate_draft_box(path, source_location, destination_location, list/destination)
	if(!CUSTOM_OUTFIT_IS_STORAGE_PATH(path) || !destination?[path])
		return TRUE
	// Storage quantities group boxes of the same type. Do not merge rows that
	// describe different contents, since the template cannot represent that.
	var/key = "[path]"
	var/list/source_boxes = nested_storage_contents[source_location]
	var/list/dest_boxes = nested_storage_contents[destination_location]
	return json_encode(source_boxes?[key]) == json_encode(dest_boxes?[key])

/datum/custom_outfit/proc/relocate_draft_box(path, source_location, destination_location, list/source)
	if(!CUSTOM_OUTFIT_IS_STORAGE_PATH(path))
		return
	var/key = "[path]"
	var/list/source_boxes = nested_storage_contents[source_location]
	var/list/children = source_boxes?[key]
	if(!children)
		return
	var/list/dest_boxes = nested_storage_contents[destination_location]
	if(!dest_boxes)
		dest_boxes = list()
		nested_storage_contents[destination_location] = dest_boxes
	dest_boxes[key] = children.Copy()
	if(!source?[path])
		source_boxes -= key

/datum/custom_outfit/proc/live_inventory_container(mob/living/carbon/human/target, location)
	switch(location)
		if(CUSTOM_OUTFIT_CONTAINER_BACKPACK)
			return get_back_content_storage(target.back)
		if(CUSTOM_OUTFIT_CONTAINER_BELT)
			return isstorage(target.belt) ? target.belt : null

/datum/custom_outfit/proc/find_inventory_item(mob/living/carbon/human/target, location, path)
	if(!path)
		return null
	if(location in movable_inventory_slots)
		var/obj/item/item = target.vars[slot_to_human_var[location]]
		return item?.type == path ? item : null
	var/obj/item/container = live_inventory_container(target, location)
	for(var/obj/item/item in container?.contents)
		if(item.type == path)
			return item

/datum/custom_outfit/proc/place_moved_item(mob/living/carbon/human/target, obj/item/item, location)
	if(location in movable_inventory_slots)
		target.equip_to_slot(item, slot_to_item_flag[location], TRUE)
		return target.vars[slot_to_human_var[location]] == item
	var/obj/item/container = live_inventory_container(target, location)
	if(!container)
		return FALSE
	item.forceMove(container)
	return item.loc == container

/datum/custom_outfit/proc/detach_moved_item(mob/living/carbon/human/target, obj/item/item)
	if(item.loc == target)
		if(!target.temporarily_remove_item_from_inventory(item, force = TRUE))
			return FALSE
	item.move_to_null_space()
	return TRUE

/// Reuse live items when the draft started with them. Newly added items still
/// come from the normal outfit application path.
/datum/custom_outfit/proc/replay_inventory_moves(mob/living/carbon/human/target)
	for(var/list/move as anything in inventory_moves)
		var/source_location = move["from"]
		var/destination_location = move["to"]
		var/obj/item/item = find_inventory_item(target, source_location, move["path"])
		if(!item || HAS_TRAIT(item, TRAIT_NODROP))
			continue
		var/obj/item/swapped = find_inventory_item(target, destination_location, move["swap"])
		if(destination_location in movable_inventory_slots)
			if(target.vars[slot_to_human_var[destination_location]] != swapped)
				continue
		else if(!live_inventory_container(target, destination_location))
			continue
		if(move["swap"] && (!swapped || HAS_TRAIT(swapped, TRAIT_NODROP)))
			continue
		if(!detach_moved_item(target, item))
			continue
		if(swapped && !detach_moved_item(target, swapped))
			place_moved_item(target, item, source_location)
			continue
		if(!place_moved_item(target, item, destination_location) || (swapped && !place_moved_item(target, swapped, source_location)))
			detach_moved_item(target, item)
			place_moved_item(target, item, source_location)
			if(swapped)
				detach_moved_item(target, swapped)
				place_moved_item(target, swapped, destination_location)
