/// Flattens the staged outfit so the editor can position buttons over the preview.
/datum/custom_outfit/proc/regenerate_preview_dummy()
	preview_pending = FALSE
	var/mob/living/carbon/human/target = target_mob
	if(QDELETED(src) || QDELETED(target) || !ishuman(target) || !target.dna?.species)
		return
	var/mob/living/carbon/human/dummy = new target.type
	dummy.setDir(SOUTH)
	copy_appearance(target, dummy)
	apply_body_configuration(dummy, preview = TRUE)
	var/datum/outfit/final_outfit = make_final_outfit()
	dummy.equipOutfit(final_outfit)
	var/icon/snapshot = getFlatIcon(dummy, SOUTH)
	preview_icon = snapshot ? icon2base64(snapshot) : null
	qdel(final_outfit)
	qdel(dummy)
	preview_dirty = FALSE
	SStgui.update_uis(src)
