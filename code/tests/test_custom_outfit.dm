/datum/unit_test/room_test/custom_outfit_body/Run()
	var/mob/living/carbon/human/subject = allocate(/mob/living/carbon/human)
	var/datum/custom_outfit/editor = allocate(/datum/custom_outfit, subject)
	var/obj/item/organ/external/arm = subject.get_organ(BODY_ZONE_R_ARM)
	var/obj/item/organ/internal/heart = subject.get_organ_slot(INTERNAL_ORGAN_HEART)
	arm.external_receive_damage(0, 12, forced = TRUE)
	var/arm_damage = arm.burn_dam

	var/right_arm = editor.body_choice_key(/obj/item/organ/internal/cyberimp/arm/surgery, BODY_ZONE_R_ARM)
	var/left_arm = editor.body_choice_key(/obj/item/organ/internal/cyberimp/arm/surgery, BODY_ZONE_L_ARM)
	var/toolset = editor.body_choice_key(/obj/item/organ/internal/cyberimp/arm/toolset, BODY_ZONE_R_ARM)
	var/jumpboots = editor.body_choice_key(/obj/item/organ/internal/cyberimp/leg/jumpboots, BODY_ZONE_R_LEG)
	TEST_ASSERT(editor.queue_body_items(list(right_arm, left_arm, toolset, jumpboots)), "The editor did not queue the selected body options.")
	TEST_ASSERT(editor.apply_body_configuration(subject), "The editor did not install the selected implants.")
	TEST_ASSERT_EQUAL(subject.get_organ(BODY_ZONE_R_ARM), arm, "Adding an implant rebuilt the arm.")
	TEST_ASSERT_EQUAL(arm.burn_dam, arm_damage, "Adding an implant changed limb damage.")
	TEST_ASSERT_EQUAL(subject.get_organ_slot(INTERNAL_ORGAN_HEART), heart, "Adding an implant replaced a healthy organ.")

	var/list/right_devices = list()
	var/list/left_devices = list()
	for(var/obj/item/organ/internal/cyberimp/arm/device in subject.internal_organs)
		if(device.parent_organ_zone == BODY_ZONE_R_ARM)
			right_devices[device.type] = device
		else if(device.parent_organ_zone == BODY_ZONE_L_ARM)
			left_devices[device.type] = device
	TEST_ASSERT_NOTNULL(right_devices[/obj/item/organ/internal/cyberimp/arm/surgery], "The right arm is missing the surgical kit.")
	TEST_ASSERT_NOTNULL(right_devices[/obj/item/organ/internal/cyberimp/arm/toolset], "A second device did not fit in the right arm.")
	TEST_ASSERT_NOTNULL(left_devices[/obj/item/organ/internal/cyberimp/arm/surgery], "The same implant type could not be installed on the other arm.")
	var/obj/item/organ/internal/cyberimp/leg/right_boot = subject.get_organ_slot(INTERNAL_ORGAN_R_LEG_DEVICE)
	TEST_ASSERT_NOTNULL(right_boot, "The paired implant did not fill the right leg.")
	TEST_ASSERT(right_boot.HasBoth(), "The paired implant did not fill both leg slots.")

	var/datum/custom_outfit/reloaded = allocate(/datum/custom_outfit, subject)
	TEST_ASSERT(reloaded.apply_save_data(json_decode(json_encode(editor.get_save_data()))), "The saved outfit could not be reloaded.")
	TEST_ASSERT_EQUAL(length(reloaded.arm_implants[BODY_ZONE_R_ARM]), 2, "Saving lost an implant sharing the same arm.")
	TEST_ASSERT_EQUAL(length(reloaded.arm_implants[BODY_ZONE_L_ARM]), 1, "Saving lost an implant sharing a type with the opposite arm.")
	var/list/legacy_save = json_decode(json_encode(editor.get_save_data()))
	var/list/outfit_data = legacy_save["outfit"]
	var/left_toolset = "[/obj/item/organ/internal/cyberimp/arm/toolset]"
	outfit_data["cybernetic_implants"] = list(left_toolset)
	legacy_save["version"] = 3
	legacy_save["arm_implants"] = null
	var/list/legacy_sides = list()
	legacy_sides[left_toolset] = BODY_ZONE_L_ARM
	legacy_save["arm_implant_sides"] = legacy_sides
	TEST_ASSERT(reloaded.validate_save_data(legacy_save), "A version 3 outfit was rejected.")
	TEST_ASSERT(reloaded.apply_save_data(legacy_save), "A version 3 outfit could not be migrated.")
	TEST_ASSERT(/obj/item/organ/internal/cyberimp/arm/toolset in reloaded.arm_implants[BODY_ZONE_L_ARM], "Migration lost the saved arm side.")

	TEST_ASSERT(editor.remove_implant(/obj/item/organ/internal/cyberimp/arm/toolset, BODY_ZONE_R_ARM), "The editor did not queue removal by arm and type.")
	TEST_ASSERT(editor.apply_body_configuration(subject), "The editor did not apply implant removal.")
	TEST_ASSERT(QDELETED(right_devices[/obj/item/organ/internal/cyberimp/arm/toolset]), "The removed device still exists.")
	TEST_ASSERT_NOT(QDELETED(right_devices[/obj/item/organ/internal/cyberimp/arm/surgery]), "Removing one device also removed the other device in the same arm.")

/datum/unit_test/room_test/custom_outfit_brain_implants/Run()
	var/mob/living/carbon/human/subject = allocate(/mob/living/carbon/human)
	var/datum/custom_outfit/editor = allocate(/datum/custom_outfit, subject)
	var/jumpstarter_path = /obj/item/organ/internal/cyberimp/brain/anti_sleep
	var/rebooter_path = /obj/item/organ/internal/cyberimp/brain/anti_stun
	var/jumpstarter = editor.body_choice_key(jumpstarter_path, BODY_ZONE_HEAD)
	var/rebooter = editor.body_choice_key(rebooter_path, BODY_ZONE_HEAD)

	TEST_ASSERT(editor.queue_body_items(list(jumpstarter)), "The Neural Jumpstarter could not be queued.")
	TEST_ASSERT(editor.apply_body_configuration(subject), "A standalone Neural Jumpstarter failed to install.")
	var/obj/item/organ/internal/cyberimp/brain/anti_sleep/installed = subject.get_organ_slot(INTERNAL_ORGAN_BRAIN_ANTISTUN)
	TEST_ASSERT(istype(installed), "The Neural Jumpstarter did not use its regular slot.")

	TEST_ASSERT(editor.queue_body_items(list(rebooter)), "The CNS Rebooter could not be queued.")
	TEST_ASSERT(editor.apply_body_configuration(subject), "The CNS Rebooter could not be installed with a Neural Jumpstarter present.")
	TEST_ASSERT_EQUAL(subject.get_organ_slot(CUSTOM_OUTFIT_NEURAL_JUMPSTARTER_SLOT), installed, "Adding the CNS Rebooter replaced the existing Neural Jumpstarter.")
	var/obj/item/organ/internal/rebooter_implant = subject.get_organ_slot(INTERNAL_ORGAN_BRAIN_ANTISTUN)
	TEST_ASSERT_EQUAL(rebooter_implant?.type, rebooter_path, "The CNS Rebooter is missing.")

	var/mob/living/carbon/human/other_subject = allocate(/mob/living/carbon/human)
	var/datum/custom_outfit/reloaded = allocate(/datum/custom_outfit, other_subject)
	TEST_ASSERT(reloaded.apply_save_data(json_decode(json_encode(editor.get_save_data()))), "An outfit with both implants could not be reloaded.")
	TEST_ASSERT(reloaded.apply_body_configuration(other_subject), "Installing both implants on a fresh target failed.")
	var/obj/item/organ/internal/reloaded_jumpstarter = other_subject.get_organ_slot(CUSTOM_OUTFIT_NEURAL_JUMPSTARTER_SLOT)
	var/obj/item/organ/internal/reloaded_rebooter = other_subject.get_organ_slot(INTERNAL_ORGAN_BRAIN_ANTISTUN)
	TEST_ASSERT_EQUAL(reloaded_jumpstarter?.type, jumpstarter_path, "The reloaded outfit did not install the Neural Jumpstarter.")
	TEST_ASSERT_EQUAL(reloaded_rebooter?.type, rebooter_path, "The reloaded outfit did not install the CNS Rebooter.")

	var/compatible_path = /obj/item/organ/internal/cyberimp/brain/anti_sleep/hardened/compatible
	TEST_ASSERT_NULL(reloaded.cyberimplant_conflict_role(compatible_path), "The compatible variant should not show a warning.")
	TEST_ASSERT(reloaded.queue_body_items(list(reloaded.body_choice_key(compatible_path, BODY_ZONE_HEAD))), "The compatible variant could not be queued.")
	TEST_ASSERT(reloaded.apply_body_configuration(other_subject), "Installing the compatible variant failed.")
	TEST_ASSERT_EQUAL(other_subject.get_organ_slot(CUSTOM_OUTFIT_NEURAL_JUMPSTARTER_SLOT), reloaded_jumpstarter, "The compatible variant replaced the existing Neural Jumpstarter.")

	TEST_ASSERT(editor.remove_implant(rebooter_path, BODY_ZONE_HEAD), "The CNS Rebooter could not be removed from the draft.")
	TEST_ASSERT(editor.apply_body_configuration(subject), "Removing the CNS Rebooter failed.")
	TEST_ASSERT_EQUAL(subject.get_organ_slot(INTERNAL_ORGAN_BRAIN_ANTISTUN), installed, "Removing the CNS Rebooter did not restore the Neural Jumpstarter to its original slot.")
	TEST_ASSERT_NULL(subject.get_organ_slot(CUSTOM_OUTFIT_NEURAL_JUMPSTARTER_SLOT), "The alternate slot was not cleared.")

/datum/unit_test/room_test/custom_outfit_id_access/Run()
	var/mob/living/carbon/human/subject = allocate(/mob/living/carbon/human)
	var/datum/custom_outfit/editor = allocate(/datum/custom_outfit, subject)
	TEST_ASSERT(editor.prepare_id_card(), "The access editor could not add a blank card.")
	TEST_ASSERT_EQUAL(editor.edited_outfit.id, /obj/item/card/id, "The access editor did not stage a standard ID.")
	TEST_ASSERT(!length(editor.id_card_data["access"]), "The staged ID had default access.")
	TEST_ASSERT(editor.undo_draft(), "Staging the blank ID could not be undone.")
	TEST_ASSERT_NULL(editor.edited_outfit.id, "Undo did not clear the staged ID.")
	TEST_ASSERT(editor.prepare_id_card(), "The blank card could not be staged again.")

	TEST_ASSERT(editor.set_id_region_access(REGION_CENTCOMM, TRUE), "CentComm access could not be granted.")
	TEST_ASSERT_EQUAL(length(editor.id_card_data["access"]), length(get_all_centcom_access()), "Granting CentComm also added station access.")
	TEST_ASSERT(editor.set_id_region_access(REGION_ALL, TRUE), "Station access could not be granted.")
	TEST_ASSERT(editor.set_id_region_access(REGION_TAIPAN, TRUE), "Syndicate access could not be granted.")
	TEST_ASSERT(editor.set_id_region_access(REGION_CENTCOMM, FALSE), "CentComm access could not be revoked.")
	TEST_ASSERT(ACCESS_MEDICAL in editor.id_card_data["access"], "Revoking CentComm removed station access.")
	TEST_ASSERT(ACCESS_SYNDICATE_CONTAINER in editor.id_card_data["access"], "The Syndicate container access is missing.")
	TEST_ASSERT_NOT(ACCESS_CENT_MEDICAL in editor.id_card_data["access"], "CentComm access survived revocation.")

	var/list/all_access = get_custom_outfit_access_codes()
	TEST_ASSERT(ACCESS_USSP_ENGINEERING in all_access, "The catalog is missing USSP engineering access.")
	TEST_ASSERT(161 in all_access, "The catalog is missing the access used by the pirate base map.")
	editor.id_card_data["access"] = all_access
	var/datum/custom_outfit/reloaded = allocate(/datum/custom_outfit, subject)
	TEST_ASSERT(reloaded.apply_save_data(json_decode(json_encode(editor.get_save_data()))), "An outfit with all ID accesses could not be reloaded.")
	TEST_ASSERT_EQUAL(length(reloaded.id_card_data["access"]), length(all_access), "Saving and loading lost ID accesses.")
	var/obj/item/card/id/card = allocate(/obj/item/card/id)
	subject.equip_to_slot(card, ITEM_SLOT_ID, TRUE)
	reloaded.apply_id_card_data(subject)
	TEST_ASSERT(ACCESS_USSP_ENGINEERING in card.access, "Applying the outfit did not grant USSP access on the actual card.")
	TEST_ASSERT(161 in card.access, "Applying the outfit did not grant pirate base access on the actual card.")

/datum/unit_test/room_test/custom_outfit_species_organs/Run()
	var/mob/living/carbon/human/subject = allocate(/mob/living/carbon/human)
	subject.mind_initialize()
	var/datum/mind/original_mind = subject.mind
	var/datum/custom_outfit/editor = allocate(/datum/custom_outfit, subject)

	var/tajaran_heart = /obj/item/organ/internal/heart/tajaran
	var/vulpkanin_lungs = /obj/item/organ/internal/lungs/vulpkanin
	var/ipc_brain = /obj/item/organ/internal/brain/mmi_holder/posibrain
	var/list/native_paths = editor.get_organ_catalog_paths()
	TEST_ASSERT(/obj/item/organ/internal/heart in native_paths, "The catalog is missing the standard human heart.")
	TEST_ASSERT(/obj/item/organ/internal/lungs/vox in native_paths, "The catalog is missing the vox lungs.")
	TEST_ASSERT(/obj/item/organ/internal/heart/cybernetic in native_paths, "The catalog lost the existing cybernetic replacements.")
	TEST_ASSERT(/obj/item/organ/internal/cell in native_paths, "The catalog is missing the IPC battery.")
	TEST_ASSERT(/obj/item/organ/internal/eyes/optical_sensor in native_paths, "The catalog is missing the IPC optical sensor.")
	TEST_ASSERT(/obj/item/organ/internal/ears/microphone in native_paths, "The catalog is missing the IPC microphone.")
	var/list/expected_human_paths = list()
	var/datum/species/human/human_species = GLOB.all_species[SPECIES_HUMAN]
	for(var/slot in human_species.has_organ)
		expected_human_paths |= "[human_species.has_organ[slot]]"
	var/list/human_paths = list()
	for(var/list/item as anything in editor.get_body_catalog())
		var/list/origins = item["organ_origins"]
		if(item["kind"] == "organ" && origins && (editor.organ_species_label(SPECIES_HUMAN) in origins))
			human_paths |= item["path"]
	TEST_ASSERT(!length(human_paths ^ expected_human_paths), "The Human filter should contain exactly the species' natural organs.")
	TEST_ASSERT(editor.queue_body_items(list(
		editor.body_choice_key(tajaran_heart, BODY_ZONE_CHEST),
		editor.body_choice_key(vulpkanin_lungs, BODY_ZONE_CHEST),
		editor.body_choice_key(ipc_brain, BODY_ZONE_CHEST),
	)), "The editor did not queue organs from different species.")

	var/datum/custom_outfit/reloaded = allocate(/datum/custom_outfit, subject)
	TEST_ASSERT(reloaded.apply_save_data(json_decode(json_encode(editor.get_save_data()))), "The saved organ selection could not be loaded.")
	TEST_ASSERT(reloaded.apply_body_configuration(subject), "The editor could not apply the loaded organ selection.")
	var/obj/item/organ/internal/heart/heart = subject.get_organ_slot(INTERNAL_ORGAN_HEART)
	var/obj/item/organ/internal/lungs/lungs = subject.get_organ_slot(INTERNAL_ORGAN_LUNGS)
	var/obj/item/organ/internal/brain/mmi_holder/posibrain/brain = subject.get_organ_slot(INTERNAL_ORGAN_BRAIN)
	TEST_ASSERT_EQUAL(heart?.type, tajaran_heart, "The Tajaran heart was not installed.")
	TEST_ASSERT_EQUAL(lungs?.type, vulpkanin_lungs, "The Vulpkanin lungs were not installed.")
	TEST_ASSERT(istype(brain) && brain.stored_mmi, "The positronic brain was not installed with its internal MMI.")
	TEST_ASSERT_EQUAL(subject.mind, original_mind, "Replacing the brain transferred the player's mind away from the character.")

	var/datum/custom_outfit/reopened = allocate(/datum/custom_outfit, subject)
	TEST_ASSERT(tajaran_heart in reopened.internal_augmentations, "Reopening the editor lost the organic replacement.")
	TEST_ASSERT(reopened.reset_internal_augmentation(INTERNAL_ORGAN_BRAIN), "The editor could not reset the positronic brain.")
	TEST_ASSERT(reopened.apply_body_configuration(subject), "The editor could not restore the species default.")
	var/obj/item/organ/internal/new_brain = subject.get_organ_slot(INTERNAL_ORGAN_BRAIN)
	TEST_ASSERT_EQUAL(new_brain?.type, /obj/item/organ/internal/brain, "Resetting the slot did not restore the human brain.")
	TEST_ASSERT_EQUAL(subject.mind, original_mind, "Restoring the human brain transferred the player's mind.")
	TEST_ASSERT_EQUAL(subject.get_organ_slot(INTERNAL_ORGAN_HEART), heart, "Resetting the brain also replaced the heart.")

/datum/unit_test/room_test/custom_outfit_prosthetic_picker/Run()
	var/mob/living/carbon/human/subject = allocate(/mob/living/carbon/human)
	var/datum/custom_outfit/editor = allocate(/datum/custom_outfit, subject)
	var/company = "Bishop Cybernetics"
	var/datum/robolimb/model = GLOB.all_robolimbs[company]
	var/list/zones = editor.get_prosthetic_zones(editor.get_available_body_zones())
	var/list/arm_zone = zones[BODY_ZONE_R_ARM]
	TEST_ASSERT(arm_zone && (arm_zone["icon_state"] in icon_states_fast(model.icon)), "The right arm does not have a preview for the Bishop model.")
	var/list/catalog_entry
	for(var/list/item as anything in editor.get_prosthetic_models())
		if(item["name"] == company)
			catalog_entry = item
			break
	TEST_ASSERT(catalog_entry && catalog_entry["icon"] == model.icon, "The catalog did not send the sprite used by the selected model.")
	TEST_ASSERT_NOT(editor.queue_external_augmentation(BODY_ZONE_HEAD, CUSTOM_OUTFIT_LIMB_STATUS_AMPUTATED, null), "The picker accepted an invalid amputation.")
	TEST_ASSERT_NOT(editor.queue_external_augmentation(BODY_ZONE_R_ARM, CUSTOM_OUTFIT_LIMB_STATUS_PROSTHETIC, "missing model"), "The picker accepted an unknown model.")
	TEST_ASSERT(editor.queue_external_augmentation(BODY_ZONE_R_ARM, CUSTOM_OUTFIT_LIMB_STATUS_PROSTHETIC, company), "The picker did not queue the selected prosthesis.")
	var/obj/item/organ/external/limb = subject.get_organ(BODY_ZONE_R_ARM)
	TEST_ASSERT_NOT(limb.is_robotic(), "Selecting a prosthesis modified the live character.")
	TEST_ASSERT(editor.undo_draft(), "The prosthesis selection could not be undone.")
	TEST_ASSERT(editor.queue_external_augmentation(BODY_ZONE_R_ARM, CUSTOM_OUTFIT_LIMB_STATUS_AUGMENTED, company), "The picker did not queue an armored prosthesis.")
	TEST_ASSERT(editor.apply_body_configuration(subject), "The editor did not apply the prosthesis.")
	TEST_ASSERT(limb.is_robotic() && limb.tough, "The installed prosthesis lost the selected augmentation settings.")
	TEST_ASSERT_EQUAL(limb.force_icon, model.icon, "The installed limb did not use the previewed sprite.")
