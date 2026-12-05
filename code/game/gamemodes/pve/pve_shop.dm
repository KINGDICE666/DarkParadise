#define PVE_CORE_REPAIR_AMOUNT 300
#define PVE_CORE_REINFORCE_AMOUNT 250
#define PVE_CORE_SHIELD_DURATION (20 SECONDS)
#define PVE_TOUGHNESS_HEALTH 15
#define PVE_RESILIENCE_MOD 0.9

/datum/pve_product
	abstract_type = /datum/pve_product
	var/title
	var/description
	var/price = 0
	var/category
	var/obj/item/item_path
	var/amount = 1
	var/class_only
	var/limit = 0
	var/sold = 0
	var/once_per_wave = FALSE
	var/last_wave_bought = -1

/datum/pve_product/proc/get_price(datum/pve_class/buyer_class)
	return round(price * (buyer_class ? buyer_class.get_price_multiplier(category) : 1))

/datum/pve_product/proc/get_error(datum/game_mode/pve/mode, datum/pve_account/account)
	if(class_only && account.class_id != class_only)
		return "только для другого класса"
	if(limit && sold >= limit)
		return "распродано"
	if(once_per_wave && last_wave_bought == mode.wave)
		return "уже куплено в эту волну"
	return null

/datum/pve_product/proc/deliver(mob/living/user, datum/game_mode/pve/mode)
	for(var/i in 1 to amount)
		var/obj/item/item = new item_path(get_turf(user))
		user.put_in_hands(item)
	return TRUE

/datum/pve_product/proc/ui_entry()
	var/atom/preview = item_path
	if(ispath(item_path, /obj/item/pve_deployable))
		var/obj/item/pve_deployable/kit = item_path
		preview = initial(kit.deploy_type)
	return list(
		"id" = "[type]",
		"title" = title,
		"description" = description,
		"price" = price,
		"category" = category,
		"class_only" = class_only,
		"limit" = limit,
		"max_level" = 0,
		"icon" = preview ? initial(preview.icon) : null,
		"icon_state" = preview ? initial(preview.icon_state) : null,
	)

/datum/pve_product/weapon
	abstract_type = /datum/pve_product/weapon
	category = PVE_CATEGORY_WEAPONS

/datum/pve_product/weapon/spear
	title = "Копьё"
	description = "Дешёвое двуручное копьё. Достаёт тварь, пока она не дотянулась до вас."
	price = 80
	item_path = /obj/item/twohanded/spear

/datum/pve_product/weapon/pistol
	title = "Пистолет 10 мм"
	description = "Надёжный пистолет на 8 патронов. Запасные магазины — в боеприпасах."
	price = 150
	item_path = /obj/item/gun/projectile/automatic/pistol

/datum/pve_product/weapon/mosin
	title = "Винтовка Мосина"
	description = "Мощный выстрел, ручная перезарядка. Заряжается обоймами по 5 патронов."
	price = 220
	item_path = /obj/item/gun/projectile/shotgun/boltaction

/datum/pve_product/weapon/doublebarrel
	title = "Двустволка"
	description = "Два ствола картечи сразу. Перезаряжается зарядником картечи."
	price = 200
	item_path = /obj/item/gun/projectile/revolver/doublebarrel

/datum/pve_product/weapon/mateba
	title = "Револьвер .357"
	description = "Тяжёлый шестизарядный револьвер. Каждый выстрел валит мелочь."
	price = 380
	item_path = /obj/item/gun/projectile/revolver/mateba

/datum/pve_product/weapon/uzi
	title = "Мини-Узи"
	description = "Лёгкий скорострельный пистолет-пулемёт."
	price = 450
	item_path = /obj/item/gun/projectile/automatic/smg/mini_uzi

/datum/pve_product/weapon/energy_gun
	title = "Энергетический карабин"
	description = "Лазер без патронов в компактном корпусе. Заряжайте в оружейной."
	price = 520
	item_path = /obj/item/gun/energy/gun

/datum/pve_product/weapon/shotgun
	title = "Помповый дробовик"
	description = "Картечь в упор разрывает призраков и мелочь. Заряжен."
	price = 300
	item_path = /obj/item/gun/projectile/shotgun/riot/buckshot

/datum/pve_product/weapon/laser
	title = "Лазерная винтовка"
	description = "Не нужны патроны — заряжайте в оружейной. Плавит каменных големов."
	price = 420
	item_path = /obj/item/gun/energy/laser

/datum/pve_product/weapon/fireaxe
	title = "Пожарный топор"
	description = "Двуручный топор. Страшен в ближнем бою."
	price = 250
	item_path = /obj/item/twohanded/fireaxe

/datum/pve_product/weapon/claymore
	title = "Клеймор"
	description = "Тяжёлый меч. Можно держать вместе со щитом."
	price = 400
	item_path = /obj/item/melee/claymore

/datum/pve_product/weapon/smg
	title = "Пистолет-пулемёт WT-550"
	description = "Скорострельный пистолет-пулемёт на 20 патронов."
	price = 550
	item_path = /obj/item/gun/projectile/automatic/smg/wt550

/datum/pve_product/weapon/c20r
	title = "Пистолет-пулемёт C-20r"
	description = "Надёжный автомат калибра .45 на 20 патронов."
	price = 800
	item_path = /obj/item/gun/projectile/automatic/smg/c20r

/datum/pve_product/weapon/tommygun
	title = "Пистолет-пулемёт Томпсона"
	description = "Барабанный магазин на 50 патронов — поливает толпу свинцом."
	price = 950
	item_path = /obj/item/gun/projectile/automatic/tommygun

/datum/pve_product/weapon/ak814
	title = "Автомат АГ-814"
	description = "Штурмовая винтовка: мощная, точная, надёжная."
	price = 1000
	item_path = /obj/item/gun/projectile/automatic/ak814

/datum/pve_product/weapon/bulldog
	title = "Дробовик «Бульдог»"
	description = "Автоматический дробовик с магазинным питанием."
	price = 1250
	item_path = /obj/item/gun/projectile/automatic/shotgun/bulldog

/datum/pve_product/weapon/xray
	title = "Рентгеновский лазер"
	description = "Луч проходит сквозь стены и баррикады. Плавит големов."
	price = 1600
	item_path = /obj/item/gun/energy/xray

/datum/pve_product/weapon/antique_laser
	title = "Антикварный лазер"
	description = "Реликвия, которая сама восстанавливает заряд. Всего один экземпляр."
	price = 2400
	limit = 1
	item_path = /obj/item/gun/energy/laser/captain

/datum/pve_product/weapon/combat_shotgun
	title = "Боевой дробовик"
	description = "Полуавтоматический дробовик с картечью. Сносит толпу."
	price = 900
	item_path = /obj/item/gun/projectile/shotgun/automatic/combat

/datum/pve_product/weapon/laser_cannon
	title = "Лазерная пушка"
	description = "Медленный, но сокрушительный лазер. Заряжайте в оружейной."
	price = 1100
	item_path = /obj/item/gun/energy/lasercannon

/datum/pve_product/weapon/pulse
	title = "Импульсный карабин"
	description = "Вершина огневой мощи. Для последних волн."
	price = 2800
	item_path = /obj/item/gun/energy/pulse/carbine

/datum/pve_product/weapon/m90
	title = "Карабин М-90"
	description = "Автоматический карабин штурмовика."
	price = 1200
	item_path = /obj/item/gun/projectile/automatic/m90
	class_only = PVE_CLASS_ASSAULT

/datum/pve_product/weapon/saw
	title = "Пулемёт L6 SAW"
	description = "Пулемёт на 50 патронов. Держит проход в одиночку."
	price = 2200
	item_path = /obj/item/gun/projectile/automatic/l6_saw
	class_only = PVE_CLASS_ASSAULT

/datum/pve_product/weapon/sniper
	title = "Снайперская винтовка"
	description = "Пробивает любую тварь насквозь. Оружие стрелка."
	price = 1300
	item_path = /obj/item/gun/projectile/automatic/sniper_rifle
	class_only = PVE_CLASS_MARKSMAN

/datum/pve_product/weapon/flamethrower
	title = "Огнемёт"
	description = "Выжигает проход перед защитником. Поджигает тварей, своих не задевает."
	price = 700
	item_path = /obj/item/flamethrower/full/tank/pve
	class_only = PVE_CLASS_GUARDIAN

/datum/pve_product/weapon/chainsaw
	title = "Бензопила"
	description = "Рёв мотора и куски тварей во все стороны."
	price = 650
	item_path = /obj/item/twohanded/chainsaw
	class_only = PVE_CLASS_GUARDIAN

/datum/pve_product/weapon/energy_saber
	title = "Энергетический меч"
	description = "Режет всё и отражает часть снарядов."
	price = 1000
	item_path = /obj/item/melee/energy/sword/saber
	class_only = PVE_CLASS_GUARDIAN

/datum/pve_product/attachment
	abstract_type = /datum/pve_product/attachment
	category = PVE_CATEGORY_ATTACHMENTS

/datum/pve_product/attachment/collimator
	title = "Коллиматор"
	description = "Прицел на планку винтовки, дробовика или снайперки. Точнее стрельба."
	price = 120
	item_path = /obj/item/gun_module/rail/scope/collimator

/datum/pve_product/attachment/collimator_pistol
	title = "Пистолетный коллиматор"
	description = "Коллиматор на планку пистолета или пистолета-пулемёта."
	price = 80
	item_path = /obj/item/gun_module/rail/scope/collimator/pistol

/datum/pve_product/attachment/scope_x4
	title = "Прицел ×4"
	description = "Оптика на планку винтовки, дробовика или снайперки. Позволяет смотреть далеко вперёд."
	price = 200
	item_path = /obj/item/gun_module/rail/scope/x4

/datum/pve_product/attachment/scope_x8
	title = "Прицел ×8"
	description = "Мощная оптика для винтовок и снайперок."
	price = 320
	item_path = /obj/item/gun_module/rail/scope/x8

/datum/pve_product/attachment/compensator
	title = "Компенсатор"
	description = "Дульный тормоз для пистолетов и винтовок: меньше отдачи."
	price = 150
	item_path = /obj/item/gun_module/muzzle/compensator

/datum/pve_product/attachment/flashlight
	title = "Подствольный фонарь"
	description = "Фонарь под ствол винтовки или дробовика. Ночью руки свободны для стрельбы."
	price = 60
	item_path = /obj/item/gun_module/under/flashlight/rifle

/datum/pve_product/attachment/laser_sight
	title = "Лазерный прицел"
	description = "Подствольный лазер: выше точность и меньше разброс."
	price = 150
	item_path = /obj/item/gun_module/under/laser/point

/datum/pve_product/attachment/grenade_launcher
	title = "Подствольный гранатомёт"
	description = "40-мм гранатомёт под ствол винтовки. Заряжается полевыми гранатами."
	price = 450
	item_path = /obj/item/gun_module/under/gun/grenade_launcher

/datum/pve_product/attachment/underbarrel_shotgun
	title = "Подствольный дробовик"
	description = "Дробовик на 3+1 патрона под ствол винтовки или дробовика. Заряжается картечью."
	price = 260
	item_path = /obj/item/gun_module/under/gun/shotgun

/datum/pve_product/attachment/bayonet
	title = "Штык"
	description = "Клинок на ствол винтовки — на случай, если твари подошли вплотную."
	price = 60
	item_path = /obj/item/gun_module/under/bayonet

/datum/pve_product/ammo
	abstract_type = /datum/pve_product/ammo
	category = PVE_CATEGORY_AMMO

/datum/pve_product/ammo/pistol
	title = "Магазин 10 мм"
	description = "Для пистолета 10 мм."
	price = 40
	item_path = /obj/item/ammo_box/magazine/m10mm

/datum/pve_product/ammo/rifle
	title = "Обойма 7,62 мм"
	description = "Пять патронов для винтовки Мосина."
	price = 35
	item_path = /obj/item/ammo_box/speedloader/a762

/datum/pve_product/ammo/buckshot
	title = "Зарядник картечи"
	description = "Быстрое заряжание дробовика картечью."
	price = 50
	item_path = /obj/item/ammo_box/speedloader/shotgun/buck

/datum/pve_product/ammo/slug
	title = "Зарядник пуль 12 калибра"
	description = "Тяжёлые пули для дробовика: бьют дальше и точнее картечи."
	price = 60
	item_path = /obj/item/ammo_box/speedloader/shotgun/slug

/datum/pve_product/ammo/revolver
	title = "Зарядник .357"
	description = "Шесть патронов для револьвера."
	price = 60
	item_path = /obj/item/ammo_box/speedloader/a357

/datum/pve_product/ammo/uzi
	title = "Магазин Мини-Узи"
	description = "Для Мини-Узи."
	price = 60
	item_path = /obj/item/ammo_box/magazine/uzim9mm

/datum/pve_product/ammo/c20r
	title = "Магазин .45"
	description = "Для C-20r."
	price = 90
	item_path = /obj/item/ammo_box/magazine/smgm45

/datum/pve_product/ammo/tommygun
	title = "Барабан Томпсона"
	description = "50 патронов для пистолета-пулемёта Томпсона."
	price = 150
	item_path = /obj/item/ammo_box/magazine/tommygunm45

/datum/pve_product/ammo/ak814
	title = "Магазин 5,45 мм"
	description = "Для автомата АГ-814."
	price = 110
	item_path = /obj/item/ammo_box/magazine/ak814

/datum/pve_product/ammo/bulldog
	title = "Магазин «Бульдога»"
	description = "Картечь для дробовика «Бульдог»."
	price = 140
	item_path = /obj/item/ammo_box/magazine/m12g

/datum/pve_product/ammo/smg
	title = "Магазин WT-550"
	description = "20 патронов для пистолета-пулемёта."
	price = 70
	item_path = /obj/item/ammo_box/magazine/wt550m9

/datum/pve_product/ammo/m90
	title = "Магазин 5,56 мм"
	description = "Для карабина М-90."
	price = 110
	item_path = /obj/item/ammo_box/magazine/m556
	class_only = PVE_CLASS_ASSAULT

/datum/pve_product/ammo/saw
	title = "Короб для L6 SAW"
	description = "50 патронов для пулемёта."
	price = 280
	item_path = /obj/item/ammo_box/magazine/l6saw
	class_only = PVE_CLASS_ASSAULT

/datum/pve_product/ammo/smartgun
	title = "Лента смартгана"
	description = "Сто патронов с системой «свой-чужой»."
	price = 200
	item_path = /obj/item/ammo_box/magazine/l6saw/pve_smartgun
	class_only = PVE_CLASS_SMARTGUNNER

/datum/pve_product/ammo/sniper
	title = "Магазин снайперских патронов"
	description = "Для снайперской винтовки."
	price = 150
	item_path = /obj/item/ammo_box/magazine/sniper_rounds
	class_only = PVE_CLASS_MARKSMAN

/datum/pve_product/ammo/flamer_fuel
	title = "Баллон плазмы"
	description = "Заправка для огнемёта. Пустой баллон снимается Alt-кликом."
	price = 120
	item_path = /obj/item/tank/internals/plasma/full
	class_only = PVE_CLASS_GUARDIAN

/datum/pve_product/ammo/field_grenade
	title = "Полевые 40-мм гранаты"
	description = "Четыре выстрела для подствольного гранатомёта. Рвут тварей, не разрушая укреплений."
	price = 160
	item_path = /obj/item/ammo_box/a40mm/pve

/datum/pve_product/ammo/frag
	title = "Осколочная граната"
	description = "Разносит толпу. И союзников рядом с ней."
	price = 120
	item_path = /obj/item/grenade/frag

/datum/pve_product/ammo/incendiary
	title = "Зажигательная граната"
	description = "Заливает пятачок огнём. Хороша против поросли и узлов гнезда."
	price = 140
	item_path = /obj/item/grenade/chem_grenade/incendiary

/datum/pve_product/armor
	abstract_type = /datum/pve_product/armor
	category = PVE_CATEGORY_ARMOR

/datum/pve_product/armor/vest
	title = "Бронежилет"
	description = "Базовая защита корпуса."
	price = 120
	item_path = /obj/item/clothing/suit/armor/vest

/datum/pve_product/armor/helmet
	title = "Шлем"
	description = "Базовая защита головы."
	price = 80
	item_path = /obj/item/clothing/head/helmet

/datum/pve_product/armor/riot
	title = "Антибунтовая броня"
	description = "Отличная защита от когтей и клыков."
	price = 300
	item_path = /obj/item/clothing/suit/armor/riot

/datum/pve_product/armor/riot_helmet
	title = "Антибунтовой шлем"
	description = "Отличная защита головы в ближнем бою."
	price = 150
	item_path = /obj/item/clothing/head/helmet/riot

/datum/pve_product/armor/bulletproof
	title = "Пуленепробиваемый жилет"
	description = "Толстые пластины держат удары лучше обычного бронежилета."
	price = 220
	item_path = /obj/item/clothing/suit/armor/bulletproof

/datum/pve_product/armor/ablative
	title = "Аблятивная броня"
	description = "Защищает от кровавых снарядов вестника и пожирателя."
	price = 380
	item_path = /obj/item/clothing/suit/armor/laserproof

/datum/pve_product/armor/gas_mask
	title = "Противогаз"
	description = "Защищает от ядовитого тумана гнезда."
	price = 60
	item_path = /obj/item/clothing/mask/gas

/datum/pve_product/armor/webbing
	title = "Разгрузочный пояс"
	description = "Вмещает магазины, гранаты и аптечки."
	price = 90
	item_path = /obj/item/storage/belt/military

/datum/pve_product/armor/duffel
	title = "Вещмешок"
	description = "Вместительнее обычного рюкзака."
	price = 70
	item_path = /obj/item/storage/backpack/duffel

/datum/pve_product/armor/heavy
	title = "Тяжёлая броня"
	description = "Максимальная защита ценой подвижности."
	price = 750
	item_path = /obj/item/clothing/suit/armor/heavy

/datum/pve_product/armor/gloves
	title = "Боевые перчатки"
	description = "Защищают руки."
	price = 60
	item_path = /obj/item/clothing/gloves/combat

/datum/pve_product/armor/flashlight
	title = "Тактический фонарь"
	description = "Пригодится, когда туман приносит ночь."
	price = 40
	item_path = /obj/item/flashlight/seclite

/datum/pve_product/armor/motion_detector
	title = "Детектор движения"
	description = "Отмечает тварей, которые двигаются в семи шагах от вас. Писк подскажет, что кто-то рядом."
	price = 150
	item_path = /obj/item/pve_motion_detector

/datum/pve_product/armor/night_vision
	title = "Прибор ночного видения"
	description = "Видеть в темноте без фонаря."
	price = 350
	item_path = /obj/item/clothing/glasses/night

/datum/pve_product/armor/thermal
	title = "Тепловизор"
	description = "Видеть тварей сквозь стены и туман."
	price = 600
	item_path = /obj/item/clothing/glasses/thermal
	class_only = PVE_CLASS_MARKSMAN

/datum/pve_product/medicine
	abstract_type = /datum/pve_product/medicine
	category = PVE_CATEGORY_MEDICINE

/datum/pve_product/medicine/bruise_pack
	title = "Бинты"
	description = "Останавливают кровь и лечат ушибы."
	price = 25
	item_path = /obj/item/stack/medical/bruise_pack

/datum/pve_product/medicine/ointment
	title = "Мазь от ожогов"
	description = "Лечит ожоги от кислоты и снарядов."
	price = 25
	item_path = /obj/item/stack/medical/ointment

/datum/pve_product/medicine/splint
	title = "Шина"
	description = "Для переломов."
	price = 20
	item_path = /obj/item/stack/medical/splint

/datum/pve_product/medicine/advanced_bruise_pack
	title = "Продвинутый набор от травм"
	description = "Быстро лечит тяжёлые раны."
	price = 70
	item_path = /obj/item/stack/medical/bruise_pack/advanced

/datum/pve_product/medicine/advanced_ointment
	title = "Продвинутый набор от ожогов"
	description = "Быстро лечит тяжёлые ожоги."
	price = 70
	item_path = /obj/item/stack/medical/ointment/advanced

/datum/pve_product/medicine/styptic
	title = "Кровоостанавливающий пластырь"
	description = "Быстро лечит ушибы и порезы."
	price = 25
	item_path = /obj/item/reagent_containers/food/pill/patch/styptic

/datum/pve_product/medicine/silver_sulf
	title = "Пластырь от ожогов"
	description = "Быстро лечит ожоги."
	price = 25
	item_path = /obj/item/reagent_containers/food/pill/patch/silver_sulf

/datum/pve_product/medicine/charcoal
	title = "Автоинъектор угля"
	description = "Выводит яд гнезда и кислоту плевунов."
	price = 40
	item_path = /obj/item/reagent_containers/hypospray/autoinjector/charcoal

/datum/pve_product/medicine/blood
	title = "Пакет крови O−"
	description = "Подходит всем. Возвращает потерянную кровь через капельницу."
	price = 50
	item_path = /obj/item/reagent_containers/iv_bag/blood/OMinus

/datum/pve_product/medicine/roller
	title = "Каталка"
	description = "Быстро вывезти раненого с поля боя."
	price = 40
	item_path = /obj/item/roller

/datum/pve_product/medicine/epinephrine
	title = "Автоинъектор адреналина"
	description = "Стабилизирует умирающего товарища."
	price = 40
	item_path = /obj/item/reagent_containers/hypospray/autoinjector

/datum/pve_product/medicine/firstaid
	title = "Аптечка"
	description = "Стандартный набор первой помощи."
	price = 150
	item_path = /obj/item/storage/firstaid/regular

/datum/pve_product/medicine/advanced_firstaid
	title = "Продвинутая аптечка"
	description = "Набор для серьёзных ранений."
	price = 300
	item_path = /obj/item/storage/firstaid/adv

/datum/pve_product/medicine/brute_kit
	title = "Аптечка от травм"
	description = "Всё, чтобы залатать следы когтей и клыков."
	price = 160
	item_path = /obj/item/storage/firstaid/brute

/datum/pve_product/medicine/burn_kit
	title = "Аптечка от ожогов"
	description = "Против кислоты и кровавых снарядов."
	price = 160
	item_path = /obj/item/storage/firstaid/fire

/datum/pve_product/medicine/toxin_kit
	title = "Аптечка от токсинов"
	description = "Для тех, кто надышался туманом гнезда."
	price = 110
	item_path = /obj/item/storage/firstaid/toxin

/datum/pve_product/medicine/surgery_kit
	title = "Хирургический набор"
	description = "Скальпель, пила, зажимы — всё для операции на поле боя."
	price = 200
	item_path = /obj/item/storage/firstaid/surgery

/datum/pve_product/medicine/defibrillator
	title = "Дефибриллятор"
	description = "Возвращает павших в строй. Носится на спине."
	price = 550
	item_path = /obj/item/defibrillator/loaded

/datum/pve_product/medicine/survival
	title = "Медипен выживания"
	description = "Мощная смесь, поднимающая на ноги почти из любого состояния."
	price = 200
	item_path = /obj/item/reagent_containers/hypospray/autoinjector/survival

/datum/pve_product/medicine/stimpack
	title = "Стимпак"
	description = "Ненадолго ускоряет и придаёт сил."
	price = 150
	item_path = /obj/item/reagent_containers/hypospray/autoinjector/stimpack

/datum/pve_product/medicine/health_hud
	title = "Медицинский HUD"
	description = "Показывает здоровье союзников."
	price = 80
	item_path = /obj/item/clothing/glasses/hud/health

/datum/pve_product/medicine/parasiticide
	title = "Паразитоцид"
	description = "Убивает эмбрион улья в теле заражённого. Без него остаётся только операция на груди."
	price = 180
	item_path = /obj/item/pve_parasiticide

/datum/pve_product/medicine/compact_defibrillator
	title = "Компактный дефибриллятор"
	description = "Возвращает павших прямо в бою."
	price = 450
	item_path = /obj/item/defibrillator/compact/loaded
	class_only = PVE_CLASS_MEDIC

/datum/pve_product/medicine/medbeam
	title = "Медицинский лучемёт"
	description = "Непрерывно лечит союзника на расстоянии."
	price = 1500
	item_path = /obj/item/gun/medbeam
	class_only = PVE_CLASS_MEDIC

/datum/pve_product/medicine/omnizine_hypo
	title = "Гипоспрей с омнизином"
	description = "Сто единиц лекарства от всего. Мечта полевого медика."
	price = 900
	item_path = /obj/item/reagent_containers/hypospray/CMO
	class_only = PVE_CLASS_MEDIC

/datum/pve_product/medicine/handheld_defibrillator
	title = "Ручной дефибриллятор"
	description = "Жёлтый карманный дефибриллятор. Вытаскивает из критического состояния и запускает остановившееся сердце."
	price = 250
	item_path = /obj/item/handheld_defibrillator

/datum/pve_product/medicine/advanced_handheld_defibrillator
	title = "Продвинутый ручной дефибриллятор"
	description = "Три заряда подряд и никаких осечек."
	price = 600
	item_path = /obj/item/handheld_defibrillator/advanced
	class_only = PVE_CLASS_MEDIC

/datum/pve_product/medicine/charcoal_pills
	title = "Баночка угля"
	description = "Таблетки активированного угля против яда гнезда и любой отравы."
	price = 90
	item_path = /obj/item/storage/pill_bottle/charcoal

/datum/pve_product/medicine/salbutamol
	title = "Автоинъектор сальбутамола"
	description = "Снимает удушье."
	price = 40
	item_path = /obj/item/reagent_containers/hypospray/autoinjector/salbutamol

/datum/pve_product/medicine/traneksam
	title = "Автоинъектор транексама"
	description = "Останавливает кровотечения, в том числе внутренние."
	price = 40
	item_path = /obj/item/reagent_containers/hypospray/autoinjector/traneksam

/datum/pve_product/medicine/sanguinius
	title = "Автоинъектор сангвиния"
	description = "Быстро восполняет потерянную кровь."
	price = 60
	item_path = /obj/item/reagent_containers/hypospray/autoinjector/sanguinius

/datum/pve_product/medicine/mannitol
	title = "Таблетка маннитола"
	description = "Восстанавливает повреждённый мозг."
	price = 30
	item_path = /obj/item/reagent_containers/food/pill/mannitol

/datum/pve_product/medicine/nanocalcium
	title = "Автоинъектор нанокальция"
	description = "Сращивает кости и лечит внутренние повреждения. Побочные эффекты прилагаются."
	price = 250
	item_path = /obj/item/reagent_containers/hypospray/autoinjector/nanocalcium

/datum/pve_product/medicine/brute_mender
	title = "Авто-мендер от травм"
	description = "Двести единиц кровоостанавливающего порошка в удобном распылителе."
	price = 300
	item_path = /obj/item/reagent_containers/applicator/brute

/datum/pve_product/medicine/burn_mender
	title = "Авто-мендер от ожогов"
	description = "Двести единиц сульфадиазина серебра в удобном распылителе."
	price = 300
	item_path = /obj/item/reagent_containers/applicator/burn

/datum/pve_product/medicine/synthflesh
	title = "Стакан синт-плоти"
	description = "Сто единиц синт-плоти для заправки автодока."
	price = 120
	item_path = /obj/item/reagent_containers/cup/beaker/large/pve_synthflesh

/datum/pve_product/structure
	abstract_type = /datum/pve_product/structure
	category = PVE_CATEGORY_STRUCTURES

/datum/pve_product/structure/barricade
	title = "Деревянная баррикада"
	description = "Укрытие, через которое можно стрелять. Пятью досками превращается в стену."
	price = 50
	item_path = /obj/item/pve_deployable/barricade

/datum/pve_product/structure/sandbags
	title = "Мешки с песком"
	description = "Прочное укрытие, держит удар громилы."
	price = 90
	item_path = /obj/item/pve_deployable/sandbags

/datum/pve_product/structure/barrier
	title = "Барьерная граната"
	description = "Разворачивает металлические барьеры."
	price = 150
	item_path = /obj/item/grenade/barrier

/datum/pve_product/structure/mine
	title = "Мина тумана"
	description = "Взрывается под тварями, не трогая своих."
	price = 60
	item_path = /obj/item/pve_deployable/mine

/datum/pve_product/structure/spikes
	title = "Колья"
	description = "Ранят каждую тварь, что по ним пройдёт. Мышей не замечают."
	price = 70
	item_path = /obj/item/pve_deployable/spikes

/datum/pve_product/structure/lamp
	title = "Прожектор"
	description = "Освещает поле боя ночью."
	price = 60
	item_path = /obj/item/pve_deployable/lamp

/datum/pve_product/structure/flare
	title = "Сигнальный факел"
	description = "Дешёвый свет, который можно бросить вперёд."
	price = 15
	item_path = /obj/item/flashlight/flare

/datum/pve_product/structure/med_station
	title = "Полевая медстанция"
	description = "Лечит всех союзников рядом."
	price = 450
	item_path = /obj/item/pve_deployable/med_station

/datum/pve_product/structure/metal
	title = "Сталь, 50 листов"
	description = "Для стен, решёток и всего, что придумает инженер."
	price = 120
	item_path = /obj/item/stack/sheet/metal/fifty

/datum/pve_product/structure/wood
	title = "Доски, 50 штук"
	description = "Укрепляют баррикады до деревянных стен."
	price = 80
	item_path = /obj/item/stack/sheet/wood/fifty

/datum/pve_product/structure/glass
	title = "Стекло, 50 листов"
	description = "Для окон и всего, что придумает инженер."
	price = 60
	item_path = /obj/item/stack/sheet/glass/fifty

/datum/pve_product/structure/plasteel
	title = "Пласталь, 15 листов"
	description = "Для укреплённых стен, которые не по зубам даже громилам."
	price = 300
	item_path = /obj/item/stack/sheet/plasteel/fifteen

/datum/pve_product/structure/welder
	title = "Большой сварочный аппарат"
	description = "Чинит Маяк, турели и металлические барьеры."
	price = 60
	item_path = /obj/item/weldingtool/largetank

/datum/pve_product/structure/mortar
	title = "Полевой миномёт"
	description = "Миномёт M402: стреляет на 25–75 шагов. Свяжите с ним бинокль-дальномер и отметьте цель, затем заряжайте снаряды."
	price = 900
	item_path = /obj/item/mortar_kit
	class_only = PVE_CLASS_ENGINEER

/datum/pve_product/structure/rangefinder
	title = "Бинокль-дальномер"
	description = "Измеряет координаты цели и наводит связанный с ним миномёт."
	price = 100
	item_path = /obj/item/binoculars/range

/datum/pve_product/structure/mortar_shell
	title = "Полевой снаряд"
	description = "Рвёт тварей в радиусе двух шагов, не разрушая укреплений."
	price = 70
	item_path = /obj/item/mortar_shell/pve

/datum/pve_product/structure/incendiary_shell
	title = "Зажигательный снаряд"
	description = "Заливает огнём круг радиусом в пять шагов."
	price = 110
	item_path = /obj/item/mortar_shell/incendiary

/datum/pve_product/structure/flare_shell
	title = "Осветительный снаряд"
	description = "Подвешивает над целью яркую ракету. Спасает в ночную волну."
	price = 40
	item_path = /obj/item/mortar_shell/flare

/datum/pve_product/structure/turret
	title = "Турель"
	description = "Автономная турель. Её убийства приносят кредиты владельцу."
	price = 500
	item_path = /obj/item/pve_deployable/turret
	class_only = PVE_CLASS_ENGINEER

/datum/pve_product/structure/heavy_turret
	title = "Тяжёлая турель"
	description = "Вдвое прочнее и бьёт сильнее обычной."
	price = 1100
	item_path = /obj/item/pve_deployable/turret/heavy
	class_only = PVE_CLASS_ENGINEER

/datum/pve_product/structure/tesla
	title = "Тесла-катушка"
	description = "Бьёт молнией ближайшую тварь в радиусе шести шагов. Не боится призраков."
	price = 800
	item_path = /obj/item/pve_deployable/tesla
	class_only = PVE_CLASS_ENGINEER

/datum/pve_product/support
	abstract_type = /datum/pve_product/support
	category = PVE_CATEGORY_SUPPORT

/datum/pve_product/support/core_repair
	title = "Ремонт Маяка"
	description = "Восстанавливает Маяку 300 единиц целостности."
	price = 300

/datum/pve_product/support/core_repair/deliver(mob/living/user, datum/game_mode/pve/mode)
	if(!mode.core || mode.core.obj_integrity >= mode.core.max_integrity)
		return FALSE
	mode.core.repair_damage(PVE_CORE_REPAIR_AMOUNT)
	mode.broadcast(span_notice("[user.real_name] оплачивает ремонт Маяка."))
	return TRUE

/datum/pve_product/support/core_reinforce
	title = "Укрепление Маяка"
	description = "Увеличивает прочность Маяка на 250 навсегда."
	price = 700
	limit = 4

/datum/pve_product/support/core_reinforce/deliver(mob/living/user, datum/game_mode/pve/mode)
	if(!mode.core)
		return FALSE
	mode.core.modify_max_integrity(mode.core.max_integrity + PVE_CORE_REINFORCE_AMOUNT)
	mode.core.repair_damage(PVE_CORE_REINFORCE_AMOUNT)
	mode.broadcast(span_notice("[user.real_name] укрепляет Маяк."))
	return TRUE

/datum/pve_product/support/air_strike
	title = "Заход штурмовика"
	description = "Один заход штурмовика для всей команды. Наводится лазерным целеуказателем: бьёт полосой в семь шагов, своих тоже задевает. Раз в волну."
	price = 700
	once_per_wave = TRUE

/datum/pve_product/support/air_strike/deliver(mob/living/user, datum/game_mode/pve/mode)
	mode.cas_charges++
	mode.broadcast(span_boldnotice("[user.real_name] заказывает заход штурмовика. Заходов в запасе: [mode.cas_charges]. Нужен лазерный целеуказатель."))
	return TRUE

/datum/pve_product/support/designator
	title = "Лазерный целеуказатель"
	description = "Наводит заходы штурмовика и даёт координаты для миномёта. У командира отряда есть с самого начала."
	price = 200
	item_path = /obj/item/binoculars/range/pve_designator

/datum/pve_product/support/supply_drop
	title = "Сброс снабжения"
	description = "Капсула с припасами упадёт где-то на поле. Успейте забрать."
	price = 350

/datum/pve_product/support/supply_drop/deliver(mob/living/user, datum/game_mode/pve/mode)
	return mode.launch_supply_drop()

/datum/pve_product/support/rally
	title = "Сбор павших"
	description = "Немедленно возвращает в строй всех погибших. Раз в волну."
	price = 800
	once_per_wave = TRUE

/datum/pve_product/support/rally/deliver(mob/living/user, datum/game_mode/pve/mode)
	if(!mode.respawn_dead())
		return FALSE
	mode.broadcast(span_boldannounceic("[user.real_name] возвращает павших в строй!"), 'sound/misc/notice2.ogg')
	return TRUE

/datum/pve_product/support/core_pulse
	title = "Пульс Маяка"
	description = "Маяк бьёт молниями тварей вокруг себя. Каждый уровень — сильнее и дальше."
	price = 900
	limit = 3

/datum/pve_product/support/core_pulse/deliver(mob/living/user, datum/game_mode/pve/mode)
	if(!mode.core)
		return FALSE
	mode.core.upgrade_pulse()
	mode.broadcast(span_notice("[user.real_name] усиливает пульс Маяка до уровня [mode.core.pulse_level]."))
	return TRUE

/datum/pve_product/support/core_shield
	title = "Щит Маяка"
	description = "На 20 секунд делает Маяк неуязвимым. Раз в волну."
	price = 450
	once_per_wave = TRUE

/datum/pve_product/support/core_shield/get_error(datum/game_mode/pve/mode, datum/pve_account/account)
	if(!mode.wave_active)
		return "волна ещё не началась"
	return ..()

/datum/pve_product/support/core_shield/deliver(mob/living/user, datum/game_mode/pve/mode)
	if(!mode.core)
		return FALSE
	mode.core.raise_shield(PVE_CORE_SHIELD_DURATION)
	mode.broadcast(span_boldnotice("[user.real_name] поднимает щит над Маяком!"))
	return TRUE

/datum/pve_product/support/flare_volley
	title = "Осветительный залп"
	description = "Разгоняет ночь над полем до конца волны."
	price = 250
	once_per_wave = TRUE

/datum/pve_product/support/flare_volley/get_error(datum/game_mode/pve/mode, datum/pve_account/account)
	if(!mode.wave_active || mode.mutator != PVE_MUTATOR_NIGHT)
		return "сейчас не ночь"
	return ..()

/datum/pve_product/support/flare_volley/deliver(mob/living/user, datum/game_mode/pve/mode)
	mode.set_outdoor_lighting(255)
	mode.broadcast(span_boldnotice("[user.real_name] запускает осветительный залп — поле залито светом!"), 'sound/weapons/flash.ogg')
	return TRUE

/datum/pve_product/upgrade
	abstract_type = /datum/pve_product/upgrade
	category = PVE_CATEGORY_UPGRADES
	var/upgrade_id
	var/max_level = 1

/datum/pve_product/upgrade/get_error(datum/game_mode/pve/mode, datum/pve_account/account)
	if(account.upgrade_level(upgrade_id) >= max_level)
		return "максимальный уровень"
	return ..()

/datum/pve_product/upgrade/deliver(mob/living/user, datum/game_mode/pve/mode)
	var/datum/pve_account/account = mode.get_account(user)
	if(!account || !ishuman(user))
		return FALSE
	account.upgrades[upgrade_id] = account.upgrade_level(upgrade_id) + 1
	apply_upgrade(user)
	to_chat(user, span_notice("Тренировка «[title]» пройдена: уровень [account.upgrade_level(upgrade_id)] из [max_level]."))
	return TRUE

/datum/pve_product/upgrade/ui_entry()
	. = ..()
	.["max_level"] = max_level

/datum/pve_product/upgrade/proc/apply_upgrade(mob/living/carbon/human/body)
	return

/datum/pve_product/upgrade/toughness
	title = "Закалка"
	description = "+15 к максимальному здоровью за уровень."
	price = 250
	upgrade_id = PVE_UPGRADE_TOUGHNESS
	max_level = 3

/datum/pve_product/upgrade/toughness/apply_upgrade(mob/living/carbon/human/body)
	body.adjust_max_health(PVE_TOUGHNESS_HEALTH)

/datum/pve_product/upgrade/resilience
	title = "Стойкость"
	description = "На 10% меньше урона от когтей, кислоты и огня за уровень."
	price = 400
	upgrade_id = PVE_UPGRADE_RESILIENCE
	max_level = 2

/datum/pve_product/upgrade/resilience/apply_upgrade(mob/living/carbon/human/body)
	body.physiology.brute_mod *= PVE_RESILIENCE_MOD
	body.physiology.burn_mod *= PVE_RESILIENCE_MOD

/datum/pve_product/upgrade/sprint
	title = "Марш-бросок"
	description = "Вы бегаете заметно быстрее."
	price = 450
	upgrade_id = PVE_UPGRADE_SPRINT

/datum/pve_product/upgrade/sprint/apply_upgrade(mob/living/carbon/human/body)
	body.add_movespeed_modifier(/datum/movespeed_modifier/pve_sprint)

/datum/pve_product/upgrade/looter
	title = "Мародёр"
	description = "+15% кредитов за каждое убийство за уровень."
	price = 300
	upgrade_id = PVE_UPGRADE_LOOTER
	max_level = 2

/datum/pve_product/mutation
	abstract_type = /datum/pve_product/mutation
	category = PVE_CATEGORY_MUTATIONS
	var/datum/antagonist/antag_path

/datum/pve_product/mutation/get_error(datum/game_mode/pve/mode, datum/pve_account/account)
	var/datum/mind/buyer_mind = account.mind_ref?.resolve()
	if(length(buyer_mind?.antag_datums))
		return "вы уже изменены"
	return ..()

/datum/pve_product/mutation/deliver(mob/living/user, datum/game_mode/pve/mode)
	if(!ishuman(user) || !user.mind || length(user.mind.antag_datums))
		return FALSE
	user.mind.add_antag_datum(antag_path)
	mode.broadcast(span_boldwarning("[user.real_name] выходит из хранилища другим. [title] теперь сражается на стороне Маяка."))
	return TRUE

/datum/pve_product/mutation/changeling
	title = "Генокрад"
	description = "Чужой генокод перестраивает тело: руки-клинки, хитиновая броня, регенерация. 20 очков эволюции на способности, химикаты восполняются сами."
	price = 4000
	antag_path = /datum/antagonist/changeling/pve

/datum/pve_product/mutation/vampire
	title = "Вампир"
	description = "Проклятие крови. Каждая убитая тварь даёт кровь, кровь открывает новые силы и специализацию. Пить союзников можно, но не нужно."
	price = 4000
	antag_path = /datum/antagonist/vampire/new_vampire/pve

/datum/antagonist/changeling/pve
	give_objectives = FALSE
	genetic_points = 20

/datum/antagonist/vampire/new_vampire/pve
	give_objectives = FALSE

/datum/movespeed_modifier/pve_sprint
	multiplicative_slowdown = -0.25

/obj/machinery/computer/pve_shop
	name = "supply terminal"
	desc = "Терминал снабжения защитников. Принимает кредиты, заработанные в бою."
	use_power = NO_POWER_USE
	resistance_flags = INDESTRUCTIBLE
	icon_screen = "supply"
	var/terminal_title = "Снабжение"
	var/list/categories = list()

/obj/machinery/computer/pve_shop/get_ru_names()
	return alist(
		NOMINATIVE = "терминал снабжения",
		GENITIVE = "терминала снабжения",
		DATIVE = "терминалу снабжения",
		ACCUSATIVE = "терминал снабжения",
		INSTRUMENTAL = "терминалом снабжения",
		PREPOSITIONAL = "терминале снабжения",
	)

/obj/machinery/computer/pve_shop/CanAllowThrough(atom/movable/mover, border_dir)
	. = ..()
	if(is_pve_friendly_projectile(mover))
		return TRUE

/obj/machinery/computer/pve_shop/attack_hand(mob/user)
	if(..())
		return TRUE
	ui_interact(user)
	return TRUE

/obj/machinery/computer/pve_shop/ui_interact(mob/user, datum/tgui/ui = null)
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "PveShop", terminal_title)
		ui.open()

/obj/machinery/computer/pve_shop/ui_static_data(mob/user)
	var/list/data = list()
	var/datum/game_mode/pve/mode = get_pve_mode()
	if(!mode)
		return data
	var/list/product_entries = list()
	for(var/product_id in mode.products)
		var/datum/pve_product/product = mode.products[product_id]
		if(product.category in categories)
			product_entries += list(product.ui_entry())
	var/list/class_entries = list()
	for(var/class_id in mode.classes)
		var/datum/pve_class/player_class = mode.classes[class_id]
		class_entries += list(list(
			"id" = player_class.id,
			"title" = player_class.title,
			"description" = player_class.description,
			"limited" = !!(player_class.max_slots || player_class.players_per_slot),
		))
	data["products"] = product_entries
	data["categories"] = categories
	data["classes"] = class_entries
	data["final_wave"] = PVE_FINAL_WAVE
	return data

/obj/machinery/computer/pve_shop/ui_data(mob/user)
	var/list/data = list("available" = FALSE)
	var/datum/game_mode/pve/mode = get_pve_mode()
	var/datum/pve_account/account = mode?.get_account(user)
	if(!account || mode.arena_z != z)
		return data
	var/datum/pve_class/player_class = mode.classes[account.class_id]
	var/list/discounts = list()
	for(var/category in categories)
		discounts[category] = player_class ? player_class.get_price_multiplier(category) : 1
	var/list/sold_out = list()
	var/list/levels = list()
	for(var/product_id in mode.products)
		var/datum/pve_product/product = mode.products[product_id]
		if(!(product.category in categories))
			continue
		var/error = product.get_error(mode, account)
		if(error)
			sold_out[product_id] = error
		var/datum/pve_product/upgrade/upgrade = product
		if(istype(upgrade))
			levels[product_id] = account.upgrade_level(upgrade.upgrade_id)
	var/list/full_classes = list()
	for(var/class_id in mode.classes)
		if(!mode.class_slots_left(class_id))
			full_classes += class_id
	var/list/team = list()
	for(var/account_key in mode.player_accounts)
		var/datum/pve_account/teammate = mode.player_accounts[account_key]
		var/datum/pve_class/teammate_class = mode.classes[teammate.class_id]
		var/mob/living/teammate_body = teammate.get_body()
		team += list(list(
			"key" = account_key,
			"name" = teammate.player_name,
			"class" = teammate_class?.title || "без класса",
			"alive" = teammate_body?.stat != DEAD && teammate_body?.z == mode.arena_z,
			"credits" = teammate.credits,
			"kills" = teammate.kills,
			"ready" = teammate.ready,
			"self" = teammate == account,
		))
	data["available"] = TRUE
	data["finished"] = mode.finished
	data["credits"] = account.credits
	data["kills"] = account.kills
	data["class_id"] = account.class_id
	data["class_title"] = player_class?.title
	data["ready"] = account.ready
	data["wave"] = mode.wave
	data["active"] = mode.wave_active
	data["enemies"] = mode.enemies_remaining()
	data["seconds"] = max(0, round((mode.next_wave_time - world.time) / (1 SECONDS)))
	data["mutator"] = mode.current_mutator_title()
	data["next_mutator"] = !mode.wave_active && mode.next_mutator ? mode.mutator_title(mode.next_mutator) : null
	data["brood"] = mode.wave_active ? mode.brood_title(mode.wave_brood) : null
	data["next_brood"] = !mode.wave_active && mode.next_brood ? mode.brood_title(mode.next_brood) : null
	data["air_strikes"] = mode.cas_charges
	data["nest_nodes"] = length(mode.nest_nodes)
	data["difficulty"] = mode.difficulty_title()
	data["mission"] = mode.mission ? "[mode.mission.title]: [mode.mission.description]" : null
	data["team_fund"] = mode.team_fund
	data["fund_access"] = mode.can_use_fund(account)
	var/list/perk_titles = list()
	for(var/perk_type in mode.perks)
		var/datum/pve_perk/perk = mode.perks[perk_type]
		perk_titles += perk.title
	data["perks"] = perk_titles
	data["nest_at_gates"] = mode.nest_at_gates()
	data["heart"] = mode.wave_active && mode.wave >= PVE_FINAL_WAVE && mode.nest_heart ? round(mode.nest_heart.obj_integrity / mode.nest_heart.max_integrity * 100) : null
	data["full_classes"] = full_classes
	data["contract"] = mode.wave_active ? mode.contract?.status_text() : null
	data["core"] = mode.core ? round(mode.core.obj_integrity / mode.core.max_integrity * 100) : 0
	data["discounts"] = discounts
	data["unavailable"] = sold_out
	data["levels"] = levels
	data["team"] = team
	return data

/obj/machinery/computer/pve_shop/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	var/mob/living/user = usr
	var/datum/game_mode/pve/mode = get_pve_mode()
	var/datum/pve_account/account = mode?.get_account(user)
	if(!account || mode.finished)
		return
	switch(action)
		if("buy")
			return purchase(user, params["id"])
		if("ready")
			mode.toggle_ready(account)
			return TRUE
		if("choose_class")
			mode.choose_class(account, params["class"])
			return TRUE
		if("transfer")
			return mode.transfer_credits(account, params["key"], text2num(params["amount"]))

/obj/machinery/computer/pve_shop/proc/purchase(mob/living/user, product_id)
	var/datum/game_mode/pve/mode = get_pve_mode()
	if(!mode || mode.finished || mode.arena_z != z)
		return FALSE
	if(!istype(user) || user.stat != CONSCIOUS || user.incapacitated || !Adjacent(user))
		return FALSE
	var/datum/pve_account/account = mode.get_account(user)
	var/datum/pve_product/product = mode.products[product_id]
	if(!account || !product || !(product.category in categories))
		return FALSE
	var/error = product.get_error(mode, account)
	if(error)
		balloon_alert(user, error)
		return FALSE
	var/price = product.get_price(mode.classes[account.class_id])
	var/from_fund = product.category == PVE_CATEGORY_SUPPORT && mode.can_use_fund(account) && mode.team_fund >= price
	if(!from_fund && account.credits < price)
		balloon_alert(user, "недостаточно кредитов")
		return FALSE
	if(!product.deliver(user, mode))
		balloon_alert(user, "сейчас недоступно")
		return FALSE
	if(from_fund)
		mode.team_fund -= price
	else
		account.credits -= price
	product.sold++
	product.last_wave_bought = mode.wave
	playsound(src, 'sound/machines/twobeep_high.ogg', 50, TRUE)
	balloon_alert(user, from_fund ? "куплено из фонда" : "куплено")
	return TRUE

/obj/machinery/computer/pve_shop/armory
	name = "armory terminal"
	terminal_title = "Оружейная"
	icon_screen = "security"
	categories = list(PVE_CATEGORY_WEAPONS, PVE_CATEGORY_ATTACHMENTS, PVE_CATEGORY_AMMO, PVE_CATEGORY_ARMOR)

/obj/machinery/computer/pve_shop/armory/get_ru_names()
	return alist(
		NOMINATIVE = "терминал оружейной",
		GENITIVE = "терминала оружейной",
		DATIVE = "терминалу оружейной",
		ACCUSATIVE = "терминал оружейной",
		INSTRUMENTAL = "терминалом оружейной",
		PREPOSITIONAL = "терминале оружейной",
	)

/obj/machinery/computer/pve_shop/medical
	name = "medbay terminal"
	terminal_title = "Медбей"
	icon_screen = "medcomp"
	categories = list(PVE_CATEGORY_MEDICINE)

/obj/machinery/computer/pve_shop/medical/get_ru_names()
	return alist(
		NOMINATIVE = "терминал медбея",
		GENITIVE = "терминала медбея",
		DATIVE = "терминалу медбея",
		ACCUSATIVE = "терминал медбея",
		INSTRUMENTAL = "терминалом медбея",
		PREPOSITIONAL = "терминале медбея",
	)

/obj/machinery/computer/pve_shop/engineering
	name = "engineering terminal"
	terminal_title = "Инженерная"
	icon_screen = "power"
	categories = list(PVE_CATEGORY_STRUCTURES)

/obj/machinery/computer/pve_shop/engineering/get_ru_names()
	return alist(
		NOMINATIVE = "терминал инженерной",
		GENITIVE = "терминала инженерной",
		DATIVE = "терминалу инженерной",
		ACCUSATIVE = "терминал инженерной",
		INSTRUMENTAL = "терминалом инженерной",
		PREPOSITIONAL = "терминале инженерной",
	)

/obj/machinery/computer/pve_shop/command
	name = "command terminal"
	terminal_title = "Штаб"
	icon_screen = "comm"
	categories = list(PVE_CATEGORY_SUPPORT, PVE_CATEGORY_UPGRADES)

/obj/machinery/computer/pve_shop/command/get_ru_names()
	return alist(
		NOMINATIVE = "терминал штаба",
		GENITIVE = "терминала штаба",
		DATIVE = "терминалу штаба",
		ACCUSATIVE = "терминал штаба",
		INSTRUMENTAL = "терминалом штаба",
		PREPOSITIONAL = "терминале штаба",
	)

/obj/machinery/computer/pve_shop/mutations
	name = "mutation terminal"
	desc = "Терминал запретных мутаций. Превращение необратимо и стоит целое состояние."
	terminal_title = "Мутации"
	icon_screen = "dna"
	categories = list(PVE_CATEGORY_MUTATIONS)

/obj/machinery/computer/pve_shop/mutations/get_ru_names()
	return alist(
		NOMINATIVE = "терминал мутаций",
		GENITIVE = "терминала мутаций",
		DATIVE = "терминалу мутаций",
		ACCUSATIVE = "терминал мутаций",
		INSTRUMENTAL = "терминалом мутаций",
		PREPOSITIONAL = "терминале мутаций",
	)

#undef PVE_CORE_REPAIR_AMOUNT
#undef PVE_CORE_REINFORCE_AMOUNT
#undef PVE_CORE_SHIELD_DURATION
#undef PVE_TOUGHNESS_HEALTH
#undef PVE_RESILIENCE_MOD
