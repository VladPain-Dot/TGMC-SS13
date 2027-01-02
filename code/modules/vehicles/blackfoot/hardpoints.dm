/obj/structure/blackfoot_tug
	name = "UG8 aerospace tug"
	desc = "Drag onto a stowed Blackfoot to increase taxi speed."
	icon = 'icons/obj/vehicles/blackfoot_tug.dmi'
	icon_state = "aerospace-tug"
	pixel_x = -16
	density = TRUE
	anchored = FALSE

/obj/item/blackfoot_module
	name = "Blackfoot hardpoint"
	icon = 'icons/obj/vehicles/blackfoot_hardpoints.dmi'
	w_class = WEIGHT_CLASS_HUGE
	var/overlay_prefix
	var/ammo_type
	var/rounds = 0
	var/fire_delay = 0
	var/next_shot = 0
	var/pack_type

/obj/item/blackfoot_module/engine
	name = "Blackfoot tilt-jet thrusters"
	icon_state = "engines"
	overlay_prefix = "engines"

/obj/item/blackfoot_module/sensors
	name = "AQ-133 acquisition system"
	icon_state = "radar"
	overlay_prefix = "radar"

/obj/item/blackfoot_module/primary
	name = "AG-66/L Chimera launchers"
	icon_state = "launchers"
	overlay_prefix = "launchers"
	ammo_type = /datum/ammo/grenade_container/agls37/blackfoot_star
	rounds = 5
	fire_delay = 10 SECONDS
	pack_type = /obj/item/blackfoot_ammo

/datum/ammo/grenade_container/agls37/blackfoot_star/drop_nade(turf/target_turf)
	new /obj/effect/temp_visual/above_flare(target_turf)

/obj/item/blackfoot_module/primary/rocket
	name = "AG-66/L Chimera WP rocket launchers"
	icon_state = "rocket_launchers"
	overlay_prefix = "rocket_launchers"
	ammo_type = /datum/ammo/rocket/wp
	rounds = 4
	fire_delay = 5 SECONDS
	pack_type = /obj/item/blackfoot_ammo/rocket

/obj/item/blackfoot_module/primary/flak
	name = "AC4-E Chimera flak autocannon"
	icon_state = "chimera_autocannon"
	overlay_prefix = "chimera_autocannon"
	ammo_type = /datum/ammo/bullet/tank_autocannon/blackfoot
	rounds = 30
	fire_delay = 1 SECONDS
	pack_type = /obj/item/blackfoot_ammo/flak

/datum/ammo/bullet/tank_autocannon/blackfoot
	name = "AC4-E flak"
	icon_state = "autocannon"
	shell_speed = 1
	ammo_behavior_flags = AMMO_BALLISTIC|AMMO_TARGET_TURF|AMMO_LEAVE_TURF

// Show each segment from below only after the actual round has reached it.
/datum/ammo/bullet/tank_autocannon/blackfoot/on_leave_turf(turf/target_turf, atom/movable/projectile/proj)
	if(!proj.air_to_ground || !isopenspaceturf(target_turf))
		return
	var/turf/surface = overhead_impact_turf(target_turf)
	if(surface && surface.z < target_turf.z)
		new /obj/effect/temp_visual/blackfoot_tracer(surface, proj.dir_angle)

/obj/effect/temp_visual/blackfoot_tracer
	name = "AC4-E tracer"
	icon = 'icons/obj/items/projectiles.dmi'
	icon_state = "autocannon"
	randomdir = FALSE
	layer = FLY_LAYER
	duration = 0.2 SECONDS

/obj/effect/temp_visual/blackfoot_tracer/Initialize(mapload, angle)
	. = ..()
	transform = matrix().Turn(angle)
	add_overlay(emissive_appearance(icon, icon_state, src, layer, reset_transform = FALSE))
	animate(src, pixel_x = 32 * sin(angle), pixel_y = 32 * cos(angle), time = 0.1 SECONDS)
	animate(alpha = 0, time = 0.1 SECONDS)

/datum/ammo/bullet/tank_autocannon/blackfoot/do_at_max_range(turf/target_turf, atom/movable/projectile/proj)
	cell_explosion(target_turf, 55, 35)

/datum/ammo/bullet/tank_autocannon/blackfoot/on_hit_mob(mob/target_mob, atom/movable/projectile/proj)
	cell_explosion(get_turf(target_mob), 55, 35)

/datum/ammo/bullet/tank_autocannon/blackfoot/on_hit_obj(obj/target_object, atom/movable/projectile/proj)
	cell_explosion(get_turf(target_object), 55, 35)

/datum/ammo/bullet/tank_autocannon/blackfoot/on_hit_turf(turf/target_turf, atom/movable/projectile/proj)
	cell_explosion(target_turf, 55, 35)

/obj/item/blackfoot_module/cabin
	name = "M866 Hornet door gun"
	icon_state = "doorgun-module"
	overlay_prefix = "doorgun"
	ammo_type = /datum/ammo/grenade_container/agls37/blackfoot_hornet
	rounds = 10
	fire_delay = 0.6 SECONDS
	pack_type = /obj/item/blackfoot_ammo/hornet

/datum/ammo/grenade_container/agls37/blackfoot_hornet/drop_nade(turf/target_turf)
	for(var/i in 0 to 14)
		var/atom/movable/projectile/shard = new(target_turf)
		shard.generate_bullet(/datum/ammo/bullet/minigun/blackfoot/hornet)
		shard.fire_at(null, null, target_turf, 5, shard.projectile_speed, i * 24)

/datum/ammo/bullet/minigun/blackfoot/hornet
	name = "Hornet fragment"
	damage = 10
	max_range = 5

/obj/item/blackfoot_module/cabin/minigun
	name = "M866 door minigun"
	icon_state = "doorgun-mini-module"
	ammo_type = /datum/ammo/bullet/minigun/blackfoot
	rounds = 100
	fire_delay = 0.2 SECONDS
	pack_type = /obj/item/blackfoot_ammo/minigun

/datum/ammo/bullet/minigun/blackfoot
	name = "M866 holotarget round"
	damage = 25
	damage_falloff = 0
	max_range = 12

/datum/ammo/bullet/minigun/blackfoot/on_hit_mob(mob/target_mob, atom/movable/projectile/proj)
	. = ..()
	if(isliving(target_mob))
		target_mob.AddComponent(/datum/component/blackfoot_mark)

/// Short-lived bonus for follow-up shots. Repeated hits refresh one mark.
/datum/component/blackfoot_mark
	dupe_mode = COMPONENT_DUPE_UNIQUE
	var/bonus = 0

/datum/component/blackfoot_mark/Initialize()
	if(!isliving(parent))
		return COMPONENT_INCOMPATIBLE
	RegisterSignal(parent, COMSIG_ATOM_BULLET_ACT, PROC_REF(amplify))

/datum/component/blackfoot_mark/proc/amplify(mob/living/target, atom/movable/projectile/shot)
	SIGNAL_HANDLER
	if(!(shot.ammo.ammo_behavior_flags & AMMO_BALLISTIC))
		return
	shot.damage += bonus
	if(istype(shot.ammo, /datum/ammo/bullet/minigun/blackfoot))
		bonus = min(10, bonus + 2)
		addtimer(CALLBACK(src, PROC_REF(expire)), 3 SECONDS, TIMER_UNIQUE|TIMER_OVERRIDE)

/datum/component/blackfoot_mark/proc/expire()
	qdel(src)

/obj/item/blackfoot_module/cabin/transport
	name = "Blackfoot transport firing bars"
	icon_state = "transport-module"
	overlay_prefix = null
	ammo_type = null
	pack_type = null
	rounds = 0

/obj/item/blackfoot_module/cabin/rescue
	name = "Blackfoot pararescue bay"
	/// Refitting the module must not replenish the dispensers.
	var/list/stock = list("east" = 8, "west" = 8)
	icon_state = "pararescue-module"
	overlay_prefix = "para"
	ammo_type = null
	pack_type = null
	rounds = 0

/obj/item/blackfoot_ammo
	name = "Chimera star shell packet"
	icon = 'icons/obj/vehicles/blackfoot_peripherals.dmi'
	icon_state = "chimera-ammo"
	w_class = WEIGHT_CLASS_BULKY

/obj/item/blackfoot_ammo/he
	name = "Chimera HE packet"

/obj/item/blackfoot_ammo/rocket
	name = "Chimera WP rocket packet"
	icon_state = "chimera-rocket-ammo"

/obj/item/blackfoot_ammo/flak
	name = "AC4-E autocannon packet"
	icon_state = "chimera-autocannon-ammo"

/obj/item/blackfoot_ammo/hornet
	name = "M866 Hornet belt"
	icon_state = "doorgun-ammo"

/obj/item/blackfoot_ammo/minigun
	name = "M866 minigun belt"
	icon_state = "doorgun-holo-ammo"

/obj/vehicle/sealed/blackfoot/examine(mob/user)
	. = ..()
	if(flight_state == BF_WRECK)
		. += span_warning("Critical structural damage. Reinforce the hull with 50 plasteel sheets before welding.")
		return
	. += "State: [flight_state]. Fuel [round(fuel)]/600, battery [round(battery)]/600."
	. += "[engine], [sensors], [primary] ([primary?.rounds]), [bay] ([bay?.rounds])."
	. += "Use a replacement hardpoint on the empty stowed aircraft to refit it. Use a matching ammo packet to reload."

/obj/vehicle/sealed/blackfoot/welder_act(mob/living/user, obj/item/I)
	if(!airborne() && flight_state != BF_WRECK)
		return welder_repair_act(user, I, 35, 2 SECONDS, fuel_req = 1)

/obj/vehicle/sealed/blackfoot/attack_hand(mob/living/user)
	if(!airborne())
		var/obj/structure/blackfoot_pad/pad = locate() in loc
		if(pad)
			pad.attack_hand(user)
			return
	return ..()

/obj/vehicle/sealed/blackfoot/attackby(obj/item/I, mob/user, params)
	if(flight_state == BF_WRECK)
		if(!istype(I, /obj/item/stack/sheet/plasteel))
			return ..()
		var/obj/item/stack/sheet/plasteel/sheets = I
		if(sheets.get_amount() < 50)
			balloon_alert(user, "need 50 plasteel sheets")
			return TRUE
		var/skill = user.skills.getRating(SKILL_ENGINEER)
		var/repair_time = 30 SECONDS - 2 SECONDS * skill
		if(skill < SKILL_ENGINEER_PLASTEEL && !do_after(user, repair_time, NONE, src, BUSY_ICON_UNSKILLED))
			return TRUE
		balloon_alert_to_viewers("reinforcing the hull...")
		if(do_after(user, repair_time, NONE, src, BUSY_ICON_BUILD) && repair_wreck(sheets))
			balloon_alert_to_viewers("hull reinforced")
		return TRUE
	if(istype(I, /obj/item/blackfoot_ammo))
		if(!airborne())
			reload_mount(I, user)
		return TRUE
	if(!istype(I, /obj/item/blackfoot_module))
		return ..()
	if(flight_state != BF_STOWED || !cabin?.aisle || length(cabin.occupants))
		to_chat(user, span_warning("Stow the aircraft and empty the cabin first."))
		return TRUE
	if(!user.transferItemToLoc(I, src))
		return TRUE
	var/obj/item/blackfoot_module/old
	if(istype(I, /obj/item/blackfoot_module/engine))
		old = engine
		engine = I
	else if(istype(I, /obj/item/blackfoot_module/sensors))
		old = sensors
		sensors = I
	else if(istype(I, /obj/item/blackfoot_module/primary))
		old = primary
		primary = I
	else if(istype(I, /obj/item/blackfoot_module/cabin))
		old = bay
		bay = I
		cabin.refit()
	else
		I.forceMove(get_turf(user))
	old?.forceMove(get_turf(user))
	update_appearance()
	return TRUE

/obj/vehicle/sealed/blackfoot/proc/reload_mount(obj/item/blackfoot_ammo/pack, mob/user)
	for(var/obj/item/blackfoot_module/module in list(primary, bay))
		var/chimera = module.type == /obj/item/blackfoot_module/primary
		var/he = pack.type == /obj/item/blackfoot_ammo/he
		if(module.pack_type != pack.type && !(chimera && he))
			continue
		if(module.rounds >= initial(module.rounds) && !(chimera && he != (module.ammo_type == /datum/ammo/grenade_container/agls37)))
			continue
		if(!user.transferItemToLoc(pack, src))
			return
		if(chimera)
			module.ammo_type = he ? /datum/ammo/grenade_container/agls37 : /datum/ammo/grenade_container/agls37/blackfoot_star
		module.rounds = initial(module.rounds)
		qdel(pack)
		to_chat(user, span_notice("Reloaded [module]."))
		return
	to_chat(user, span_warning("No compatible mount needs ammunition."))

/obj/structure/bed/chair/blackfoot/attackby(obj/item/I, mob/user, params)
	if(istype(I, /obj/item/blackfoot_ammo))
		aircraft.reload_mount(I, user)
		return TRUE
	return ..()

/obj/structure/bed/chair/blackfoot/proc/fire_mount(mob/living/user, atom/target, location, control_name, params)
	SIGNAL_HANDLER
	if(user.buckled != src || user.incapacitated() || !aircraft.airborne() || aircraft.flight_state == BF_CRASHING)
		return
	var/list/modifiers = params2list(params)
	if((modifiers[BUTTON] ? modifiers[BUTTON] != LEFT_CLICK : !modifiers[LEFT_CLICK]) || modifiers[SHIFT_CLICK] || modifiers["ctrl"])
		return
	target = mount_target(user, target, modifiers)
	if(!target)
		return
	if(control == VEHICLE_CONTROL_DRIVE)
		if(!aircraft.targeting || !aircraft.pilot_ready(user))
			return
		aircraft.shoot(user, target, aircraft.primary, aircraft.dir)
	else if(aircraft.rear_open)
		if(!auto_target)
			auto_target = target
			fire_burst(user)
	else
		to_chat(user, span_warning("Use the rear-door button to open the ramp first."))
	return COMSIG_MOB_CLICK_CANCELED

// The crew's physical turf is in the cabin reservation, far from the camera.
/obj/structure/bed/chair/blackfoot/proc/mount_target(mob/user, atom/target, list/modifiers)
	if(istype(target, /atom/movable/screen/click_catcher) || istype(target, /atom/movable/render_plane_relay) || istype(target, /atom/movable/screen/plane_master) || istype(target, /obj/effect/abstract/z_holder))
		return params2turf(modifiers["screen-loc"], get_turf(aircraft), user.client)
	if(istype(target, /atom/movable/screen) || (!isturf(target) && !isturf(target?.loc)))
		return
	return target

/obj/structure/bed/chair/blackfoot/proc/release_trigger()
	SIGNAL_HANDLER
	auto_target = null

/obj/structure/bed/chair/blackfoot/proc/track_target(mob/user, atom/old_target, atom/new_target, old_location, new_location, old_control, new_control, params)
	SIGNAL_HANDLER
	if(auto_target)
		auto_target = mount_target(user, new_target, params2list(params))

/obj/structure/bed/chair/blackfoot/proc/fire_burst(mob/living/user)
	if(QDELETED(user) || user.buckled != src || user.incapacitated() || QDELETED(auto_target) || !aircraft?.rear_open || !aircraft.airborne() || aircraft.flight_state == BF_CRASHING)
		auto_target = null
		return
	if(!aircraft.shoot(user, auto_target, aircraft.bay, REVERSE_DIR(aircraft.dir)))
		auto_target = null
		return
	if(!aircraft.bay.rounds)
		auto_target = null
		return
	addtimer(CALLBACK(src, PROC_REF(fire_burst), user), aircraft.bay.fire_delay, TIMER_UNIQUE)

/obj/vehicle/sealed/blackfoot/proc/shot_destination(atom/target, heading)
	if(flight_state == BF_CRASHING)
		return
	var/turf/tile = get_turf(target)
	if(!tile || !is_on_connected_level(src, tile))
		return
	var/turf/projected = locate(tile.x, tile.y, z)
	if(get_dist(src, projected) < 3 || get_dist(src, projected) > 15 || (get_dir(src, projected) & REVERSE_DIR(heading)))
		return
	var/turf/surface = airstrike_surface(projected)
	if(!surface || (tile != surface && !isopenspaceturf(tile)))
		return
	return tile == surface ? target : surface

/obj/vehicle/sealed/blackfoot/proc/shoot(mob/living/user, atom/target, obj/item/blackfoot_module/mount, heading)
	if(!mount?.ammo_type || !airborne())
		return
	if(world.time < mount.next_shot)
		balloon_alert(user, "cycling: [DisplayTimeText(mount.next_shot - world.time)]")
		return
	var/atom/aim = shot_destination(target, heading)
	var/datum/ammo/ammo = GLOB.ammo_list[mount.ammo_type]
	if(!aim || !ammo || get_dist(src, locate(aim.x, aim.y, z)) > ammo.max_range)
		to_chat(user, span_warning("Aim at an exposed surface 3–[min(15, ammo?.max_range)] tiles [mount == primary ? "ahead of" : "behind"] the Blackfoot."))
		return
	if(!mount.rounds)
		to_chat(user, span_warning("[mount] is empty."))
		return
	mount.next_shot = world.time + mount.fire_delay
	mount.rounds--
	var/turf/muzzle = get_step(src, heading)
	var/atom/movable/projectile/shot = new(muzzle)
	shot.generate_bullet(mount.ammo_type)
	shot.air_to_ground = TRUE
	playsound(muzzle, mount == primary ? 'sound/vehicles/vtol/launcher.ogg' : 'sound/vehicles/vtol/doorgun.ogg', 65)
	shot.fire_at(aim, user, src, shot.ammo.max_range, shot.projectile_speed, loc_override = muzzle)
	to_chat(user, span_notice("[mount]: [mount.rounds] remaining."))
	return TRUE

/obj/structure/blackfoot_pad
	name = "M9AB Blackfoot landing pad"
	desc = "Click to start or stop refuelling and charging a parked Blackfoot."
	icon = 'icons/obj/vehicles/blackfoot_landing_pad.dmi'
	icon_state = "pad"
	anchored = TRUE
	density = FALSE
	pixel_x = -32
	pixel_y = -32
	layer = ABOVE_NORMAL_TURF_LAYER
	var/obj/vehicle/sealed/blackfoot/parked

/obj/structure/blackfoot_pad/attack_hand(mob/living/user)
	if(parked)
		parked = null
		STOP_PROCESSING(SSobj, src)
		to_chat(user, span_notice("Blackfoot service stopped."))
		return
	parked = locate() in loc
	if(parked)
		START_PROCESSING(SSobj, src)
		to_chat(user, span_notice("Refuelling and charging the Blackfoot."))

/obj/structure/blackfoot_pad/process(delta_time)
	if(QDELETED(parked) || parked.loc != loc || parked.airborne() || parked.flight_state == BF_WRECK || (parked.fuel >= 600 && parked.battery >= 600))
		parked = null
		return PROCESS_KILL
	parked.fuel = min(600, parked.fuel + delta_time * 5)
	parked.battery = min(600, parked.battery + delta_time * 5)

/obj/structure/blackfoot_pad/Destroy()
	STOP_PROCESSING(SSobj, src)
	parked = null
	return ..()

#undef BF_STOWED
#undef BF_DEPLOYED
#undef BF_IDLE
#undef BF_TAKEOFF
#undef BF_HOVER
#undef BF_FLIGHT
#undef BF_LANDING
#undef BF_CRASHING
#undef BF_WRECK
