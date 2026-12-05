/mob/vv_get_dropdown()
	. = ..()
	VV_DROPDOWN_OPTION("", "--- /mob ---")
	VV_DROPDOWN_OPTION(VV_HK_PLAYER_PANEL, "Show player panel")
	VV_DROPDOWN_OPTION(VV_HK_LANGUAGE_MENU, "Language Menu")
	VV_DROPDOWN_OPTION(VV_HK_ADD_VERB, "Add Verb")
	VV_DROPDOWN_OPTION(VV_HK_REMOVE_VERB, "Remove Verb")
	VV_DROPDOWN_OPTION(VV_HK_BUILDMODE, "Toggle Buildmode")
	VV_DROPDOWN_OPTION(VV_HK_CHANGE_VOICE, "Change Voice")
	VV_DROPDOWN_OPTION(VV_HK_DIRECT_CONTROL, "Assume Direct Control")
	VV_DROPDOWN_OPTION(VV_HK_OFFER_GHOSTS, "Offer Control to Ghosts")
	VV_DROPDOWN_OPTION(VV_HK_DROP_ALL, "Drop Everything")
	VV_DROPDOWN_OPTION(VV_HK_GIVE_DISEASE, "Give Disease")
	VV_DROPDOWN_OPTION(VV_HK_GIVE_SPELL, "Give Spell")
	VV_DROPDOWN_OPTION(VV_HK_GODMODE, "Toggle Godmode")
	VV_DROPDOWN_OPTION(VV_HK_REGEN_ICONS, "Regenerate Icons")
	VV_DROPDOWN_OPTION(VV_HK_GIB, "Gib")
	VV_DROPDOWN_OPTION(VV_HK_LLM_BRAIN, "Toggle LLM Brain")

/mob/vv_do_topic(list/href_list)
	. = ..()

	if(!.)
		return

	if(href_list[VV_HK_LANGUAGE_MENU])
		if(!check_rights(R_SPAWN))
			return

		get_language_holder().open_language_menu(usr)

	if(href_list[VV_HK_CHANGE_VOICE])
		if(!check_rights(R_SPAWN))
			return

		var/old_tts_seed = tts_seed
		var/new_tts_seed = change_voice(usr)
		if(!new_tts_seed)
			return

		to_chat(usr, "Changed voice from [old_tts_seed] to [new_tts_seed] for [src].", confidential = TRUE)
		to_chat(src, span_notice("Your voice has been changed from [old_tts_seed] to [new_tts_seed]."), confidential = TRUE)
		log_and_message_admins("has changed [key_name(src)]'s voice from [old_tts_seed] to [new_tts_seed]")

	if(href_list[VV_HK_ADD_VERB])
		if(!check_rights(R_DEBUG))
			return

		var/list/possibleverbs = list()
		possibleverbs += "Cancel" // One for the top...
		possibleverbs += typesof(/datum/verb_metadata/mob, /datum/verb_metadata/mob/living)
		switch(type)
			if(/mob/living/carbon/human)
				possibleverbs += typesof(/datum/verb_metadata/mob/living/carbon, /datum/verb_metadata/mob/living/carbon/human)
			if(/mob/living/silicon/robot)
				possibleverbs += typesof(/datum/verb_metadata/mob/living/silicon, /datum/verb_metadata/mob/living/silicon/robot)
			if(/mob/living/silicon/ai)
				possibleverbs += typesof(/datum/verb_metadata/mob/living/silicon, /datum/verb_metadata/mob/living/silicon/ai)
		possibleverbs += "Cancel" // ...And one for the bottom

		var/verb = tgui_input_list(usr, "Select a verb!", "Verbs", possibleverbs, null)
		if(QDELETED(src))
			to_chat(usr, "Mob doesn't exist anymore", confidential = TRUE)
			return
		if(!verb || verb == "Cancel")
			return

		ASSIGN_GAME_VERB_DIRECT(src, verb)
		message_admins("[key_name_admin(usr)] has given [key_name_admin(src)] the verb [verb]")
		log_admin("[key_name(usr)] has given [key_name(src)] the verb [verb]")

	if(href_list[VV_HK_REMOVE_VERB])
		if(!check_rights(R_DEBUG))
			return

		var/verb = tgui_input_list(usr, "Please choose a verb to remove.", "Verbs", verbs)
		if(QDELETED(src))
			to_chat(usr, "Mob doesn't exist anymore", confidential = TRUE)
			return
		if(!verb)
			return

		remove_verb(src, verb)
		message_admins("[key_name_admin(usr)] has removed verb [verb] from [key_name_admin(src)]")
		log_admin("[key_name(usr)] has removed verb [verb] from [key_name(src)]")

	if(href_list[VV_HK_REGEN_ICONS])
		if(!check_rights(R_DEBUG|R_ADMIN))
			return
		regenerate_icons()

	if(href_list[VV_HK_OFFER_GHOSTS])
		if(!check_rights(R_DEBUG|R_ADMIN))
			return
		offer_control(src)

	if(href_list[VV_HK_DIRECT_CONTROL])
		return SSadmin_verbs.dynamic_invoke_verb(usr, /datum/admin_verb/cmd_assume_direct_control, src)

	if(href_list[VV_HK_DROP_ALL])
		return SSadmin_verbs.dynamic_invoke_verb(usr, /datum/admin_verb/drop_everything, src)

	if(href_list[VV_HK_GIVE_DISEASE])
		SSadmin_verbs.dynamic_invoke_verb(usr, /datum/admin_verb/give_disease, src)

	if(href_list[VV_HK_GIVE_SPELL])
		return SSadmin_verbs.dynamic_invoke_verb(usr, /datum/admin_verb/give_spell, src)

	if(href_list[VV_HK_MOB_PLAYER_PANEL])
		return SSadmin_verbs.dynamic_invoke_verb(usr, /datum/admin_verb/vuap_personal, src)

	if(href_list[VV_HK_GODMODE])
		if(!check_rights(R_REJUVINATE))
			return
		SSadmin_verbs.dynamic_invoke_verb(usr, /datum/admin_verb/cmd_admin_godmode, src)

	if(href_list[VV_HK_GIB])
		return SSadmin_verbs.dynamic_invoke_verb(usr, /datum/admin_verb/gib_them, src)

	if(href_list[VV_HK_LLM_BRAIN])
		if(!check_rights(R_EVENT))
			return

		var/datum/component/llm_npc/brain = GetComponent(/datum/component/llm_npc)
		if(brain)
			qdel(brain)
			log_and_message_admins("has removed the LLM brain from [key_name(src)]")
			return

		var/static/list/roles = list("By job on the ID", "Free", "Keeps to this area", "Bartender", "Bartender without the gun", "Scientist")
		var/role = tgui_input_list(usr, "What does this character do?", "LLM Brain", roles)
		if(!role || QDELETED(src))
			return
		if(role == "By job on the ID")
			role = llm_role_by_job()
			to_chat(usr, "Role by job: [role].", confidential = TRUE)
		var/static/list/default_personas = list(
			"Bartender" = "Бармен станционного бара: приветливый, любит поболтать и посоветовать напиток, бар бережёт.",
			"Bartender without the gun" = "Бармен станционного бара: приветливый, любит поболтать и посоветовать напиток, бар бережёт.",
			"Scientist" = "Учёный научного отдела: увлечённый исследованиями, охотно печатает нужное экипажу и объясняет, что делает.",
		)
		var/default_persona = default_personas[role] || ""
		var/persona = tgui_input_text(usr, "Who is this character? Job, personality, manner of speech.", "LLM Brain", default_persona, max_length = MAX_MESSAGE_LEN, multiline = TRUE)
		if(!persona || QDELETED(src))
			return
		if(role == "Bartender" && ishuman(src) && tgui_alert(usr, "Dress them as a bartender and give a shotgun?", "LLM Brain", list("Yes", "No")) == "Yes")
			var/mob/living/carbon/human/bartender = src
			bartender.equipOutfit(/datum/outfit/job/bartender)
			var/obj/item/gun/projectile/revolver/doublebarrel/shotgun = new(bartender.loc)
			if(!bartender.equip_to_slot_if_possible(shotgun, ITEM_SLOT_SUITSTORE, disable_warning = TRUE))
				bartender.put_in_hands(shotgun)
		if(role == "Scientist" && ishuman(src) && tgui_alert(usr, "Dress them as a scientist?", "LLM Brain", list("Yes", "No")) == "Yes")
			var/mob/living/carbon/human/scientist = src
			scientist.equipOutfit(/datum/outfit/job/scientist)
		var/added
		switch(role)
			if("Bartender")
				added = AddComponent(/datum/component/llm_npc/bartender, persona)
			if("Bartender without the gun")
				added = AddComponent(/datum/component/llm_npc/bartender, persona, FALSE)
			if("Scientist")
				added = AddComponent(/datum/component/llm_npc/scientist, persona)
			if("Keeps to this area")
				added = AddComponent(/datum/component/llm_npc, persona, get_area(src))
			else
				added = AddComponent(/datum/component/llm_npc, persona)
		if(!added)
			to_chat(usr, "This mob can't have an LLM brain.", confidential = TRUE)
			return
		log_and_message_admins("has given [key_name(src)] an LLM brain ([role]): [persona]")

	if(href_list[VV_HK_BUILDMODE])
		if(!check_rights(R_BUILDMODE))
			return
		togglebuildmode(src)

/mob/proc/llm_role_by_job()
	var/list/jobs = list(lowertext(mind?.assigned_role))
	if(ishuman(src))
		var/mob/living/carbon/human/human = src
		jobs += lowertext(human.get_assignment("", ""))
	var/static/list/job_roles = list(
		"bartender" = "Bartender",
		"бармен" = "Bartender",
		"scientist" = "Scientist",
		"research director" = "Scientist",
		"учен" = "Scientist",
		"учён" = "Scientist",
		"научный руководитель" = "Scientist",
	)
	for(var/job in jobs)
		if(!job)
			continue
		for(var/word in job_roles)
			if(findtext(job, word))
				return job_roles[word]
	for(var/obj/machinery/chem_dispenser/dispenser in range(7, src))
		if(dispenser.is_drink)
			return "Bartender without the gun"
	if(locate(/obj/machinery/computer/rdconsole) in range(7, src))
		return "Scientist"
	return "Free"

/mob/vv_auto_rename(new_name, list/ru_declensions)
	// Do not do parent's actions, as we *usually* do this differently.
	rename_character(real_name, new_name)
