-- actions/point_aim_devices.lua : each gun's selection in the Point Aim Device Menu, and lighting it while in point aim, however the aim was started (docs/solutions/point-aim-device-menu.md).
--
-- Point aim owns the gun's tactical devices while it lasts, when the gun has a selection: the selection is on, every other device is off, and all are off when it ends. With nothing selected it leaves them alone.
-- Holds no UObject between ticks.

local log     = require("lib.log")
local util    = require("lib.util")
local player  = require("core.player")
local devices = require("actions.devices")

local M = {}

-- Device types as the kind and vision devices.pick takes. Shared by the selections, so a lookup cache keys on the table.
local WHITE_LIGHT = { "light", "visible" }
local VIS_LASER   = { "laser", "visible" }
local IR_LASER    = { "laser", "ir" }
local IR_LIGHT    = { "light", "ir" }

--- The selections in menu order, each with the device types it lights.
--- One thumb button works one of them, as on a real gun with the laser unit's preset modes.
M.SELECTIONS = {
	{ key = "white_light", label = "White Light",      types = { WHITE_LIGHT } },
	{ key = "vis_laser",   label = "Vis Laser",        types = { VIS_LASER } },
	{ key = "ir_laser",    label = "IR Laser",         types = { IR_LASER } },
	{ key = "ir_dual",     label = "IR Laser + Light", types = { IR_LASER, IR_LIGHT } },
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

--- The devices on `wc` of the selection's types, and whether `wc` carries all of them.
--- `picked` caches lookups by type across calls, false for a type the weapon lacks.
local function find(wc, selection, picked)
	local found, filled = {}, true
	for _, t in ipairs(selection.types) do
		if picked[t] == nil then picked[t] = devices.pick(wc, t[1], t[2]) or false end
		if picked[t] then found[#found + 1] = picked[t] else filled = false end
	end
	return found, filled
end

--- The key of the weapon `wc` sits on, and each selection in menu order with its devices there, whether the weapon carries all of them and whether it is the weapon's selection.
---@return { selection: table, devices: UObject[], filled: boolean, selected: boolean }[], string
function M.slots(wc)
	local weapon = weapon_key(wc)
	-- The IR laser counts for two selections.
	local picked = {}
	local result = {}
	for i, s in ipairs(M.SELECTIONS) do
		local found, filled = find(wc, s, picked)
		result[i] = { selection = s, devices = found, filled = filled, selected = selected[weapon] == s }
	end
	return result, weapon
end

--- Make `selection` the selection of `weapon`, or clear it when it already is.
function M.select(weapon, selection)
	selected[weapon] = selected[weapon] ~= selection and selection or nil
	log.info("Device menu: weapon %s selection %s", weapon, selected[weapon] and selected[weapon].key or "none")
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
	for _, dev in ipairs((find(wc, selection, {}))) do wanted[dev:GetFullName()] = true end
	return wanted
end

-- Non-nil while in point aim. Plain values only, no UObjects.
--   weapon : full name of the weapon component point aim started on
--   owned  : whether this point aim switched the devices, so its end switches them off. With nothing selected it leaves them alone.
local lit = nil

local function update()
	local aiming = player.aiming()
	if not (aiming or lit) then return end

	local wc = player.weapon_component()
	local weapon = wc and wc:GetFullName()
	-- The old weapon's devices are out of reach, so they stay as they are.
	if lit and lit.weapon ~= weapon then lit = nil end

	-- The mode is sticky and stays on between aims.
	local point_aim = aiming and wc and wc.bIsPointSight
	if point_aim and not lit then
		-- Set before the lookup, so one that raises isn't retried every frame.
		lit = { weapon = weapon, owned = false }
		local wanted = selection_devices(wc)
		if wanted then
			lit.owned = true
			set_devices(wc, wanted)
		end
	elseif lit and not point_aim then
		local owned = lit.owned
		lit = nil
		if owned then set_devices(wc, {}) end
	end
end

--- Follow the player's point aim. Game thread, every tick.
function M.tick()
	devices.try(update)
end

--- Drop the record. Called on level load. The selections stay.
function M.reset()
	lit = nil
end

return M
