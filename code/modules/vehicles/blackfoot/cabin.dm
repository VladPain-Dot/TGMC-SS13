/datum/map_template/interior/blackfoot
	name = "Blackfoot cabin"
	filename = "blackfoot"

/area/interior/blackfoot
	name = "AD-71E Blackfoot cabin"
	requires_power = FALSE
	static_lighting = FALSE
	base_lighting_alpha = 255

/turf/closed/interior/blackfoot_border
	name = "outside the cabin"
	icon = 'icons/effects/alphacolors.dmi'
	icon_state = "white"
	color = COLOR_BLACK

/turf/closed/interior/blackfoot
	name = "airframe"
	icon_state = ""
	opacity = FALSE

/turf/open/interior/blackfoot
	name = "cabin deck"
	icon_state = ""
	allow_construction = FALSE

/datum/interior/blackfoot
	template = /datum/map_template/interior/blackfoot
	var/turf/aisle
	var/list/fittings = list()
	var/obj/structure/blackfoot_door/rear/ramp
	var/obj/structure/blackfoot_indicator/indicator
	var/obj/structure/blackfoot_hatch/hatch

/datum/interior/blackfoot/connect_atoms()
	. = ..()
	aisle = get_step(ramp, SOUTH)
	// Render the hull on the turfs themselves, independent of visibility of the
	// southwest corner. The source sprite is 96x179, aligned to the bottom.
	var/static/list/deck_tiles = list()
	for(var/turf/tile AS in reservation.reserved_turfs)
		if(!(tile in loaded_turfs))
			tile.ChangeTurf(/turf/closed/interior/blackfoot_border)
			continue
		var/column = tile.x - aisle.x + 1
		var/row = tile.y - aisle.y + 3
		var/key = "[column],[row]"
		if(!deck_tiles[key])
			var/icon/piece = icon('icons/obj/vehicles/interiors/blackfoot_chassis.dmi', "chassis")
			piece.Crop(column * 32 + 1, row * 32 + 1, column * 32 + 32, row * 32 + 32)
			var/icon/backing = icon('icons/effects/alphacolors.dmi', "white")
			backing.Blend(COLOR_BLACK, ICON_MULTIPLY)
			backing.Blend(piece, ICON_OVERLAY)
			deck_tiles[key] = backing
		tile.icon = deck_tiles[key]
		tile.luminosity = 1
	indicator = new(aisle)
	for(var/side in list(EAST, WEST))
		var/obj/structure/blackfoot_loader/loader = new(get_step(get_step(aisle, SOUTH), side))
		loader.aircraft = container
		loader.icon_state = side == EAST ? "chimera-ammo-interior-right" : "chimera-ammo-interior-left"
		loader.pixel_x = side == EAST ? -3 : 3
	refit()

/datum/interior/blackfoot/proc/refit()
	if(!aisle)
		return
	QDEL_LIST(fittings)
	fittings = list()
	hatch = null
	var/obj/vehicle/sealed/blackfoot/craft = container
	var/obj/item/blackfoot_module/cabin/rescue/rescue = craft.bay
	if(istype(rescue))
		hatch = new(get_turf(ramp))
		hatch.ramp = ramp
		fittings += hatch
	for(var/side in list(EAST, WEST))
		var/turf/door = get_step(aisle, side)
		for(var/row in list(NORTH, SOUTH))
			var/turf/seat_tile = get_step(door, row)
			if(row == NORTH && istype(rescue))
				var/obj/structure/bed/blackfoot/cot = new(seat_tile)
				cot.icon_state = side == EAST ? "medevac-cot-right" : "medevac-cot-left"
				cot.pixel_x = side == EAST ? -24 : -8
				cot.buckling_x = side == EAST ? -8 : 8
				cot.setDir(REVERSE_DIR(side))
				fittings += cot
				var/obj/structure/blackfoot_med/dispenser = new(get_step(door, SOUTH))
				dispenser.icon_state = side == EAST ? "medevac-IC-system-right" : "medevac-IV-system-left"
				dispenser.pixel_x = side == EAST ? -9 : -23
				dispenser.module = rescue
				dispenser.side = side == EAST ? "east" : "west"
				fittings += dispenser
				continue
			var/list/offsets = row == NORTH ? list(-6, 10) : list(3, 16)
			for(var/offset in offsets)
				var/obj/structure/bed/chair/blackfoot_passenger/seat = new(seat_tile)
				seat.setDir(REVERSE_DIR(side))
				seat.pixel_x = side == EAST ? -12 : 12
				seat.buckling_x = seat.pixel_x
				seat.pixel_y = offset
				seat.buckling_y = offset
				fittings += seat
		if(istype(craft.bay, /obj/item/blackfoot_module/cabin/transport))
			var/obj/structure/bed/chair/blackfoot/bar/station = new(door)
			station.aircraft = craft
			station.outboard = side
			station.setDir(side)
			station.pixel_x = side == EAST ? 9 : -9
			fittings += station
	if(craft.bay?.ammo_type)
		var/obj/structure/bed/chair/blackfoot/gunner/gun = new(get_turf(ramp))
		gun.aircraft = craft
		if(istype(craft.bay, /obj/item/blackfoot_module/cabin/minigun))
			gun.icon_state = "doorgun-mini"
		fittings += gun

/datum/interior/blackfoot/mob_enter(mob/enterer)
	if(!aisle || (enterer in occupants))
		return
	enterer.forceMove(aisle)
	..()

/datum/interior/blackfoot/Destroy(force)
	. = ..()
	aisle = null
	ramp = null
	indicator = null
	hatch = null
	fittings = null

/obj/structure/blackfoot_indicator
	name = "flight status"
	icon = 'icons/obj/vehicles/interiors/blackfoot.dmi'
	icon_state = "indicator_landed"
	anchored = TRUE
	density = FALSE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	resistance_flags = RESIST_ALL

/obj/structure/blackfoot_loader
	name = "Blackfoot ammunition loader"
	icon = 'icons/obj/vehicles/blackfoot_peripherals.dmi'
	pixel_y = -24
	anchored = TRUE
	density = FALSE
	resistance_flags = RESIST_ALL
	var/obj/vehicle/sealed/blackfoot/aircraft

/obj/structure/blackfoot_loader/attackby(obj/item/I, mob/user, params)
	if(istype(I, /obj/item/blackfoot_ammo))
		aircraft.reload_mount(I, user)
		return TRUE
	return ..()

/obj/vehicle/sealed/blackfoot/MouseDrop_T(atom/dropping, mob/user)
	if(istype(dropping, /obj/structure/blackfoot_tug) && !user.incapacitated() && user.Adjacent(dropping) && Adjacent(user))
		if(flight_state == BF_STOWED && !tug)
			tug = dropping
			tug.forceMove(src)
			update_appearance()
		return TRUE
	if(!isliving(dropping))
		return ..()
	return mob_try_enter(dropping, user)

/obj/vehicle/sealed/blackfoot/mob_try_enter(mob/entering_mob, mob/user, loc_override = FALSE)
	if(!user)
		user = entering_mob
	if(!isliving(entering_mob) || user.incapacitated() || !can_board(entering_mob, user))
		return FALSE
	if(!do_after(user, get_enter_delay(entering_mob), target = entering_mob) || !can_board(entering_mob, user))
		return FALSE
	return mob_enter(entering_mob)

/obj/vehicle/sealed/blackfoot/mob_enter(mob/M, silent = FALSE)
	if(!isliving(M) || !enter_checks(M))
		return FALSE
	cabin.mob_enter(M)
	return M in cabin.occupants

/obj/vehicle/sealed/blackfoot/enter_checks(mob/entering_mob, loc_override = FALSE)
	if(flight_state == BF_WRECK)
		return FALSE
	return cabin?.aisle && !entering_mob.buckled && (ishuman(entering_mob) || isxeno(entering_mob)) && !airborne() && flight_state != BF_TAKEOFF && length(cabin.occupants) < max_occupants

/obj/vehicle/sealed/blackfoot/mob_exit(mob/M, silent = FALSE, randomstep = FALSE)
	if(!cabin || !(M in cabin.occupants) || airborne() || flight_state == BF_TAKEOFF)
		return FALSE
	cabin.mob_leave(M)
	return TRUE

/obj/vehicle/sealed/blackfoot/proc/can_board(mob/living/passenger, mob/user)
	return enter_checks(passenger) && (passenger == user || passenger.incapacitated()) && user.Adjacent(passenger) && Adjacent(user)

/obj/vehicle/sealed/blackfoot/proc/disembark(mob/living/passenger, datum/interior/inside, teleport)
	if(passenger.buckled)
		passenger.buckled.unbuckle_mob(passenger)
	if(!teleport || QDELETED(passenger))
		return
	var/turf/exit = line ? get_turf(line) : get_turf(src)
	if(!line)
		for(var/side in list(REVERSE_DIR(dir), turn(dir, 90), turn(dir, -90), dir))
			var/turf/candidate = get_step(get_step(src, side), side)
			if(candidate && !candidate.density && !isgroundlessturf(candidate) && !is_blocked_turf(candidate))
				exit = candidate
				break
	passenger.forceMove(exit)
	passenger.reset_perspective()

/obj/structure/blackfoot_door
	name = "Blackfoot side exit"
	icon = 'icons/obj/vehicles/interiors/blackfoot.dmi'
	icon_state = "door left"
	pixel_x = 15
	pixel_y = 5
	anchored = TRUE
	density = FALSE
	resistance_flags = RESIST_ALL
	var/obj/vehicle/sealed/blackfoot/aircraft

/obj/structure/blackfoot_door/right
	icon_state = "door right"
	pixel_x = -15

/obj/structure/blackfoot_door/rear
	name = "rear ramp and rappel winch"
	icon_state = "rear door closed"
	pixel_x = 0
	pixel_y = 13

/obj/structure/blackfoot_door/link_interior(datum/interior/blackfoot/link)
	aircraft = link.container
	if(istype(src, /obj/structure/blackfoot_door/rear))
		link.ramp = src

/obj/structure/blackfoot_door/attack_hand(mob/living/user)
	if(!aircraft || !(user in aircraft.cabin.occupants) || user.buckled || user.incapacitated())
		return
	if(src == aircraft.cabin.ramp)
		if(aircraft.line)
			var/turf/landing = get_turf(aircraft.line)
			if(aircraft.flight_state != BF_HOVER || !landing || overhead_impact_turf(landing) != landing || isgroundlessturf(landing) || is_blocked_turf(landing))
				to_chat(user, span_warning("Rappel landing blocked."))
				return
			aircraft.cabin.mob_leave(user)
			return
		if(!aircraft.rear_open)
			aircraft.toggle_ramp()
			return
		if(aircraft.flight_state == BF_HOVER)
			aircraft.deploy_line()
			return
	if(!aircraft.airborne() && aircraft.flight_state != BF_TAKEOFF)
		aircraft.cabin.mob_leave(user)

/obj/vehicle/sealed/blackfoot/proc/toggle_ramp()
	retract_line()
	rear_open = !rear_open
	cabin.ramp.icon_state = rear_open ? "rear door open" : "rear door closed"
	refresh_controls()
	playsound(cabin.ramp, 'sound/vehicles/vtol/mechanical.ogg', 35)

/obj/vehicle/sealed/blackfoot/proc/deploy_line()
	if(line || !cabin?.hatch || !rear_open || flight_state != BF_HOVER)
		return
	var/turf/site = overhead_impact_turf(get_step(get_step(src, REVERSE_DIR(dir)), REVERSE_DIR(dir)))
	if(site && !site.density && !isgroundlessturf(site) && !is_blocked_turf(site))
		line = new(site)
		cabin.hatch.icon_state = "rappel_hatch_open"
		flick("rappel_hatch_opening", cabin.hatch)
		to_chat(cabin.occupants, span_notice("Rappel line deployed. Click the rear ramp to descend."))

/obj/vehicle/sealed/blackfoot/proc/retract_line()
	if(!line)
		return
	QDEL_NULL(line)
	if(cabin?.hatch)
		cabin.hatch.icon_state = "rappel_hatch_closed"
		flick("rappel_hatch_closing", cabin.hatch)

/obj/structure/blackfoot_hatch
	name = "Blackfoot pararescue hatch"
	icon = 'icons/obj/vehicles/interiors/blackfoot_64x64.dmi'
	icon_state = "rappel_hatch_closed"
	pixel_x = -16
	pixel_y = -26
	anchored = TRUE
	density = FALSE
	resistance_flags = RESIST_ALL
	var/obj/structure/blackfoot_door/rear/ramp

/obj/structure/blackfoot_hatch/attack_hand(mob/living/user)
	ramp.attack_hand(user)

/obj/effect/blackfoot_line
	name = "Blackfoot rappel line"
	icon = 'icons/obj/vehicles/interiors/blackfoot_64x64.dmi'
	icon_state = "hatch_rope"
	pixel_x = -16
	anchored = TRUE

/obj/structure/bed/blackfoot
	name = "medical evacuation cot"
	icon = 'icons/obj/vehicles/interiors/blackfoot_64x64.dmi'
	icon_state = "medevac-cot-left"
	pixel_y = -29
	buckling_y = -13
	buildstacktype = null
	anchored = TRUE
	resistance_flags = RESIST_ALL

/obj/structure/blackfoot_med
	name = "Blackfoot NanoMed"
	icon = 'icons/obj/vehicles/interiors/blackfoot_64x64.dmi'
	icon_state = "medevac-IV-system-left"
	pixel_y = -2
	anchored = TRUE
	density = FALSE
	resistance_flags = RESIST_ALL
	var/obj/item/blackfoot_module/cabin/rescue/module
	var/side

/obj/structure/blackfoot_med/attack_hand(mob/living/user)
	if(!module?.stock[side] || user.incapacitated())
		return
	module.stock[side]--
	user.put_in_hands(new /obj/item/stack/medical/heal_pack/advanced/bruise_pack(get_turf(src)))

/obj/structure/bed/chair/blackfoot_passenger
	name = "Blackfoot harness"
	icon = 'icons/obj/vehicles/interiors/blackfoot.dmi'
	icon_state = "seat"
	anchored = TRUE
	buildstacktype = null
	resistance_flags = RESIST_ALL

/obj/structure/bed/chair/blackfoot
	name = "Blackfoot pilot seat"
	icon = 'icons/obj/vehicles/interiors/blackfoot.dmi'
	icon_state = "pilot-chair"
	pixel_y = -5
	buckling_y = -5
	anchored = TRUE
	buildstacktype = null
	resistance_flags = RESIST_ALL
	var/obj/vehicle/sealed/blackfoot/aircraft
	var/control = VEHICLE_CONTROL_DRIVE
	var/outboard
	var/list/gauges = list()
	var/atom/auto_target

/obj/structure/bed/chair/blackfoot/gunner
	name = "Blackfoot door gun"
	icon = 'icons/obj/vehicles/interiors/blackfoot_64x64.dmi'
	icon_state = "doorgun"
	pixel_x = -16
	pixel_y = -5
	buckling_y = 0
	control = VEHICLE_CONTROL_EQUIPMENT

/obj/structure/bed/chair/blackfoot/gunner/post_buckle_mob(mob/user)
	. = ..()
	icon_state = istype(aircraft.bay, /obj/item/blackfoot_module/cabin/minigun) ? "doorgun-mini-deployed" : "doorgun-deployed"

/obj/structure/bed/chair/blackfoot/gunner/post_unbuckle_mob(mob/user)
	. = ..()
	icon_state = istype(aircraft.bay, /obj/item/blackfoot_module/cabin/minigun) ? "doorgun-mini" : "doorgun"

/obj/structure/bed/chair/blackfoot/bar
	name = "Blackfoot firing bar"
	icon_state = "bars"
	pixel_y = 12
	buckling_y = 0
	control = VEHICLE_CONTROL_SETTINGS

/obj/structure/bed/chair/blackfoot/link_interior(datum/interior/link)
	aircraft = link.container

/obj/structure/bed/chair/blackfoot/buckle_mob(mob/living/user, force, check_loc, lying_buckle, hands_needed, target_hands_needed, silent)
	if(!ishuman(user) || !aircraft || !(user in aircraft.cabin.occupants))
		return FALSE
	if(control == VEHICLE_CONTROL_DRIVE && !aircraft.qualified(user))
		to_chat(user, span_warning("Large vehicle skill 3 is required to pilot the Blackfoot."))
		return FALSE
	return ..()

/obj/vehicle/sealed/blackfoot/auto_assign_occupant_flags(mob/M)
	return

// Crew remain on cabin turfs and need their hands for controls and firing bars.
/obj/vehicle/sealed/blackfoot/after_add_occupant(mob/M)
	. = ..()
	REMOVE_TRAIT(M, TRAIT_HANDS_BLOCKED, VEHICLE_TRAIT)

/obj/structure/bed/chair/blackfoot/post_buckle_mob(mob/user)
	. = ..()
	aircraft.add_occupant(user, control)
	user.reset_perspective(aircraft)
	user.client?.view_size.add(4)
	if(outboard)
		return
	aircraft.refresh_controls()
	if(control == VEHICLE_CONTROL_EQUIPMENT)
		to_chat(user, span_notice("Use the rear-door button to open the ramp. Hold left click behind the aircraft to fire."))
	RegisterSignal(user, COMSIG_MOB_MOUSEDOWN, PROC_REF(fire_mount))
	RegisterSignal(user, COMSIG_MOB_MOUSEUP, PROC_REF(release_trigger))
	RegisterSignal(user, COMSIG_MOB_MOUSEDRAG, PROC_REF(track_target))
	for(var/gauge in list("fuel", "integrity", "battery"))
		var/atom/movable/screen/blackfoot/meter = new
		meter.icon_state = gauge
		meter.screen_loc = "EAST-1,NORTH-[length(gauges) + 2]"
		gauges += meter
		if(user.client)
			user.client.screen += meter
	refresh_hud()

/obj/structure/bed/chair/blackfoot/post_unbuckle_mob(mob/user)
	. = ..()
	auto_target = null
	if(!outboard)
		UnregisterSignal(user, list(COMSIG_MOB_MOUSEDOWN, COMSIG_MOB_MOUSEUP, COMSIG_MOB_MOUSEDRAG))
	if(control == VEHICLE_CONTROL_DRIVE)
		aircraft.set_sensor(null)
		aircraft.targeting = FALSE
		if(aircraft.flight_state == BF_FLIGHT)
			aircraft.set_flight_state(BF_HOVER)
	aircraft.remove_occupant(user)
	if(user.client?.mouse_pointer_icon == 'icons/obj/vehicles/blackfoot_cursor.dmi')
		user.client.mouse_pointer_icon = initial(user.client.mouse_pointer_icon)
	user.reset_perspective()
	user.client?.view_size.reset_to_default()
	if(user.client)
		user.client.screen -= gauges
	QDEL_LIST(gauges)
	gauges = list()

/obj/structure/bed/chair/blackfoot/relaymove(mob/living/user, direction)
	return aircraft.relaymove(user, direction)

/atom/movable/screen/blackfoot
	icon = 'icons/obj/vehicles/blackfoot_hud.dmi'
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	var/displayed_percent = -1

/atom/movable/screen/blackfoot/proc/set_percent(value)
	var/percent = clamp(round(value), 0, 100)
	if(percent == displayed_percent)
		return
	displayed_percent = percent
	var/is_battery = icon_state == "battery"
	var/units_x = is_battery ? 5 : 4
	var/offset_y = is_battery ? 0 : -8
	cut_overlays()
	// The DMI already includes the percent sign. Tighten the spacing for 100.
	if(percent == 100)
		add_overlay(image(icon, icon_state = "1", pixel_x = units_x - 8, pixel_y = offset_y))
	var/tens_x = units_x - (percent == 100 ? 4 : 5)
	add_overlay(image(icon, icon_state = "[round(percent / 10) % 10]", pixel_x = tens_x, pixel_y = offset_y))
	add_overlay(image(icon, icon_state = "[percent % 10]", pixel_x = units_x, pixel_y = offset_y))

/obj/structure/bed/chair/blackfoot/proc/refresh_hud()
	for(var/atom/movable/screen/blackfoot/gauge AS in gauges)
		switch(gauge.icon_state)
			if("fuel")
				gauge.set_percent(100 * aircraft.fuel / initial(aircraft.fuel))
			if("integrity")
				gauge.set_percent(100 * aircraft.obj_integrity / aircraft.max_integrity)
			if("battery")
				gauge.set_percent(100 * aircraft.battery / initial(aircraft.battery))
