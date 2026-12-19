-- actions/devices.lua : a weapon's tactical devices. Holds each gun's selection in the Tactical Device menu and switches a selection by point aim, however the aim was started, by Tactical Device's tap and by the White Light key (docs/solutions/white-light-bind.md).
--
-- Each attachment has one button. Switching a selection on lights it and turns the same attachment's other devices off, switching it off turns the attachment off. Other attachments are left alone.
-- Whether a selection is on is read off its devices, so it doesn't matter which key lit them.
-- Every game name here comes from the Recon sections of docs/solutions/point-aim-auto-laser.md (lasers) and docs/solutions/point-aim-devices.md (lights).
-- Holds no UObject between calls.

local log      = require("lib.log")
local util     = require("lib.util")
local hook     = require("lib.hook")
local config   = require("config")
local player   = require("core.player")
local registry = require("core.registry")

local M = {}

-- Device failures log once per session, so a renamed game name doesn't flood the log every press.
local try = hook.new("device handling", "the action continues without it").try

local DEVICE_OFF, DEVICE_ON = 0, 1   -- EIRRTacticalDeviceState

-- The infrared flags read false on IR lasers. Visible and IR lasers differ only in their default laser material.
-- A laser with any other material is neither class and is never chosen.
local LASER_MATERIALS = {
	["/Game/ThirdParty/SKGShooterFramework/Assets/Firearm/FirearmParts/LightLaser/Materials/Red/MI_LaserRed.MI_LaserRed"] = "visible",
	["/Game/ThirdParty/SKGShooterFramework/Assets/Firearm/FirearmParts/LightLaser/Materials/Green/MI_LaserGreen.MI_LaserGreen"] = "ir",
}

--- One kind of device: the component class that marks it and how to read "visible" or "ir" off one.
local KINDS = {
	laser = {
		class = "/Script/Test_C.LaserComponent",
		vision = function(dev)
			local mat = dev.LaserSettings.DefaultLaserMaterial.Laser
			if not util.valid(mat) then return nil end
			return LASER_MATERIALS[util.path(mat)]
		end,
	},
	-- Lights are BP_FlashlightComponent_C, matched through their native parent.
	light = {
		class = "/Script/Test_C.FlashlightComponent",
		-- Unlike on lasers, the flag is meaningful on lights: true only on the PEQ-15's IR illuminator.
		vision = function(dev) return dev.bHasInfraredMode and "ir" or "visible" end,
	},
}

-- Device types as the kind and vision pick takes.
local WHITE_LIGHT = { "light", "visible" }
local VIS_LASER   = { "laser", "visible" }
local IR_LASER    = { "laser", "ir" }
local IR_LIGHT    = { "light", "ir" }

-- The selection the White Light key works, whatever the gun has selected.
local WHITE_LIGHT_SELECTION = { key = "white_light", label = "White Light", types = { WHITE_LIGHT } }

-- The selections in menu order, each with the device types it lights, the rarest first: the others must sit on the same attachment as it.
-- One thumb button works one of them, as on a real gun with the laser unit's preset modes.
local SELECTIONS = {
	WHITE_LIGHT_SELECTION,
	{ key = "vis_laser",   label = "Vis Laser",        types = { VIS_LASER } },
	{ key = "ir_laser",    label = "IR Laser",         types = { IR_LASER } },
	{ key = "ir_dual",     label = "IR Laser + Light", types = { IR_LIGHT, IR_LASER } },
}

-- Weapon key -> its entry of SELECTIONS. A weapon with none selected has no entry. Session only: level loads leave it alone.
local selected = {}

--- The weapon's item UID as a string, which names the weapon across level loads, unlike its full name.
local function weapon_key(wc)
	local item = player.item(wc:GetOwner())
	if not item then error("weapon item not found") end
	local uid = item.ItemUID
	return ("%d-%d-%d-%d"):format(uid.A, uid.B, uid.C, uid.D)
end

--- The first device on `wc` of `kind` ("laser" or "light") and `vision` ("ir" or "visible"), on the attachment with full name `owner` when given.
---@return UObject? # nil when the weapon has none
--- Selection is by presence: an already-on device still counts as the pick.
local function pick(wc, kind, vision, owner)
	local spec = KINDS[kind]
	local cls = StaticFindObject(spec.class)
	if not util.valid(cls) then error(spec.class .. " not found") end
	return util.find(wc.TacticalAttachments, function(dev)
		return dev:IsA(cls) and spec.vision(dev) == vision and (not owner or dev:GetOwner():GetFullName() == owner)
	end)
end

--- The devices on `wc` of the selection's types, all from the attachment carrying the first, and whether that attachment carries all of them.
--- One unit's mode switch works them together, so a second unit's device doesn't stand in.
local function find(wc, selection)
	local types = selection.types
	local first = pick(wc, types[1][1], types[1][2])
	if not first then return {}, false end
	local found = { first }
	local owner = first:GetOwner():GetFullName()
	for i = 2, #types do
		local dev = pick(wc, types[i][1], types[i][2], owner)
		if dev then found[#found + 1] = dev end
	end
	return found, #found == #types
end

--- The key of the weapon `wc` sits on, and each selection in menu order with its devices there, whether the weapon carries all of them and whether it is the weapon's selection.
---@return { selection: table, devices: UObject[], filled: boolean, selected: boolean }[], string
function M.slots(wc)
	local weapon = weapon_key(wc)
	local result = {}
	for i, s in ipairs(SELECTIONS) do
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

local function is_on(dev)
	return dev.DeviceState == DEVICE_ON
end

--- Whether `found` has devices and all of them are on.
local function lit(found)
	for _, dev in ipairs(found) do
		if not is_on(dev) then return false end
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
		if is_on(entry.dev) ~= entry.on then entry.dev:SetDeviceState(entry.on and DEVICE_ON or DEVICE_OFF) end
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
	if old then try(relight, weapon, old) end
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
	try(update)
end

--- Switch `selection` on the equipped weapon off when it is on, on otherwise. Without `selection`, the weapon's own.
---@return string? # full name of the weapon component when this call lit the selection, nil otherwise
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

--- Toggle the equipped weapon's own selection. Tactical Device's tap.
function M.toggle()
	try(toggle)
end

-- Full name of the weapon component the White Light key's last press lit the light on, nil when it put the light out or found none.
local pressed = nil

local function white_light_release()
	local wc = pressed and player.weapon_component()
	if wc and wc:GetFullName() == pressed then switch(wc, {}, (find(wc, WHITE_LIGHT_SELECTION))) end
end

--- Define the White Light action. A tap's release does nothing, which leaves the light as the press set it.
--- Its reset also forgets a point aim in progress. The selections stay.
function M.install()
	registry.define("LikhosWhiteLight", {
		press        = function() pressed = try(toggle, WHITE_LIGHT_SELECTION) end,
		hold_release = function() try(white_light_release) end,
		reset        = function()
			pressed = nil
			aimed = nil
		end,
	})
end

return M
