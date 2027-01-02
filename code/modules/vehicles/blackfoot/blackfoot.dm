// AD-71E, adapted from RU-CMSS13's vehicles/blackfoot for TGMC vehicle controls.
#define BF_STOWED "Stowed"
#define BF_DEPLOYED "Deployed"
#define BF_IDLE "Idling"
#define BF_TAKEOFF "Taking off"
#define BF_HOVER "Hover"
#define BF_FLIGHT "Forward flight"
#define BF_LANDING "Landing"
#define BF_CRASHING "Losing altitude"
#define BF_WRECK "Wrecked"

/obj/vehicle/sealed/blackfoot
	name = "\improper AD-71E Blackfoot"
	desc = "Twin tilt-jet VTOL. Drag yourself onto the hull to board. A veteran vehicle operator can fly from the cockpit."
	icon = 'icons/obj/vehicles/blackfoot.dmi'
	icon_state = "stowed"
	pixel_x = -64
	pixel_y = -64
	anchored = TRUE
	move_resist = INFINITY
	layer = ABOVE_MOB_LAYER
	max_integrity = 500
	max_occupants = 9
	hitbox = /obj/hitbox/blackfoot
	allow_pass_flags = PASS_TANK|PASS_AIR|PASS_WALKOVER|PASS_THROW
	soft_armor = list(BULLET = 40, BOMB = 30, MELEE = 0, ACID = 0, FIRE = 30)
	var/datum/interior/blackfoot/cabin
	var/flight_state = BF_STOWED
	var/fuel = 600
	var/battery = 600
	var/sensor_mode
	var/targeting = FALSE
	var/rear_open = FALSE
	var/obj/effect/blackfoot_line/line
	var/obj/blackfoot_shadow/shadow
	var/obj/effect/blackfoot_wash/wash
	var/obj/item/blackfoot_module/engine/engine
	var/obj/item/blackfoot_module/sensors/sensors
	var/obj/item/blackfoot_module/primary/primary
	var/obj/item/blackfoot_module/cabin/bay
	var/next_turn = 0
	var/next_altitude_change = 0
	var/next_sound = 0
	var/next_hud = 0
	/// Time of the next downward step during an uncontrolled descent.
	var/next_drop = 0
	var/next_crash_step = 0
	var/next_crash_alarm = 0
	var/crash_turn
	var/drift_dir
	var/drift_remaining
	var/obj/effect/abstract/particle_holder/wreck_smoke
	var/impact_time
	var/obj/structure/blackfoot_tug/tug
	var/list/radar_blips = list()

/obj/vehicle/sealed/blackfoot/transport
	bay = /obj/item/blackfoot_module/cabin/transport

/obj/vehicle/sealed/blackfoot/pararescue
	bay = /obj/item/blackfoot_module/cabin/rescue

/obj/vehicle/sealed/blackfoot/minigun
	bay = /obj/item/blackfoot_module/cabin/minigun

/obj/vehicle/sealed/blackfoot/Initialize(mapload)
	. = ..()
	engine = new(src)
	sensors = new(src)
	primary = new(src)
	bay = bay ? new bay(src) : new /obj/item/blackfoot_module/cabin(src)
	cabin = new(src, CALLBACK(src, PROC_REF(disembark)))
	update_appearance()

/obj/vehicle/sealed/blackfoot/Destroy()
	QDEL_NULL(wreck_smoke)
	STOP_PROCESSING(SSfastprocess, src)
	QDEL_LIST(radar_blips)
	QDEL_NULL(wash)
	QDEL_NULL(line)
	QDEL_NULL(shadow)
	if(tug)
		tug.forceMove(get_turf(src))
		tug = null
	if(cabin && !QDELETED(cabin))
		qdel(cabin)
	cabin = null
	QDEL_NULL(engine)
	QDEL_NULL(sensors)
	QDEL_NULL(primary)
	QDEL_NULL(bay)
	return ..()

/obj/vehicle/sealed/blackfoot/proc/airborne()
	return flight_state == BF_HOVER || flight_state == BF_FLIGHT || flight_state == BF_LANDING || flight_state == BF_CRASHING

/obj/vehicle/sealed/blackfoot/proc/qualified(mob/living/user)
	return ishuman(user) && user.skills.getRating(SKILL_LARGE_VEHICLE) >= SKILL_LARGE_VEHICLE_VETERAN

/obj/vehicle/sealed/blackfoot/proc/pilot_ready(mob/living/user)
	return qualified(user) && is_driver(user) && !user.incapacitated() && flight_state != BF_CRASHING

/obj/vehicle/sealed/blackfoot/CanAllowThrough(atom/movable/mover, turf/target)
	. = ..()
	if((mover.pass_flags & PASS_TANK) || (mover in hitbox?.tank_desants))
		return TRUE

// Keep riders supported only while on the hull. Granting Z_FLYING would
// also let them use the vertical movement keys to fly away.
/obj/vehicle/sealed/blackfoot/add_desant(mob/living/rider)
	RegisterSignal(rider, COMSIG_CAN_Z_MOVE, PROC_REF(support_rider))

/obj/vehicle/sealed/blackfoot/proc/support_rider(atom/movable/rider, turf/start, turf/destination)
	SIGNAL_HANDLER
	if(start in hitbox?.locs)
		return COMPONENT_CANT_Z_MOVE

/obj/vehicle/sealed/blackfoot/remove_desant(mob/living/rider)
	UnregisterSignal(rider, COMSIG_CAN_Z_MOVE)

/obj/hitbox/blackfoot/add_desant(atom/movable/rider)
	if(isliving(rider) && (rider.loc in locs))
		return ..()

// The standard tank stacks everyone in the center on Z transitions.
// Keep the same hull tile and run normal turf entry and Z-change hooks.
/obj/hitbox/blackfoot/root_move(atom/movable/mover, atom/oldloc, direction, forced, list/turf/old_locs)
	if(!oldloc || oldloc.z == mover.z || !length(tank_desants))
		return ..()
	forceMove(mover.loc)
	for(var/mob/living/rider AS in tank_desants.Copy())
		var/turf/destination = locate(x + rider.x - oldloc.x, y + rider.y - oldloc.y, z)
		if(destination && (destination in locs))
			rider.forceMove(destination)
		else
			remove_desant(rider)

/obj/vehicle/sealed/blackfoot/proc/airframe_state()
	switch(flight_state)
		if(BF_STOWED)
			return "stowed"
		if(BF_TAKEOFF, BF_HOVER, BF_LANDING)
			return "vtol"
	return "flight"

/obj/vehicle/sealed/blackfoot/update_icon_state()
	. = ..()
	// Rear modules supply a complete hull, not a transparent hardpoint overlay.
	var/state = airframe_state()
	icon_state = bay?.overlay_prefix ? "[bay.overlay_prefix]_[state]" : state

/obj/vehicle/sealed/blackfoot/setDir(newdir)
	var/old_dir = dir
	. = ..()
	if(old_dir != dir && primary)
		update_appearance(UPDATE_OVERLAYS)

/obj/vehicle/sealed/blackfoot/update_overlays()
	. = ..()
	var/state = airframe_state()
	for(var/obj/item/blackfoot_module/module in list(engine, sensors, primary))
		if(module.overlay_prefix)
			var/mutable_appearance/mount = mutable_appearance(icon, "[module.overlay_prefix]_[state]")
			// The north-facing tubes already meet the wing. Align the other
			// views with the pylons without moving the radar or thrusters.
			if(module == primary)
				switch(dir)
					if(SOUTH)
						mount.pixel_y = 4
					if(EAST, WEST)
						mount.pixel_y = 3
			. += mount
	if(flight_state == BF_CRASHING)
		// Flames are part of the rotating hull; smoke is left behind in the air.
		for(var/side in list(-1, 1))
			var/mutable_appearance/flames = mutable_appearance('icons/mob/OnFire.dmi', "Generic_mob_burning")
			flames.pixel_x = 64 + (dir & (NORTH|SOUTH) ? 32 * side : 0)
			flames.pixel_y = 64 + (dir & (EAST|WEST) ? 24 * side : 0)
			. += flames
	else if(flight_state != BF_WRECK)
		. += mutable_appearance(icon, "[state]_lights")
	if((airborne() && flight_state != BF_CRASHING) || flight_state == BF_TAKEOFF)
		. += mutable_appearance(icon, "[state]_thrust")
		. += mutable_appearance(icon, "fan-overlay")
	if(flight_state == BF_CRASHING || flight_state == BF_WRECK || obj_integrity < max_integrity * 0.5)
		. += mutable_appearance(icon, "damage")
	if(tug)
		. += mutable_appearance(icon, "tug_underlay")

/obj/vehicle/sealed/blackfoot/proc/set_flight_state(new_state)
	flight_state = new_state
	if(cabin?.indicator)
		cabin.indicator.icon_state = (flight_state == BF_TAKEOFF || flight_state == BF_LANDING) ? "indicator_landing" : (airborne() ? "indicator_flight" : "indicator_landed")
	retract_line()
	QDEL_NULL(wash)
	if(!airborne())
		QDEL_NULL(shadow)
		targeting = FALSE
	if(airborne() || flight_state == BF_IDLE || flight_state == BF_TAKEOFF)
		START_PROCESSING(SSfastprocess, src)
	else
		STOP_PROCESSING(SSfastprocess, src)
		set_sensor(null)
	update_appearance()
	update_shadow()
	refresh_controls()
	// Animate the sprite independently of the 3x3 collision footprint.
	animate(src)
	pixel_z = 0
	switch(flight_state)
		if(BF_TAKEOFF)
			animate(src, pixel_z = 10, time = 7 SECONDS, delay = 14 SECONDS, easing = SINE_EASING)
		if(BF_HOVER)
			pixel_z = 10
			animate(src, pixel_z = 14, time = 1 SECONDS, loop = -1, easing = SINE_EASING)
			animate(pixel_z = 10, time = 1 SECONDS, easing = SINE_EASING)
		if(BF_FLIGHT)
			pixel_z = 10
		if(BF_LANDING)
			pixel_z = 10
			animate(src, pixel_z = 0, time = 18 SECONDS, easing = SINE_EASING)
	for(var/mob/crew AS in occupants)
		to_chat(crew, span_notice("Blackfoot: [flight_state]."))

/// Check the whole 3x3 footprint, including intermediate floors and the touchdown surface.
/obj/vehicle/sealed/blackfoot/proc/landing_site(turf/column)
	var/turf/site = overhead_impact_turf(column)
	if(!site || !is_ground_level(site.z) || site.x < 2 || site.y < 2 || site.x >= world.maxx || site.y >= world.maxy)
		return
	for(var/turf/tile in RANGE_TURFS(1, site))
		var/area/zone = get_area(tile)
		if(tile.density || isgroundlessturf(tile) || zone.ceiling >= CEILING_METAL || overhead_impact_turf(tile) != tile)
			return
		var/turf/check = tile
		while(check)
			for(var/atom/movable/blocker in check)
				if(blocker.density && blocker != src && blocker != hitbox && !isobserver(blocker) && !(blocker in hitbox.tank_desants))
					return
			check = GET_TURF_ABOVE(check)
	return site

/obj/vehicle/sealed/blackfoot/proc/toggle_altitude(mob/living/pilot)
	if(!pilot_ready(pilot) || !(flight_state in list(BF_IDLE, BF_HOVER)) || !engine || !fuel)
		return
	var/turf/site = landing_site(get_turf(src))
	if(!site || (flight_state == BF_IDLE && site != loc))
		to_chat(pilot, span_warning("A clear, level 3×3 landing zone with open sky is required."))
		return
	var/taking_off = flight_state == BF_IDLE
	set_flight_state(taking_off ? BF_TAKEOFF : BF_LANDING)
	wash = new(site)
	playsound(site, taking_off ? 'sound/vehicles/vtol/takeoff.ogg' : 'sound/vehicles/vtol/landing.ogg', 60)
	addtimer(CALLBACK(src, PROC_REF(finish_altitude), site, taking_off), taking_off ? 21 SECONDS : 18 SECONDS)

/obj/vehicle/sealed/blackfoot/proc/finish_altitude(turf/site, taking_off)
	if(flight_state != (taking_off ? BF_TAKEOFF : BF_LANDING))
		return
	if(!site || landing_site(get_turf(src)) != site || !engine || !fuel)
		set_flight_state(taking_off ? BF_IDLE : BF_HOVER)
		return
	playsound(site, 'sound/vehicles/vtol/mechanical.ogg', 55)
	if(taking_off)
		pass_flags |= Z_FLYING
		hitbox.pass_flags |= Z_FLYING
		density = FALSE
		hitbox.density = FALSE
		forceMove(get_highest_turf(site))
		set_flight_state(BF_HOVER)
	else
		forceMove(site)
		density = TRUE
		hitbox.density = TRUE
		pass_flags &= ~Z_FLYING
		hitbox.pass_flags &= ~Z_FLYING
		set_flight_state(BF_DEPLOYED)
	for(var/mob/crew AS in occupants)
		crew.reset_perspective(src)

/obj/vehicle/sealed/blackfoot/relaymove(mob/living/user, direction)
	if(!pilot_ready(user))
		return FALSE
	if(direction == UP || direction == DOWN)
		return change_altitude(user, direction)
	if(!(direction in GLOB.cardinals))
		return FALSE
	if(flight_state == BF_STOWED || flight_state == BF_DEPLOYED || flight_state == BF_IDLE)
		var/turf/destination = get_step(src, direction)
		if(world.time < lastmove || !destination || destination.x <= 1 || destination.y <= 1 || destination.x >= world.maxx || destination.y >= world.maxy)
			return FALSE
		for(var/turf/tile in RANGE_TURFS(1, destination))
			if(tile.density || isgroundlessturf(tile) || isspaceturf(tile))
				return FALSE
			for(var/atom/movable/blocker in tile)
				if(blocker.density && blocker != hitbox && blocker != src && !(blocker in hitbox.tank_desants))
					return FALSE
		setDir(direction)
		lastmove = world.time + (tug ? 0.7 SECONDS : 1 SECONDS)
		forceMove(destination)
		return TRUE
	if(flight_state == BF_FLIGHT)
		if(world.time < next_turn || direction == REVERSE_DIR(dir))
			return FALSE
		next_turn = world.time + 1 SECONDS
		setDir(direction)
		update_shadow()
		return TRUE
	if(flight_state == BF_HOVER)
		return fly_step(direction)
	return FALSE

/// Check the entire hull before moving. A lower flight level must stay clear of buildings.
/obj/vehicle/sealed/blackfoot/proc/clear_airspace(turf/destination, vertical_dir = NONE)
	if(!destination || destination.x <= 1 || destination.y <= 1 || destination.x >= world.maxx || destination.y >= world.maxy)
		return FALSE
	for(var/turf/tile in RANGE_TURFS(1, destination))
		var/area/zone = get_area(tile)
		var/turf/above = GET_TURF_ABOVE(tile)
		if(isspaceturf(tile) || zone.ceiling >= CEILING_UNDERGROUND || (tile.density && (above || GET_TURF_BELOW(tile))))
			return FALSE
		if(above && (!isopenspaceturf(above) || zone.ceiling >= CEILING_METAL))
			return FALSE
		if(vertical_dir)
			var/turf/origin = locate(tile.x, tile.y, z)
			if(get_step_multiz(origin, vertical_dir) != tile || !origin.zPassOut(vertical_dir) || !tile.zPassIn(vertical_dir))
				return FALSE
		if(above || vertical_dir)
			for(var/obj/blocker in tile)
				if(blocker.density && blocker != hitbox && blocker != src)
					return FALSE
		for(var/obj/hitbox/other in tile)
			if(other != hitbox && istype(other.root, /obj/vehicle/sealed/blackfoot))
				return FALSE
	return TRUE

/obj/vehicle/sealed/blackfoot/proc/change_altitude(mob/living/pilot, direction)
	if((flight_state != BF_HOVER && flight_state != BF_FLIGHT) || world.time < next_altitude_change)
		return FALSE
	var/turf/destination = get_step_multiz(src, direction)
	if(!clear_airspace(destination, direction))
		balloon_alert(pilot, "no clear flight level")
		return FALSE
	retract_line()
	next_altitude_change = world.time + 1 SECONDS
	forceMove(destination)
	for(var/mob/crew AS in occupants)
		crew.reset_perspective(src)
		balloon_alert(crew, "altitude: Z[z]")
	return TRUE

/obj/vehicle/sealed/blackfoot/proc/fly_step(direction)
	if(world.time < lastmove)
		return FALSE
	var/turf/destination = get_step(src, direction)
	if(!clear_airspace(destination))
		return FALSE
	retract_line()
	setDir(direction)
	var/step_delay = flight_state == BF_FLIGHT ? 2 : 4
	lastmove = world.time + step_delay
	set_glide_size(DELAY_TO_GLIDE_SIZE(step_delay))
	shadow?.set_glide_size(glide_size)
	forceMove(destination)
	return TRUE

/obj/vehicle/sealed/blackfoot/Moved(atom/old_loc, movement_dir, forced, list/old_locs)
	. = ..()
	update_shadow()

/obj/vehicle/sealed/blackfoot/proc/update_shadow()
	if(!airborne())
		return
	var/turf/surface = overhead_impact_turf(get_turf(src))
	if(!surface || surface == loc)
		QDEL_NULL(shadow)
		return
	if(!shadow)
		shadow = new(surface)
		shadow.aircraft = src
	else
		shadow.forceMove(surface)
	shadow.setDir(dir)
	shadow.icon_state = "[airframe_state()]_shadow"

/obj/vehicle/sealed/blackfoot/process(delta_time)
	if(flight_state == BF_CRASHING)
		process_crash()
		return
	if(flight_state == BF_FLIGHT && world.time >= lastmove && !fly_step(dir))
		set_flight_state(BF_HOVER)
	if(airborne())
		fuel = max(0, fuel - delta_time * (flight_state == BF_FLIGHT ? 1 : 3))
		if(!fuel || !engine)
			crash()
			return
	if(sensor_mode)
		battery = max(0, battery - delta_time)
		if(!battery)
			set_sensor(null)
	if(world.time >= next_sound)
		next_sound = world.time + 4 SECONDS
		playsound(loc, airborne() ? 'sound/vehicles/vtol/exteriorflight.ogg' : 'sound/vehicles/vtol/engineidle.ogg', 30)
		update_shadow()
		if(sensor_mode == "Radar")
			scan_contacts()
	if(world.time >= next_hud)
		next_hud = world.time + 1 SECONDS
		for(var/mob/crew AS in occupants)
			var/obj/structure/bed/chair/blackfoot/station = crew.buckled
			if(istype(station))
				station.refresh_hud()

/obj/vehicle/sealed/blackfoot/obj_destruction(damage_amount, damage_type, damage_flag)
	if(airborne())
		crash()
		return
	if(flight_state != BF_WRECK)
		wreck_vehicle()
		return
	return ..()

/obj/vehicle/sealed/blackfoot/ex_act(severity, direction)
	// The crash blast reaches both the hull and its multi-tile hitbox.
	if(flight_state == BF_WRECK && world.time < impact_time + 1 SECONDS)
		return
	take_damage(severity, BRUTE, BOMB, FALSE, direction)

/obj/vehicle/sealed/blackfoot/proc/crash()
	if(flight_state == BF_CRASHING)
		return
	targeting = FALSE
	set_sensor(null)
	// Changing state also invalidates a pending landing callback.
	set_flight_state(BF_CRASHING)
	next_drop = world.time + 3 SECONDS
	crash_turn = pick(-90, 90)
	drift_dir = pick(GLOB.cardinals)
	drift_remaining = rand(3, 5)
	next_crash_step = world.time + 0.4 SECONDS
	next_crash_alarm = world.time
	new /obj/effect/temp_visual/smoke/blackfoot(get_turf(src))
	to_chat(cabin?.occupants, span_userdanger("Engine failure! Brace for impact!"))
	var/turf/impact = overhead_impact_turf(get_turf(src)) || get_turf(src)
	impact.visible_message(span_userdanger("The Blackfoot is spinning out of control overhead! Get clear!"))
	playsound(src, 'sound/vehicles/vtol/engineshutdown.ogg', 85)

/obj/vehicle/sealed/blackfoot/proc/process_crash()
	if(world.time >= next_crash_alarm)
		// The crash OGG is 13.08 seconds; leave one tick so it finishes before replaying.
		next_crash_alarm = world.time + 13.1 SECONDS
		playsound(src, 'sound/vehicles/vtol/vtol_crash.ogg', 50)
	if(world.time >= next_crash_step)
		next_crash_step = world.time + 0.4 SECONDS
		// Rotate the directional hull, mounts and riders independently of momentum.
		setDir(turn(dir, crash_turn))
		shadow?.setDir(dir)
		new /obj/effect/temp_visual/smoke/blackfoot(get_turf(src))
		if(drift_remaining && world.time < next_drop)
			var/turf/destination = get_step(src, drift_dir)
			if(clear_airspace(destination))
				set_glide_size(DELAY_TO_GLIDE_SIZE(0.4 SECONDS))
				shadow?.set_glide_size(glide_size)
				forceMove(destination)
				drift_remaining--
			else
				drift_remaining = 0
			if(!drift_remaining)
				var/turf/site = overhead_impact_turf(get_turf(src))
				site?.visible_message(span_userdanger("The Blackfoot is falling here! Get clear!"))
	if(world.time < next_drop)
		return
	var/turf/impact = get_turf(src)
	if(isopenspaceturf(impact))
		var/turf/below = GET_TURF_BELOW(impact)
		if(below)
			forceMove(below)
			for(var/mob/crew AS in occupants)
				crew.reset_perspective(src)
			if(isopenspaceturf(below))
				next_drop = world.time + 0.7 SECONDS
				return
			impact = below
	playsound(impact, 'sound/effects/metal_crash.ogg', 90)
	wreck_vehicle()
	cell_explosion(impact, 400, 50)

/obj/vehicle/sealed/blackfoot/proc/wreck_vehicle()
	animate(src)
	transform = matrix()
	density = TRUE
	hitbox.density = TRUE
	pass_flags &= ~Z_FLYING
	hitbox.pass_flags &= ~Z_FLYING
	impact_time = world.time
	obj_integrity = max_integrity
	name = "wrecked [initial(name)]"
	color = "#888888"
	if(rear_open)
		toggle_ramp()
	set_flight_state(BF_WRECK)
	for(var/mob/passenger AS in cabin?.occupants)
		cabin.mob_leave(passenger)
	for(var/mob/living/rider AS in hitbox.tank_desants)
		hitbox.remove_desant(rider)
	wreck_smoke = new(src, /particles/tank_wreck_smoke)
	wreck_smoke.particles.position = list(80, 80, 0)
	QDEL_IN(wreck_smoke, 10 MINUTES)

/obj/vehicle/sealed/blackfoot/proc/repair_wreck(obj/item/stack/sheet/plasteel/sheets)
	if(flight_state != BF_WRECK || QDELETED(sheets) || !sheets.use(50))
		return FALSE
	QDEL_NULL(wreck_smoke)
	name = initial(name)
	color = initial(color)
	obj_integrity = 50
	set_flight_state(BF_STOWED)
	return TRUE

/obj/effect/temp_visual/smoke/blackfoot
	pass_flags = Z_FLYING
	layer = FLY_LAYER
	color = "#565656"

/obj/effect/temp_visual/smoke/blackfoot/Initialize(mapload)
	. = ..()
	pixel_x = rand(-24, 24)
	pixel_y = rand(-12, 12)
	animate(src, pixel_x = pixel_x + rand(-16, 16), pixel_y = pixel_y + 36, transform = matrix().Scale(2), alpha = 0, time = duration)

/obj/vehicle/sealed/blackfoot/projectile_hit(atom/movable/projectile/proj, cardinal_move, uncrossing)
	if(proj.shot_from == src || is_occupant(proj.firer))
		return FALSE
	if(proj.original_target == src)
		return TRUE
	return ..()

/obj/blackfoot_shadow
	name = "Blackfoot shadow"
	desc = "Shoot the shadow to hit the aircraft overhead."
	icon = 'icons/obj/vehicles/blackfoot.dmi'
	icon_state = "vtol_shadow"
	pixel_x = -64
	pixel_y = -64
	anchored = TRUE
	obj_flags = CAN_BE_HIT
	resistance_flags = RESIST_ALL
	var/obj/vehicle/sealed/blackfoot/aircraft

/obj/blackfoot_shadow/projectile_hit(atom/movable/projectile/proj, cardinal_move, uncrossing)
	return aircraft && proj.original_target == src && proj.shot_from != aircraft

/obj/blackfoot_shadow/bullet_act(atom/movable/projectile/proj)
	SHOULD_CALL_PARENT(FALSE)
	return aircraft?.bullet_act(proj)

/obj/blackfoot_shadow/Destroy()
	aircraft = null
	return ..()

/obj/effect/blackfoot_wash
	icon = 'icons/obj/vehicles/blackfoot.dmi'
	icon_state = "downwash"
	pixel_x = -64
	pixel_y = -64
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT

/obj/vehicle/sealed/blackfoot/generate_actions()
	initialize_controller_action_type(/datum/action/vehicle/blackfoot/stow, VEHICLE_CONTROL_DRIVE)
	initialize_controller_action_type(/datum/action/vehicle/blackfoot/engines, VEHICLE_CONTROL_DRIVE)
	initialize_controller_action_type(/datum/action/vehicle/blackfoot/takeoff, VEHICLE_CONTROL_DRIVE)
	initialize_controller_action_type(/datum/action/vehicle/blackfoot/flight, VEHICLE_CONTROL_DRIVE)
	initialize_controller_action_type(/datum/action/vehicle/blackfoot/land, VEHICLE_CONTROL_DRIVE)
	initialize_controller_action_type(/datum/action/vehicle/blackfoot/targeting, VEHICLE_CONTROL_DRIVE)
	initialize_controller_action_type(/datum/action/vehicle/blackfoot/radar, VEHICLE_CONTROL_DRIVE)
	initialize_controller_action_type(/datum/action/vehicle/blackfoot/nightvision, VEHICLE_CONTROL_DRIVE)
	initialize_controller_action_type(/datum/action/vehicle/blackfoot/disconnect, VEHICLE_CONTROL_DRIVE)
	initialize_controller_action_type(/datum/action/vehicle/blackfoot, VEHICLE_CONTROL_DRIVE)
	initialize_controller_action_type(/datum/action/vehicle/blackfoot/ramp, VEHICLE_CONTROL_EQUIPMENT)
	initialize_passenger_action_type(/datum/action/vehicle/blackfoot/unbuckle)

/obj/vehicle/sealed/blackfoot/proc/refresh_controls()
	for(var/mob/crew AS in occupants)
		var/obj/structure/bed/chair/blackfoot/station = crew.buckled
		if(!istype(station) || station.outboard)
			continue
		var/gunner = station.control == VEHICLE_CONTROL_EQUIPMENT
		var/armed = airborne() && flight_state != BF_CRASHING && (gunner ? rear_open : targeting)
		if(crew.client)
			if(armed)
				crew.client.mouse_pointer_icon = 'icons/obj/vehicles/blackfoot_cursor.dmi'
			else if(crew.client.mouse_pointer_icon == 'icons/obj/vehicles/blackfoot_cursor.dmi')
				crew.client.mouse_pointer_icon = initial(crew.client.mouse_pointer_icon)
		var/datum/action/button = crew.actions_by_path[gunner ? /datum/action/vehicle/blackfoot/ramp : /datum/action/vehicle/blackfoot/targeting]
		button?.set_toggle(gunner ? rear_open : armed)
		if(gunner)
			if(!armed)
				station.auto_target = null
			continue
		button = crew.actions_by_path[/datum/action/vehicle/blackfoot/flight]
		button?.set_toggle(flight_state == BF_FLIGHT)
		button = crew.actions_by_path[/datum/action/vehicle/blackfoot/radar]
		button?.set_toggle(sensor_mode == "Radar")
		button = crew.actions_by_path[/datum/action/vehicle/blackfoot/nightvision]
		button?.set_toggle(sensor_mode == "Night vision")

/datum/action/vehicle/blackfoot
	name = "Blackfoot flight controls"
	desc = "Rear ramp, rescue winch, aircraft status and flight commands."
	action_icon = 'icons/obj/vehicles/blackfoot_actions.dmi'
	action_icon_state = "rear-door"
	/// Direct buttons use the same validated commands as the flight menu.
	var/command
	var/reverse_command

/datum/action/vehicle/blackfoot/action_activate()
	var/obj/vehicle/sealed/blackfoot/craft = vehicle_target
	if(craft?.pilot_ready(owner))
		craft.controls(owner, command, reverse_command)

/datum/action/vehicle/blackfoot/stow
	name = "Deploy / stow wings"
	action_icon_state = "stow-mode-transition"
	command = "Deploy wings"
	reverse_command = "Stow wings"

/datum/action/vehicle/blackfoot/engines
	name = "Start / stop engines"
	action_icon_state = "engine-idle"
	command = "Start engines"
	reverse_command = "Stop engines"

/datum/action/vehicle/blackfoot/takeoff
	name = "Take off"
	action_icon_state = "takeoff"
	command = "Take off"

/datum/action/vehicle/blackfoot/land
	name = "Land"
	action_icon_state = "land"
	command = "Land"

/datum/action/vehicle/blackfoot/disconnect
	name = "Disconnect tug"
	action_icon_state = "tug-disconnect"
	command = "Disconnect tug"

/datum/action/vehicle/blackfoot/radar
	action_type = ACTION_TOGGLE
	name = "Toggle radar"
	action_icon_state = "radar-ping"
	command = "Radar"

/datum/action/vehicle/blackfoot/nightvision
	action_type = ACTION_TOGGLE
	name = "Toggle night vision"
	action_icon_state = "nightvision"
	command = "Night vision"

/datum/action/vehicle/blackfoot/unbuckle
	name = "Unbuckle from Blackfoot seat"
	action_icon_state = "pilot-unbuckle"

/datum/action/vehicle/blackfoot/unbuckle/action_activate()
	var/obj/structure/bed/chair/blackfoot/seat = owner?.buckled
	if(istype(seat) && seat.aircraft == vehicle_target && !owner.incapacitated())
		seat.user_unbuckle_mob(owner, owner)

/datum/action/vehicle/blackfoot/ramp
	name = "Open / close rear ramp"
	desc = "Open the ramp, then hold left click behind the aircraft to fire."
	action_type = ACTION_TOGGLE

/datum/action/vehicle/blackfoot/ramp/action_activate()
	var/obj/vehicle/sealed/blackfoot/craft = vehicle_target
	if(craft?.is_equipment_controller(owner) && !owner.incapacitated() && craft.flight_state != BF_CRASHING)
		craft.toggle_ramp()

/datum/action/vehicle/blackfoot/flight
	action_type = ACTION_TOGGLE
	name = "Toggle hover / forward flight"
	action_icon_state = "vtol-mode-transition"

/datum/action/vehicle/blackfoot/flight/action_activate()
	var/obj/vehicle/sealed/blackfoot/craft = vehicle_target
	if(!craft?.pilot_ready(owner) || !(craft.flight_state in list(BF_HOVER, BF_FLIGHT)))
		return
	craft.set_flight_state(craft.flight_state == BF_HOVER ? BF_FLIGHT : BF_HOVER)
	playsound(craft, 'sound/vehicles/vtol/flight_transition.ogg', 55)

/datum/action/vehicle/blackfoot/targeting
	action_type = ACTION_TOGGLE
	desc = "While airborne, enable targeting and left-click ahead to fire."
	name = "Toggle Blackfoot targeting"
	action_icon_state = "targeting-mode"

/datum/action/vehicle/blackfoot/targeting/action_activate()
	var/obj/vehicle/sealed/blackfoot/craft = vehicle_target
	if(!craft?.pilot_ready(owner))
		return
	if(!craft.airborne())
		to_chat(owner, span_warning("Take off before enabling targeting."))
		return
	craft.targeting = !craft.targeting
	craft.refresh_controls()
	to_chat(owner, span_notice("Primary targeting [craft.targeting ? "enabled" : "disabled"]."))

/obj/vehicle/sealed/blackfoot/proc/controls(mob/living/user, command, reverse_command)
	var/list/options = list("Toggle rear ramp")
	switch(flight_state)
		if(BF_STOWED)
			options += tug ? "Disconnect tug" : "Deploy wings"
		if(BF_DEPLOYED)
			options += list("Stow wings", "Start engines")
		if(BF_IDLE)
			options += list("Stop engines", "Take off")
		if(BF_HOVER)
			options += "Land"
			if(istype(bay, /obj/item/blackfoot_module/cabin/rescue))
				options += "Toggle winch"
	if(airborne() || flight_state == BF_IDLE)
		options += list("Radar", "Night vision", "Sensors off")
	var/current = flight_state
	var/choice = command
	if(!command)
		choice = tgui_input_list(user, "[current] | Fuel [round(fuel)] | Battery [round(battery)] | [sensor_mode || "Sensors off"] | [primary]: [primary?.rounds] | [bay]: [bay?.rounds]", name, options)
	else
		if(command == sensor_mode)
			choice = "Sensors off"
		else if(reverse_command && (reverse_command in options))
			choice = reverse_command
		if(!(choice in options))
			balloon_alert(user, "unavailable: [current]")
			return
	if(!choice || QDELETED(src) || !pilot_ready(user) || current != flight_state)
		return
	playsound(cabin.aisle, 'sound/vehicles/vtol/buttonpress.ogg', 30)
	switch(choice)
		if("Disconnect tug")
			var/turf/park = get_step(get_step(src, dir), dir)
			if(tug && park && !is_blocked_turf(park) && !isgroundlessturf(park))
				tug.forceMove(park)
				tug = null
				update_appearance()
		if("Deploy wings", "Stow wings")
			if(tug)
				return
			set_flight_state(current == BF_STOWED ? BF_DEPLOYED : BF_STOWED)
			playsound(src, 'sound/vehicles/vtol/mechanical.ogg', 45)
		if("Start engines", "Stop engines")
			if(!engine || !fuel)
				return
			set_flight_state(current == BF_IDLE ? BF_DEPLOYED : BF_IDLE)
			playsound(src, current == BF_IDLE ? 'sound/vehicles/vtol/engineshutdown.ogg' : 'sound/vehicles/vtol/enginestartup.ogg', 55)
		if("Take off", "Land")
			toggle_altitude(user)
		if("Toggle rear ramp")
			toggle_ramp()
		if("Toggle winch")
			if(line)
				retract_line()
			else
				deploy_line()
		if("Radar", "Night vision")
			if(sensors && battery)
				set_sensor(choice)
		if("Sensors off")
			set_sensor(null)

/obj/vehicle/sealed/blackfoot/proc/set_sensor(mode)
	QDEL_LIST(radar_blips)
	radar_blips = list()
	for(var/mob/living/pilot AS in return_drivers())
		if(sensor_mode == "Night vision")
			REMOVE_TRAIT(pilot, TRAIT_SEE_IN_DARK, REF(src))
		if(mode == "Night vision")
			ADD_TRAIT(pilot, TRAIT_SEE_IN_DARK, REF(src))
		pilot.update_sight()
	sensor_mode = mode
	refresh_controls()

/obj/vehicle/sealed/blackfoot/proc/scan_contacts()
	QDEL_LIST(radar_blips)
	radar_blips = list()
	for(var/mob/living/carbon/xenomorph/contact AS in GLOB.alive_xeno_list)
		if(!isturf(contact.loc) || !is_on_connected_level(src, contact) || (contact.x - x) ** 2 + (contact.y - y) ** 2 > 45 ** 2)
			continue
		var/obj/effect/blackfoot_contact/blip = new(contact.loc)
		radar_blips += blip
		SSminimaps.add_marker(blip, MINIMAP_FLAG_MARINE, image('icons/UI_icons/map_blips.dmi', null, "xenominion", MINIMAP_BLIPS_LAYER))
		if(length(radar_blips) >= 12)
			break
	for(var/mob/pilot AS in return_drivers())
		pilot.playsound_local(get_turf(pilot), 'sound/vehicles/vtol/radaractive.ogg', 20)

/obj/effect/blackfoot_contact
	name = "AQ-133 radar contact"
	invisibility = INVISIBILITY_ABSTRACT
	anchored = TRUE
	pass_flags = Z_FLYING
