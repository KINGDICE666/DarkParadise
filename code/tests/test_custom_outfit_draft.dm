/datum/unit_test/room_test/custom_outfit_draft/Run()
	var/mob/living/carbon/human/subject = allocate(/mob/living/carbon/human)
	var/obj/item/storage/backpack/bag = allocate(/obj/item/storage/backpack)
	subject.equip_to_slot(bag, ITEM_SLOT_BACK, TRUE)
	var/obj/item/pen/pen = allocate(/obj/item/pen, bag)
	var/obj/item/flashlight/light = allocate(/obj/item/flashlight)
	subject.equip_to_slot(light, ITEM_SLOT_HAND_RIGHT, TRUE)
	var/datum/custom_outfit/editor = allocate(/datum/custom_outfit, subject)

	TEST_ASSERT(editor.move_draft_item(CUSTOM_OUTFIT_CONTAINER_BACKPACK, CUSTOM_OUTFIT_SLOT_R_HAND, pen.type), "Dropping onto an occupied hand failed.")
	TEST_ASSERT_EQUAL(editor.edited_outfit.r_hand, pen.type, "The planned hand did not receive the item.")
	TEST_ASSERT_EQUAL(editor.edited_outfit.backpack_contents[light.type], 1, "The displaced object was not stored in the backpack.")
	TEST_ASSERT_EQUAL(pen.loc, bag, "Editing the draft moved a live item.")
	TEST_ASSERT(length(editor.draft_changes()) >= 2, "The review did not describe the swap.")

	TEST_ASSERT(editor.undo_draft(), "The draft could not be undone.")
	TEST_ASSERT_EQUAL(editor.edited_outfit.r_hand, light.type, "Undo did not restore the hand.")
	TEST_ASSERT_EQUAL(editor.edited_outfit.backpack_contents[pen.type], 1, "Undo did not restore the stored item.")
	TEST_ASSERT(!length(editor.inventory_moves), "Undo did not discard the queued move.")
	TEST_ASSERT(!length(editor.draft_changes()), "An undone move still appears in the review.")

	TEST_ASSERT(editor.move_draft_item(CUSTOM_OUTFIT_CONTAINER_BACKPACK, CUSTOM_OUTFIT_SLOT_R_HAND, pen.type), "Re-queuing the move failed.")
	editor.replay_inventory_moves(subject)
	editor.sync_existing_backpack(subject, editor.edited_outfit.backpack_contents)
	TEST_ASSERT_EQUAL(subject.r_hand, pen, "Applying the move did not retain the original pen.")
	TEST_ASSERT_EQUAL(light.loc, bag, "The displaced flashlight was recreated or lost.")

/datum/unit_test/room_test/custom_outfit_inventory_picker/Run()
	var/mob/living/carbon/human/subject = allocate(/mob/living/carbon/human)
	var/obj/item/storage/backpack/bag = allocate(/obj/item/storage/backpack)
	subject.equip_to_slot(bag, ITEM_SLOT_BACK, TRUE)
	var/obj/item/storage/belt/utility/belt = allocate(/obj/item/storage/belt/utility)
	subject.equip_to_slot(belt, ITEM_SLOT_BELT, TRUE)
	var/datum/custom_outfit/editor = allocate(/datum/custom_outfit, subject)

	var/list/results = editor.search_inventory_catalog("flashlight", 1, 45)
	TEST_ASSERT_EQUAL(results["request"], 45, "Catalog responses must match the request.")
	var/list/first_match = locate_catalog_item(results["items"], "/obj/item/flashlight")
	TEST_ASSERT_NOTNULL(first_match, "Searching by name did not find the flashlight.")
	TEST_ASSERT(first_match["icon"] && first_match["icon_state"], "The catalog did not supply the flashlight's preview.")
	var/list/first_page = editor.search_inventory_catalog("", 1, 46)
	var/list/second_page = editor.search_inventory_catalog("", 2, 47)
	var/list/first_page_items = first_page["items"]
	var/list/second_page_items = second_page["items"]
	var/list/second_item = second_page_items[1]
	TEST_ASSERT(first_page["has_more"] && !locate_catalog_item(first_page_items, second_item["path"]), "Catalog pages should show different items.")

	var/list/batch = list(
		list("path" = "/obj/item/flashlight", "count" = 2),
		list("path" = "/obj/item/storage/box/survival", "count" = 1),
	)
	TEST_ASSERT(editor.add_inventory_items(CUSTOM_OUTFIT_CONTAINER_BACKPACK, "[bag.type]", null, batch), "The picker did not add the selection to the backpack.")
	TEST_ASSERT_EQUAL(editor.edited_outfit.backpack_contents[/obj/item/flashlight], 2, "The staged flashlight count is wrong.")
	TEST_ASSERT(!length(bag.contents), "Staging items edited the live backpack.")
	TEST_ASSERT(editor.undo_draft(), "The whole selection could not be undone.")
	TEST_ASSERT(!length(editor.edited_outfit.backpack_contents), "Undo should remove both entries at once.")
	TEST_ASSERT(editor.add_inventory_items(CUSTOM_OUTFIT_CONTAINER_BACKPACK, "[bag.type]", null, batch), "The picker could not stage the selection again.")

	var/list/pen = list(list("path" = "/obj/item/pen", "count" = 1))
	TEST_ASSERT(editor.add_inventory_items(CUSTOM_OUTFIT_CONTAINER_BACKPACK, "[bag.type]", "/obj/item/storage/box/survival", pen), "The picker did not add to a nested box.")
	TEST_ASSERT_NOT(editor.add_inventory_items(CUSTOM_OUTFIT_CONTAINER_BACKPACK, "/obj/item/storage/backpack/invalid", null, pen), "The picker edited a stale destination.")
	var/list/invalid_batch = pen + list(list("path" = "/obj/item/flashlight", "count" = CUSTOM_OUTFIT_MAX_ITEM_COUNT))
	TEST_ASSERT_NOT(editor.add_inventory_items(CUSTOM_OUTFIT_CONTAINER_BACKPACK, "[bag.type]", null, invalid_batch), "The picker accepted an invalid count.")
	TEST_ASSERT_NULL(editor.edited_outfit.backpack_contents[/obj/item/pen], "Part of an invalid selection was staged.")

	var/list/tools = list(list("path" = "/obj/item/screwdriver", "count" = 1), list("path" = "/obj/item/wrench", "count" = 1))
	TEST_ASSERT(editor.add_inventory_items(CUSTOM_OUTFIT_CONTAINER_BELT, "[belt.type]", null, tools), "The picker did not stage tools in the belt.")
	editor.sync_existing_backpack(subject, editor.edited_outfit.backpack_contents)
	editor.sync_belt_contents(subject, editor.belt_contents)
	var/obj/item/storage/box/survival/box = locate() in bag
	TEST_ASSERT_NOTNULL(box, "Applying the selection did not place the box in the backpack.")
	TEST_ASSERT(locate(/obj/item/pen) in box, "Applying the selection did not put the pen in the box.")
	TEST_ASSERT(locate(/obj/item/screwdriver) in belt, "Applying the selection did not put the screwdriver in the belt.")

/datum/unit_test/room_test/custom_outfit_inventory_picker/proc/locate_catalog_item(list/items, path)
	for(var/list/item as anything in items)
		if(item["path"] == path)
			return item
