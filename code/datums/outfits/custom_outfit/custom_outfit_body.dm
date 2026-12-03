/datum/custom_outfit/proc/get_implant_zone(obj/item/organ/internal/organ_path)
	return check_zone(initial(organ_path.parent_organ_zone))

/datum/custom_outfit/proc/is_arm_cyberimp_path(implant_path)
	return ispath(implant_path, /obj/item/organ/internal/cyberimp/arm)

/datum/custom_outfit/proc/canonical_arm_implant(implant_path)
	var/path_text = "[implant_path]"
	if(copytext(path_text, -2) == "/l")
		return text2path(copytext(path_text, 1, -2))
	return implant_path

/datum/custom_outfit/proc/paired_leg_implant(implant_path)
	if(!ispath(implant_path, /obj/item/organ/internal/cyberimp/leg))
		return
	if(get_implant_zone(implant_path) == BODY_ZONE_L_LEG && copytext("[implant_path]", -2) == "/l")
		return text2path(copytext("[implant_path]", 1, -2))
	return text2path("[implant_path]/l")

/datum/custom_outfit/proc/get_available_body_zones()
	. = list()
	var/mob/living/carbon/human/target = target_mob
	if(!ishuman(target) || QDELETED(target))
		return
	for(var/body_zone in target.dna?.species?.has_limbs)
		var/list/limb_data = external_augmentations[body_zone]
		if(limb_data?["status"] == CUSTOM_OUTFIT_LIMB_STATUS_AMPUTATED)
			continue
		if(target.get_organ(body_zone) || limb_data || (body_zone in limb_changes))
			. += body_zone

/datum/custom_outfit/proc/organ_species_label(species_name)
	switch(species_name)
		if(SPECIES_HUMAN)
			return "Люди"
		if(SPECIES_TAJARAN)
			return "Таяры"
		if(SPECIES_VULPKANIN)
			return "Вульпканины"
		if(SPECIES_MACHINEPERSON)
			return "КПБ"
	return species_name

/// Index the actual organs declared by each species, including shared organs.
/datum/custom_outfit/proc/get_native_organ_origins()
	var/static/list/origins
	if(origins)
		return origins
	origins = list()
	for(var/species_name in GLOB.all_species)
		var/datum/species/species = GLOB.all_species[species_name]
		var/label = organ_species_label(species_name)
		for(var/slot in species.has_organ)
			var/obj/item/organ/internal/path = species.has_organ[slot]
			if(!ispath(path, /obj/item/organ/internal) || !initial(path.slot))
				continue
			var/datum/species/source_species = initial(path.species_type)
			if(species_name == SPECIES_HUMAN && ((source_species && source_species != /datum/species/human) || (initial(path.status) & ORGAN_ROBOT)))
				continue
			var/list/labels = origins[path]
			if(!labels)
				labels = list()
				origins[path] = labels
			labels |= label
	return origins

/datum/custom_outfit/proc/get_organ_catalog_paths()
	var/static/list/paths
	if(paths)
		return paths
	paths = list()
	for(var/path in get_native_organ_origins())
		paths += path
	for(var/base_path in list(
		/obj/item/organ/internal/eyes/cybernetic,
		/obj/item/organ/internal/ears/cybernetic,
		/obj/item/organ/internal/heart/cybernetic,
		/obj/item/organ/internal/lungs/cybernetic,
		/obj/item/organ/internal/liver/cybernetic,
		/obj/item/organ/internal/kidneys/cybernetic,
	))
		paths |= valid_typesof(base_path)
	return paths

/datum/custom_outfit/proc/add_organ_origin_data(list/item, obj/item/organ/internal/path)
	var/list/origins = get_native_organ_origins()
	var/datum/species/source_species = initial(path.species_type)
	var/origin = source_species ? organ_species_label(initial(source_species.name)) : null
	var/list/variants = origins[path]
	if(!origin && length(variants))
		origin = ("Люди" in variants) ? "Люди" : variants[1]
	if(!origin && (initial(path.status) & ORGAN_ROBOT))
		origin = "Кибернетика"
	item["organ_origin"] = origin
	var/list/filter_origins = variants?.Copy() || list()
	if(origin && origin != organ_species_label(SPECIES_HUMAN))
		filter_origins |= origin
	item["organ_origins"] = filter_origins
	item["species_restrictions"] = initial(path.species_restrictions)
	if(path == /obj/item/organ/internal/brain/mmi_holder/posibrain)
		var/obj/item/mmi/robotic_brain/positronic/brain = /obj/item/mmi/robotic_brain/positronic
		item["icon"] = initial(brain.icon)
		item["icon_state"] = initial(brain.icon_state)

/datum/custom_outfit/proc/get_body_catalog()
	var/static/list/catalog
	if(catalog)
		return catalog
	catalog = list()
	for(var/implant_path in valid_subtypesof(/obj/item/implant) - /obj/item/implant/mod)
		catalog += list(body_catalog_entry(implant_path, "biochip", ""))
	for(var/obj/item/organ/internal/cyberimp/implant_path as anything in valid_subtypesof(/obj/item/organ/internal/cyberimp) - /obj/item/organ/internal/cyberimp/leg)
		if(is_arm_cyberimp_path(implant_path))
			if(canonical_arm_implant(implant_path) != implant_path)
				continue
			catalog += list(body_catalog_entry(implant_path, "implant", BODY_ZONE_L_ARM))
			catalog += list(body_catalog_entry(implant_path, "implant", BODY_ZONE_R_ARM))
			continue
		var/body_zone = get_implant_zone(implant_path)
		if(ispath(implant_path, /obj/item/organ/internal/cyberimp/leg) && body_zone == BODY_ZONE_L_LEG && paired_leg_implant(implant_path))
			continue
		if(!initial(implant_path.slot) && !ispath(implant_path, /obj/item/organ/internal/cyberimp/leg))
			continue
		catalog += list(body_catalog_entry(implant_path, "implant", body_zone))
	for(var/organ_path in get_organ_catalog_paths())
		if(!ispath(organ_path, /obj/item/organ/internal/cyberimp))
			catalog += list(body_catalog_entry(organ_path, "organ", get_implant_zone(organ_path)))
	return catalog

/datum/custom_outfit/proc/body_catalog_entry(path, kind, body_zone)
	var/list/item = entry(path)
	item["id"] = body_choice_key(path, body_zone)
	item["kind"] = kind
	item["zone"] = body_zone
	item["paired"] = !!paired_leg_implant(path)
	if(kind == "implant" && !is_arm_cyberimp_path(path))
		add_cyberimplant_slot_data(item, path)
	else if(kind == "organ")
		var/obj/item/organ/internal/organ_path = path
		item["slot"] = initial(organ_path.slot)
		add_organ_origin_data(item, organ_path)
	return item

/datum/custom_outfit/proc/cyberimplant_conflict_role(obj/item/organ/internal/cyberimp/path)
	if(ispath(path, /obj/item/organ/internal/cyberimp/brain/anti_stun))
		return "cns_rebooter"
	if(ispath(path, /obj/item/organ/internal/cyberimp/brain/anti_sleep) && initial(path.slot) == INTERNAL_ORGAN_BRAIN_ANTISTUN)
		return "neural_jumpstarter"

/datum/custom_outfit/proc/add_cyberimplant_slot_data(list/item, obj/item/organ/internal/cyberimp/path)
	item["slot"] = initial(path.slot)
	item["conflict_role"] = cyberimplant_conflict_role(path)

/datum/custom_outfit/proc/body_choice_key(path, body_zone = "")
	return "[body_zone]|[path]"

/datum/custom_outfit/proc/mark_implant_changes(datum/outfit/outfit, list/arms)
	for(var/path in outfit.implants)
		implant_changes |= body_choice_key(path)
	for(var/path in outfit.cybernetic_implants)
		implant_changes |= body_choice_key(path, get_implant_zone(path))
	for(var/body_zone in arms)
		for(var/path in arms[body_zone])
			implant_changes |= body_choice_key(path, body_zone)

/datum/custom_outfit/proc/queue_body_items(list/ids)
	if(!islist(ids) || !length(ids))
		return FALSE
	var/list/available_zones = get_available_body_zones()
	var/mob/living/carbon/human/target = target_mob
	. = FALSE
	for(var/list/item as anything in get_body_catalog())
		if(!(item["id"] in ids))
			continue
		var/path = text2path(item["path"])
		var/body_zone = item["zone"]
		if(item["kind"] == "biochip")
			edited_outfit.implants |= path
			implant_changes |= body_choice_key(path)
		else if(!(body_zone in available_zones))
			continue
		else if(is_arm_cyberimp_path(path))
			var/list/side_implants = arm_implants[body_zone]
			side_implants |= path
			implant_changes |= body_choice_key(path, body_zone)
		else if(item["kind"] == "organ")
			var/list/restricted_to = item["species_restrictions"]
			if(length(restricted_to) && !(target.dna.species.name in restricted_to))
				continue
			var/slot = item["slot"]
			for(var/obj/item/organ/internal/old_path as anything in internal_augmentations.Copy())
				if(initial(old_path.slot) == slot)
					internal_augmentations -= old_path
			internal_augmentations[path] = TRUE
			organ_changes |= slot
			removed_organ_slots -= slot
		else
			var/paired_path = paired_leg_implant(path)
			if(paired_path)
				if(!(BODY_ZONE_L_LEG in available_zones) || !(BODY_ZONE_R_LEG in available_zones))
					continue
				queue_cyberimplant(paired_path)
			queue_cyberimplant(path)
		. = TRUE

/datum/custom_outfit/proc/queue_cyberimplant(obj/item/organ/internal/cyberimp/path)
	// Leg devices set their slot from their side during initialization.
	var/body_zone = get_implant_zone(path)
	var/slot = initial(path.slot)
	var/conflict_role = cyberimplant_conflict_role(path)
	for(var/obj/item/organ/internal/cyberimp/existing as anything in edited_outfit.cybernetic_implants.Copy())
		if(ispath(path, /obj/item/organ/internal/cyberimp/leg))
			if(!ispath(existing, /obj/item/organ/internal/cyberimp/leg) || get_implant_zone(existing) != body_zone)
				continue
		else
			if(!slot || slot != initial(existing.slot))
				continue
			var/existing_role = cyberimplant_conflict_role(existing)
			if(conflict_role && existing_role && conflict_role != existing_role)
				continue
		edited_outfit.cybernetic_implants -= existing
		implant_changes |= body_choice_key(existing, get_implant_zone(existing))
	edited_outfit.cybernetic_implants |= path
	implant_changes |= body_choice_key(path, body_zone)

/datum/custom_outfit/proc/remove_implant(path, body_zone)
	if(is_arm_cyberimp_path(path))
		var/list/side_implants = arm_implants[body_zone]
		if(!(path in side_implants))
			return FALSE
		side_implants -= path
		implant_changes |= body_choice_key(path, body_zone)
		return TRUE
	if(path in edited_outfit.implants)
		edited_outfit.implants -= path
		implant_changes |= body_choice_key(path)
		return TRUE
	if(path in edited_outfit.cybernetic_implants)
		edited_outfit.cybernetic_implants -= path
		implant_changes |= body_choice_key(path, get_implant_zone(path))
		var/paired_path = paired_leg_implant(path)
		if(paired_path)
			edited_outfit.cybernetic_implants -= paired_path
			implant_changes |= body_choice_key(paired_path, get_implant_zone(paired_path))
		return TRUE
	return FALSE

/datum/custom_outfit/proc/remove_augmentation(body_zone)
	if(!(body_zone in external_augmentations))
		return FALSE
	external_augmentations -= body_zone
	limb_changes |= body_zone
	var/dependent_zone = limb_amputation_dependents[body_zone]
	if(dependent_zone && external_augmentations[dependent_zone]?["status"] == CUSTOM_OUTFIT_LIMB_STATUS_AMPUTATED)
		external_augmentations -= dependent_zone
		limb_changes |= dependent_zone
	return TRUE

/datum/custom_outfit/proc/get_prosthetic_models()
	var/static/list/models
	if(models)
		return models
	models = list()
	for(var/company in GLOB.all_robolimbs)
		var/datum/robolimb/model = GLOB.all_robolimbs[company]
		if(!model.has_subtypes)
			continue
		models += list(list(
			"name" = model.company,
			"desc" = model.desc,
			"icon" = model.icon,
			"zones" = model.parts,
			"states" = icon_states_fast(model.icon),
		))
	return models

/datum/custom_outfit/proc/get_prosthetic_zones(list/available_zones)
	. = list()
	var/mob/living/carbon/human/target = target_mob
	if(QDELETED(target) || !ishuman(target) || !target.dna?.species)
		return
	for(var/body_zone in external_body_zones & target.dna.species.has_limbs)
		var/list/limb_data = target.dna.species.has_limbs[body_zone]
		var/obj/item/organ/external/path = limb_data["path"]
		var/parent_zone = initial(path.parent_organ_zone)
		if(parent_zone && !(parent_zone in available_zones))
			continue
		var/obj/item/organ/external/limb = target.get_organ(body_zone)
		var/list/settings = external_augmentations[body_zone]
		.[body_zone] = list(
			"icon_state" = limb?.icon_name || initial(path.icon_name),
			"can_amputate" = (body_zone in available_zones) && !(body_zone in no_amputate_zones),
			"company" = settings?["company"],
			"status" = settings?["status"],
		)

/datum/custom_outfit/proc/queue_external_augmentation(body_zone, status, company)
	if(!istext(body_zone))
		return FALSE
	var/list/zones = get_prosthetic_zones(get_available_body_zones())
	var/list/zone = zones[body_zone]
	if(!zone)
		return FALSE
	switch(status)
		if(CUSTOM_OUTFIT_LIMB_STATUS_AMPUTATED)
			if(!zone["can_amputate"])
				return FALSE
			company = null
		if(CUSTOM_OUTFIT_LIMB_STATUS_PROSTHETIC, CUSTOM_OUTFIT_LIMB_STATUS_AUGMENTED)
			if(!istext(company))
				return FALSE
			var/datum/robolimb/model = GLOB.all_robolimbs[company]
			if(!model?.has_subtypes || !(body_zone in model.parts) || !(zone["icon_state"] in icon_states_fast(model.icon)))
				return FALSE
		else
			return FALSE

	if(status == zone["status"] && company == zone["company"])
		return FALSE
	remember_draft(snapshot_draft())
	limb_changes |= body_zone
	external_augmentations[body_zone] = list("status" = status, "company" = company)
	if(status == CUSTOM_OUTFIT_LIMB_STATUS_AMPUTATED)
		var/dependent_zone = limb_amputation_dependents[body_zone]
		if(dependent_zone)
			limb_changes |= dependent_zone
			external_augmentations[dependent_zone] = list("status" = status, "company" = null)
	return TRUE

/datum/custom_outfit/proc/get_organ_templates()
	. = list()
	var/mob/living/carbon/human/target = target_mob
	if(!ishuman(target) || QDELETED(target) || !target.dna?.species)
		return
	for(var/slot in target.dna.species.has_organ)
		var/organ_path = target.dna.species.has_organ[slot]
		if(!ispath(organ_path, /obj/item/organ/internal/cyberimp))
			.[slot] = organ_path
	for(var/obj/item/organ/internal/organ as anything in target.internal_organs)
		if(!organ.slot || istype(organ, /obj/item/organ/internal/cyberimp))
			continue
		if((organ.slot in organ_changes) && .[organ.slot])
			continue
		.[organ.slot] = organ.type
	for(var/obj/item/organ/internal/path as anything in internal_augmentations)
		.[initial(path.slot)] = path

/datum/custom_outfit/proc/serialize_organ_slots()
	. = list()
	var/mob/living/carbon/human/target = target_mob
	var/list/templates = get_organ_templates()
	for(var/slot in templates)
		var/obj/item/organ/internal/path = templates[slot]
		var/list/item = entry(path)
		add_organ_origin_data(item, path)
		item["slot"] = slot
		item["zone"] = get_implant_zone(path)
		item["vital"] = initial(path.vital)
		item["unremovable"] = initial(path.unremovable)
		item["missing"] = (slot in removed_organ_slots) || (!(slot in organ_changes) && !target.get_organ_slot(slot))
		item["can_restore"] = !!target.dna.species.has_organ[slot] || !!target.get_organ_slot(slot)
		item["can_reset"] = (path in internal_augmentations) && !!target.dna.species.has_organ[slot] && path != target.dna.species.has_organ[slot]
		. += list(item)

/datum/custom_outfit/proc/set_organ_removed(slot, remove)
	var/list/templates = get_organ_templates()
	var/obj/item/organ/internal/path = templates[slot]
	if(!path || (remove && initial(path.unremovable)))
		return FALSE
	if(remove)
		removed_organ_slots |= slot
	else
		removed_organ_slots -= slot
	organ_changes |= slot
	return TRUE

/datum/custom_outfit/proc/reset_internal_augmentation(slot)
	var/mob/living/carbon/human/target = target_mob
	if(!ishuman(target) || !target.dna?.species?.has_organ[slot])
		return FALSE
	for(var/obj/item/organ/internal/path as anything in internal_augmentations)
		if(initial(path.slot) != slot)
			continue
		internal_augmentations -= path
		removed_organ_slots -= slot
		organ_changes |= slot
		return TRUE
	return FALSE

/datum/custom_outfit/proc/apply_body_configuration(mob/living/carbon/human/target, preview = FALSE)
	apply_external_augmentations(target, preview)
	apply_internal_augmentations(target, preview)
	var/cyber_applied = sync_cyberimplants(target, preview)
	var/bio_applied = preview || sync_bioimplants(target)
	target.recalculate_limbs_status()
	target.on_no_scan()
	return cyber_applied && bio_applied

/datum/custom_outfit/proc/apply_external_augmentations(mob/living/carbon/human/target, preview)
	for(var/body_zone in target.dna.species.has_limbs)
		if(!(body_zone in limb_changes) && (!preview || !(body_zone in external_augmentations)))
			continue
		var/list/settings = external_augmentations[body_zone]
		var/status = settings?["status"]
		var/obj/item/organ/external/limb = target.get_organ(body_zone)
		if(status == CUSTOM_OUTFIT_LIMB_STATUS_AMPUTATED)
			if(limb)
				qdel(limb.remove(target, ORGAN_MANIPULATION_NOEFFECT))
			continue
		var/list/limb_data = target.dna.species.has_limbs[body_zone]
		var/obj/item/organ/external/limb_path = limb_data["path"]
		var/parent_zone = initial(limb_path.parent_organ_zone)
		if(parent_zone && !target.get_organ(parent_zone))
			continue
		if(!limb)
			limb = new limb_path(target)
		else if(!status && limb.is_robotic() && !(initial(limb_path.status) & ORGAN_ROBOT))
			limb = restore_organic_limb(target, limb, limb_path)
		if(status)
			var/tough = status == CUSTOM_OUTFIT_LIMB_STATUS_AUGMENTED
			if(!limb.is_robotic() || limb.model != settings["company"] || limb.tough != tough)
				limb.tough = tough
				limb.robotize(make_tough = tough, company = settings["company"], convert_all = FALSE)

/datum/custom_outfit/proc/restore_organic_limb(mob/living/carbon/human/target, obj/item/organ/external/old_limb, limb_path)
	var/list/children = old_limb.children?.Copy()
	var/list/organs = old_limb.internal_organs?.Copy()
	old_limb.remove(target, ORGAN_MANIPULATION_NOEFFECT, ignore_children = TRUE)
	var/obj/item/organ/external/new_limb = new limb_path(target)
	for(var/obj/item/organ/external/child as anything in children)
		child.parent = new_limb
		LAZYOR(new_limb.children, child)
		LAZYREMOVE(old_limb.children, child)
	for(var/obj/item/organ/internal/organ as anything in organs)
		if(!QDELETED(organ))
			organ.insert(target, ORGAN_MANIPULATION_NOEFFECT)
	qdel(old_limb)
	return new_limb

/datum/custom_outfit/proc/apply_internal_augmentations(mob/living/carbon/human/target, preview)
	var/list/desired = list()
	for(var/obj/item/organ/internal/path as anything in internal_augmentations)
		desired[initial(path.slot)] = path
	var/list/slots = preview ? (organ_changes | desired | removed_organ_slots) : organ_changes
	for(var/slot in slots)
		var/obj/item/organ/internal/existing = target.get_organ_slot(slot)
		if(slot in removed_organ_slots)
			if(existing && !existing.unremovable)
				var/vital = existing.vital
				delete_internal_organ(target, existing)
				if(!preview && vital && target.stat != DEAD)
					target.death()
			continue
		var/organ_path = desired[slot] || target.dna.species.has_organ[slot]
		if(!organ_path || existing?.type == organ_path || !target.get_organ(get_implant_zone(organ_path)))
			continue
		if(!desired[slot] || organ_path == /obj/item/organ/internal/brain/mmi_holder/posibrain)
			// The positronic holder deletes itself if initialized without an owner.
			var/obj/item/organ/internal/replacement = new organ_path(target)
			if(replacement.owner == target && existing)
				qdel(existing)
			continue
		var/obj/item/organ/internal/replacement = new organ_path
		if(!replacement.can_insert(null, target))
			qdel(replacement)
			continue
		replacement.insert(target, ORGAN_MANIPULATION_NOEFFECT)
		if(replacement.owner == target && existing)
			qdel(existing)

/datum/custom_outfit/proc/delete_internal_organ(mob/living/carbon/human/target, obj/item/organ/internal/organ)
	organ.remove(target, ORGAN_MANIPULATION_NOEFFECT)
	qdel(organ)

/datum/custom_outfit/proc/sync_bioimplants(mob/living/carbon/human/target)
	. = TRUE
	var/list/installed = list()
	for(var/obj/item/implant/implant in target.contents.Copy())
		if(implant.imp_in != target)
			continue
		if(implant.type in edited_outfit.implants)
			installed |= implant.type
			continue
		if(!(body_choice_key(implant.type) in implant_changes))
			continue
		implant.removed(target)
		qdel(implant)
	for(var/path in edited_outfit.implants - installed)
		if(!(body_choice_key(path) in implant_changes))
			continue
		var/obj/item/implant/implant = new path
		if(QDELETED(implant) || !implant.implant(target, null))
			. = FALSE
			if(!QDELETED(implant))
				qdel(implant)

/datum/custom_outfit/proc/sync_cyberimplants(mob/living/carbon/human/target, preview)
	. = TRUE
	var/list/installed = list()
	var/list/installed_arms = list(BODY_ZONE_L_ARM = list(), BODY_ZONE_R_ARM = list())
	for(var/obj/item/organ/internal/cyberimp/implant in target.internal_organs.Copy())
		var/body_zone = implant.parent_organ_zone
		var/path = implant.type
		if(istype(implant, /obj/item/organ/internal/cyberimp/arm))
			path = canonical_arm_implant(path)
			var/list/side_implants = arm_implants[body_zone]
			if(path in side_implants)
				var/list/side_installed = installed_arms[body_zone]
				side_installed |= path
				continue
		else if(path in edited_outfit.cybernetic_implants)
			installed |= path
			continue
		if(!preview && !(body_choice_key(path, check_zone(body_zone)) in implant_changes))
			continue
		delete_internal_organ(target, implant)

	var/use_separate_neural_slot = FALSE
	for(var/obj/item/organ/internal/cyberimp/brain/path as anything in edited_outfit.cybernetic_implants)
		if(ispath(path, /obj/item/organ/internal/cyberimp/brain/anti_stun))
			use_separate_neural_slot = TRUE
			break
	update_custom_neural_slot(target, use_separate_neural_slot, installed)

	var/list/handled_pairs = list()
	for(var/path in edited_outfit.cybernetic_implants - installed)
		var/body_zone = get_implant_zone(path)
		if(path in handled_pairs)
			continue
		if(!preview && !(body_choice_key(path, body_zone) in implant_changes))
			continue
		var/other_leg = paired_leg_implant(path)
		if(other_leg && (other_leg in edited_outfit.cybernetic_implants))
			handled_pairs |= other_leg
			if(!install_leg_pair(target, path, other_leg, installed))
				. = FALSE
		else if(!install_cyberimplant(target, path, body_zone, use_separate_neural_slot))
			. = FALSE
	for(var/body_zone in arm_implants)
		var/list/paths = arm_implants[body_zone]
		for(var/path in paths - installed_arms[body_zone])
			if(!preview && !(body_choice_key(path, body_zone) in implant_changes))
				continue
			if(!install_cyberimplant(target, path, body_zone))
				. = FALSE

/datum/custom_outfit/proc/install_leg_pair(mob/living/carbon/human/target, path, other_path, list/installed)
	if(!target.get_organ(BODY_ZONE_L_LEG) || !target.get_organ(BODY_ZONE_R_LEG))
		return FALSE
	var/list/staged = list()
	for(var/leg_path in list(path, other_path) - installed)
		var/obj/item/organ/internal/cyberimp/leg/implant = new leg_path
		if(QDELETED(implant))
			QDEL_LIST(staged)
			return FALSE
		staged += implant
		if(target.get_organ_slot(implant.slot) || !implant.can_insert(null, target))
			QDEL_LIST(staged)
			return FALSE
	for(var/obj/item/organ/internal/cyberimp/leg/implant as anything in staged)
		implant.insert(target, ORGAN_MANIPULATION_NOEFFECT)
	return TRUE

/datum/custom_outfit/proc/update_custom_neural_slot(mob/living/carbon/human/target, use_separate_slot, list/installed)
	var/old_slot = use_separate_slot ? INTERNAL_ORGAN_BRAIN_ANTISTUN : CUSTOM_OUTFIT_NEURAL_JUMPSTARTER_SLOT
	var/new_slot = use_separate_slot ? CUSTOM_OUTFIT_NEURAL_JUMPSTARTER_SLOT : INTERNAL_ORGAN_BRAIN_ANTISTUN
	var/obj/item/organ/internal/cyberimp/brain/anti_sleep/implant = target.get_organ_slot(old_slot)
	if(!istype(implant) || !(implant.type in installed) || initial(implant.slot) != INTERNAL_ORGAN_BRAIN_ANTISTUN || target.get_organ_slot(new_slot))
		return
	// Preserve the installed implant and its cooldown when toggling CNS Rebooter.
	target.internal_organs_slot[old_slot] = null
	implant.slot = new_slot
	target.internal_organs_slot[new_slot] = implant

/datum/custom_outfit/proc/install_cyberimplant(mob/living/carbon/human/target, path, body_zone, use_separate_neural_slot = FALSE)
	if(!target.get_organ(body_zone))
		return FALSE
	var/obj/item/organ/internal/cyberimp/implant = new path
	if(QDELETED(implant))
		return FALSE
	if(is_arm_cyberimp_path(path))
		var/obj/item/organ/internal/cyberimp/arm/arm_implant = implant
		arm_implant.parent_organ_zone = body_zone
		arm_implant.slot = "[body_zone]_device"
		if(target.get_organ_slot(arm_implant.slot))
			arm_implant.slot = "[body_zone]_device_[path]"
		arm_implant.update_transform()
	else if(use_separate_neural_slot && cyberimplant_conflict_role(path) == "neural_jumpstarter")
		// The admin editor can keep both implants without changing their normal surgery slots.
		implant.slot = CUSTOM_OUTFIT_NEURAL_JUMPSTARTER_SLOT
	if(!implant.slot || target.get_organ_slot(implant.slot) || !implant.can_insert(null, target))
		qdel(implant)
		return FALSE
	implant.insert(target, ORGAN_MANIPULATION_NOEFFECT)
	if(implant.owner == target)
		return TRUE
	qdel(implant)
	return FALSE
