-- actions/point_aim_devices.lua : the tactical device types the player armed, and lighting the armed ones that suit the player's vision while in point aim, however the aim was started (docs/solutions/point-aim-device-menu.md).
--
-- Every game name here comes from docs/solutions/point-aim-bind.md (Recon).
-- Holds no UObject between ticks.

local log     = require("lib.log")
local util    = require("lib.util")
local player  = require("core.player")
local devices = require("actions.devices")

local M = {}

local INVENTORY_LIB = "/Script/Test_C.Default__InventoryFunctionLibrary"

--- The device types in menu order. key names the type in the armed state.
M.TYPES = {
	{ key = "vis_laser",   kind = "laser", vision = "visible", label = "Vis Laser" },
	{ key = "white_light", kind = "light", vision = "visible", label = "White Light" },
	{ key = "ir_laser",    kind = "laser", vision = "ir",      label = "IR Laser" },
	{ key = "ir_light",    kind = "light", vision = "ir",      label = "IR Light" },
}

-- Resolves as armed only on a weapon with no visible laser.
local AUTO = "auto"
-- The visible types exclude each other, so point aim never lights both: arming one disarms the other.
local EXCLUDES = { vis_laser = "white_light", white_light = "vis_laser" }

-- The armed state of a weapon the menu hasn't changed anything on. Type key -> true, false or AUTO.
local DEFAULTS = { vis_laser = true, white_light = AUTO, ir_laser = true, ir_light = false }

-- Weapon key -> its own copy of DEFAULTS, made on its first toggle. Session only: level loads leave it alone.
local armed = {}

--- The weapon's item UID as a string, which names the weapon across level loads, unlike its full name.
local function weapon_key(wc)
	local inventory = StaticFindObject(INVENTORY_LIB):GetInventoryComponent(wc:GetOwner())
	if not util.valid(inventory) then error("weapon inventory component not found") end
	local uid = inventory.PickUpContainerItem.ContainerItem.ItemUID
	return ("%d-%d-%d-%d"):format(uid.A, uid.B, uid.C, uid.D)
end

--- The key of the weapon `wc` sits on, and each type in menu order with its device there and whether it resolves as armed: armed AND present.
--- Every lookup runs before the caller switches anything, so one that raises leaves nothing half done.
---@return { type: table, device: UObject?, armed: boolean }[], string
function M.slots(wc)
	local weapon = weapon_key(wc)
	local state = armed[weapon] or DEFAULTS
	local result = {}
	for i, t in ipairs(M.TYPES) do
		result[i] = { type = t, device = devices.pick(wc, t.kind, t.vision) }
	end
	local vis_laser_present = result[1].device ~= nil
	for _, slot in ipairs(result) do
		local on = state[slot.type.key]
		if on == AUTO then on = not vis_laser_present end
		slot.armed = slot.device ~= nil and on
	end
	return result, weapon
end

--- Flip a type on `weapon` from the armed state it shows (`shown`), disarming the type it excludes when it is armed.
function M.toggle(weapon, key, shown)
	local state = armed[weapon]
	if not state then
		state = {}
		for k, v in pairs(DEFAULTS) do state[k] = v end
		armed[weapon] = state
	end
	local on = not shown
	state[key] = on
	local other = EXCLUDES[key]
	if on and other then state[other] = false end
	log.info("Device menu: %s %s on weapon %s", key, on and "armed" or "disarmed", weapon)
end

-- Non-nil while in point aim. Plain values only, no UObjects.
--   weapon  : full name of the weapon component point aim started on
--   devices : full names of the devices this turned on
local lit = nil

--- Turn dev on and return its full name.
--- Nil when it was already on, so only what this feature lit is put out.
local function switch_on(dev)
	if devices.is_on(dev) then return nil end
	devices.set(dev, true)
	return dev:GetFullName()
end

--- Turn on the armed devices of the player's vision.
---@return string[] # full names of the devices this call turned on
local function devices_on(wc)
	local vision = devices.nvg_on() and "ir" or "visible"
	local names = {}
	for _, slot in ipairs(M.slots(wc)) do
		if slot.armed and slot.type.vision == vision then names[#names + 1] = switch_on(slot.device) end
	end
	return names
end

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
		lit = { weapon = weapon, devices = {} }
		lit.devices = devices_on(wc)
	elseif lit and not point_aim then
		local names = lit.devices
		lit = nil
		for _, name in ipairs(names) do devices.try(devices.off, wc, name) end
	end
end

--- Follow the player's point aim. Game thread, every tick.
function M.tick()
	devices.try(update)
end

--- Drop the record. Called on level load. The armed state stays.
function M.reset()
	lit = nil
end

return M
