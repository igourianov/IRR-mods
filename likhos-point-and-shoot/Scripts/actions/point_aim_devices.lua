-- actions/point_aim_devices.lua : each gun's selection in the Tactical Device menu, and switching a selection by point aim, however the aim was started, by Tactical Device's tap and by the White Light key (docs/solutions/white-light-bind.md).
--
-- Each attachment has one button. Switching a selection on lights it and turns the same attachment's other devices off, switching it off turns the attachment off. Other attachments are left alone.
-- Whether a selection is on is read off its devices, so it doesn't matter which key lit them.
-- Holds no UObject between ticks.

local log     = require("lib.log")
local util    = require("lib.util")
local config  = require("config")
local player  = require("core.player")
local devices = require("actions.devices")

local M = {}

-- Device types as the kind and vision devices.pick takes.
local WHITE_LIGHT = { "light", "visible" }
local VIS_LASER   = { "laser", "visible" }
local IR_LASER    = { "laser", "ir" }
local IR_LIGHT    = { "light", "ir" }

--- The selection the White Light key works, whatever the gun has selected.
M.WHITE_LIGHT = { key = "white_light", label = "White Light", types = { WHITE_LIGHT } }

--- The selections in menu order, each with the device types it lights, the rarest first: the others must sit on the same attachment as it.
--- One thumb button works one of them, as on a real gun with the laser unit's preset modes.
M.SELECTIONS = {
	M.WHITE_LIGHT,
	{ key = "vis_laser",   label = "Vis Laser",        types = { VIS_LASER } },
	{ key = "ir_laser",    label = "IR Laser",         types = { IR_LASER } },
	{ key = "ir_dual",     label = "IR Laser + Light", types = { IR_LIGHT, IR_LASER } },
}

-- Weapon key -> its entry of M.SELECTIONS. A weapon with none selected has no entry. Session only: level loads leave it alone.
local selected = {}

--- The weapon's item UID as a string, which names the weapon across level loads, unlike its full name.
local function weapon_key(wc)
	local item = player.item(wc:GetOwner())
	if not item then error("weapon item not found") end
	local uid = item.ItemUID
	return ("%d-%d-%d-%d"):format(uid.A, uid.B, uid.C, uid.D)
end

--- The devices on `wc` of the selection's types, all from the attachment carrying the first, and whether that attachment carries all of them.
--- One unit's mode switch works them together, so a second unit's device doesn't stand in.
local function find(wc, selection)
	local types = selection.types
	local first = devices.pick(wc, types[1][1], types[1][2])
	if not first then return {}, false end
	local found = { first }
	local owner = first:GetOwner():GetFullName()
	for i = 2, #types do
		local dev = devices.pick(wc, types[i][1], types[i][2], owner)
		if dev then found[#found + 1] = dev end
	end
	return found, #found == #types
end

--- The key of the weapon `wc` sits on, and each selection in menu order with its devices there, whether the weapon carries all of them and whether it is the weapon's selection.
---@return { selection: table, devices: UObject[], filled: boolean, selected: boolean }[], string
function M.slots(wc)
	local weapon = weapon_key(wc)
	local result = {}
	for i, s in ipairs(M.SELECTIONS) do
		local found, filled = find(wc, s)
		result[i] = { selection = s, devices = found, filled = filled, selected = selected[weapon] == s }
	end
	return result, weapon
end

--- The devices on `wc` of the weapon's own selection, none when it has no selection.
local function selected_devices(wc)
	local selection = selected[weapon_key(wc)]
	if not selection then return {} end
	return (find(wc, selection))
end

--- Whether `found` has devices and all of them are on.
local function lit(found)
	for _, dev in ipairs(found) do
		if not devices.is_on(dev) then return false end
	end
	return #found > 0
end

--- Light the devices `on` and turn off every other device on the attachments carrying `on` and `off`.
local function switch(wc, on, off)
	local wanted, owners = {}, {}
	for _, dev in ipairs(on) do
		wanted[dev:GetFullName()] = true
		owners[dev:GetOwner():GetFullName()] = true
	end
	for _, dev in ipairs(off) do owners[dev:GetOwner():GetFullName()] = true end
	if not next(owners) then return end

	-- Collected before any switch, so a failed read leaves nothing half done.
	local all = {}
	wc.TacticalAttachments:ForEach(function(_, element)
		local dev = element:get()
		if util.valid(dev) and owners[dev:GetOwner():GetFullName()] then
			all[#all + 1] = { dev = dev, on = wanted[dev:GetFullName()] == true }
		end
	end)
	for _, entry in ipairs(all) do
		if devices.is_on(entry.dev) ~= entry.on then devices.set(entry.dev, entry.on) end
	end
end

--- Move the light from the weapon's `old` selection to its new one, if the weapon is equipped and the old one is on.
local function relight(weapon, old)
	local wc = player.weapon_component()
	if not (wc and weapon_key(wc) == weapon) then return end
	local found = find(wc, old)
	if lit(found) then switch(wc, selected_devices(wc), found) end
end

--- Make `selection` the selection of `weapon`, or clear it when it already is or `selection` is nil.
function M.select(weapon, selection)
	local old = selected[weapon]
	selected[weapon] = old ~= selection and selection or nil
	log.info("Device menu: weapon %s selection %s", weapon, selected[weapon] and selected[weapon].key or "none")
	if old then devices.try(relight, weapon, old) end
end

-- Full name of the weapon component point aim was last seen on, nil out of point aim. Tells the tick when point aim starts and ends.
local aimed = nil

local function update()
	local aiming = config.point_aim_devices and player.aiming()
	if not (aiming or aimed) then return end

	local wc = player.weapon_component()
	local weapon = wc and wc:GetFullName()
	-- The old weapon's devices are out of reach, so they stay as they are.
	if aimed ~= weapon then aimed = nil end

	-- The mode is sticky and stays on between aims.
	local point_aim = aiming and wc and wc.bIsPointSight
	if point_aim and not aimed then
		-- Set before the switch, so one that raises isn't retried every frame.
		aimed = weapon
		switch(wc, selected_devices(wc), {})
	elseif aimed and not point_aim then
		aimed = nil
		switch(wc, {}, selected_devices(wc))
	end
end

--- Follow the player's point aim and weapon changes. Game thread, every tick.
function M.tick()
	devices.try(update)
end

local function toggle(selection)
	local wc = player.weapon_component()
	if not wc then
		log.debug("Tactical devices: no pawn or equipped weapon right now")
		return nil
	end
	local found = selection and find(wc, selection) or selected_devices(wc)
	if #found == 0 then
		log.debug("Tactical devices: %s", selection and "no " .. selection.label .. " on this weapon" or "nothing selected on this weapon, or none of its devices on it")
		return nil
	end
	if lit(found) then
		switch(wc, {}, found)
		return nil
	end
	switch(wc, found, {})
	return wc:GetFullName()
end

--- Switch `selection` on the equipped weapon off when it is on, on otherwise. Without `selection`, the weapon's own.
---@return string? # full name of the weapon component when this call lit the selection, nil otherwise
function M.toggle(selection)
	return devices.try(toggle, selection)
end

local function turn_off(selection, weapon)
	local wc = player.weapon_component()
	if wc and wc:GetFullName() == weapon then switch(wc, {}, (find(wc, selection))) end
end

--- Switch `selection` off on the weapon component with full name `weapon`, if it is still equipped.
function M.turn_off(selection, weapon)
	devices.try(turn_off, selection, weapon)
end

--- Forget the point aim in progress. Called on level load. The selections stay.
function M.reset()
	aimed = nil
end

return M
