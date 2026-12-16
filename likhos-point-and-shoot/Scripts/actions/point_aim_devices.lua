-- actions/point_aim_devices.lua : each gun's selection in the Point Aim Device Menu, and its activation by point aim, however the aim was started, and by the Tactical Device bind (docs/solutions/device-switch-bind.md).
--
-- Activating lights the selection and turns the gun's other tactical devices off. Deactivating turns them all off. Point aim and the bind switch the same activation.
-- A gun with nothing selected is never activated, so its devices are left alone.
-- Holds no UObject between ticks.

local log      = require("lib.log")
local util     = require("lib.util")
local config   = require("config")
local player   = require("core.player")
local registry = require("core.registry")
local devices  = require("actions.devices")

local M = {}

-- Device types as the kind and vision devices.pick takes.
local WHITE_LIGHT = { "light", "visible" }
local VIS_LASER   = { "laser", "visible" }
local IR_LASER    = { "laser", "ir" }
local IR_LIGHT    = { "light", "ir" }

--- The selections in menu order, each with the device types it lights, the rarest first: the others must sit on the same attachment as it.
--- One thumb button works one of them, as on a real gun with the laser unit's preset modes.
M.SELECTIONS = {
	{ key = "white_light", label = "White Light",      types = { WHITE_LIGHT } },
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

--- Switch every tactical device on `wc` on when its full name is in `wanted`, off otherwise.
local function set_devices(wc, wanted)
	-- Collected before any switch, so a failed read leaves nothing half done.
	local all = {}
	wc.TacticalAttachments:ForEach(function(_, element)
		local dev = element:get()
		if util.valid(dev) then all[#all + 1] = { dev = dev, on = wanted[dev:GetFullName()] == true } end
	end)
	for _, entry in ipairs(all) do
		if devices.is_on(entry.dev) ~= entry.on then devices.set(entry.dev, entry.on) end
	end
end

--- The full names of the devices of the weapon's selection that it carries. Nil when nothing is selected.
local function selection_devices(wc)
	local selection = selected[weapon_key(wc)]
	if not selection then return nil end
	local wanted = {}
	for _, dev in ipairs((find(wc, selection))) do wanted[dev:GetFullName()] = true end
	return wanted
end

-- Full name of the weapon component the selection is active on, nil when inactive.
local active = nil
-- Full name of the weapon component point aim was last seen on, nil out of point aim. Tells the tick when point aim starts and ends.
local aimed = nil
-- Whether the bind's last press activated, so the release of its hold deactivates.
local pressed = false

--- Light the selection on `wc` and turn its other tactical devices off. Nothing when the weapon has no selection.
local function activate(wc)
	local wanted = selection_devices(wc)
	if not wanted then return end
	active = wc:GetFullName()
	set_devices(wc, wanted)
end

local function deactivate(wc)
	active = nil
	set_devices(wc, {})
end

--- The equipped weapon component, when the selection is active on it.
local function active_weapon()
	if not active then return nil end
	local wc = player.weapon_component()
	return (wc and wc:GetFullName() == active) and wc or nil
end

--- Light the active weapon's new selection, or deactivate it when the selection was cleared.
local function relight(weapon)
	local wc = active_weapon()
	if not (wc and weapon_key(wc) == weapon) then return end
	if selected[weapon] then
		activate(wc)
	else
		deactivate(wc)
	end
end

--- Make `selection` the selection of `weapon`, or clear it when it already is.
function M.select(weapon, selection)
	selected[weapon] = selected[weapon] ~= selection and selection or nil
	log.info("Device menu: weapon %s selection %s", weapon, selected[weapon] and selected[weapon].key or "none")
	devices.try(relight, weapon)
end

local function update()
	local aiming = config.point_aim_devices and player.aiming()
	if not (aiming or aimed or active) then return end

	local wc = player.weapon_component()
	local weapon = wc and wc:GetFullName()
	-- The old weapon's devices are out of reach, so they stay as they are.
	if active ~= weapon then active = nil end
	if aimed ~= weapon then aimed = nil end

	-- The mode is sticky and stays on between aims.
	local point_aim = aiming and wc and wc.bIsPointSight
	if point_aim and not aimed then
		-- Set before the activation, so one that raises isn't retried every frame.
		aimed = weapon
		if not active then activate(wc) end
	elseif aimed and not point_aim then
		aimed = nil
		if active then deactivate(wc) end
	end
end

--- Follow the player's point aim and weapon changes. Game thread, every tick.
function M.tick()
	devices.try(update)
end

local function press()
	pressed = false
	local wc = player.weapon_component()
	if not wc then
		log.debug("Tactical Device: no pawn or equipped weapon right now")
		return
	end
	if active == wc:GetFullName() then
		deactivate(wc)
		return
	end
	activate(wc)
	pressed = active ~= nil
	if not pressed then log.debug("Tactical Device: nothing selected on this weapon") end
end

-- A tap leaves the selection active until the next press.
local function hold_release()
	local activated = pressed
	pressed = false
	local wc = activated and active_weapon()
	if wc then deactivate(wc) end
end

--- Define the Tactical Device action. Level loads drop the activation, the selections stay.
function M.install()
	registry.define("LikhosFlashlight", {
		press        = function() devices.try(press) end,
		hold_release = function() devices.try(hold_release) end,
		reset        = function()
			active = nil
			aimed = nil
			pressed = false
		end,
	})
end

return M
