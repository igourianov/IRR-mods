-- actions/point_aim_devices.lua : lights the tactical devices that suit the player's vision while in point aim, however the aim was started (docs/solutions/point-aim-device-toggle.md).
--
-- Every game name here comes from docs/solutions/point-aim-bind.md (Recon).
-- Holds no UObject between ticks.

local player  = require("core.player")
local devices = require("actions.devices")

local M = {}

-- Non-nil while in point aim. Plain values only, no UObjects.
--   weapon  : full name of the weapon component point aim started on
--   devices : full names of the devices this turned on
local lit = nil

--- Turn dev on and return its full name.
--- Nil when there is none or it was already on, so only what this feature lit is put out.
local function switch_on(dev)
	if not dev or devices.is_on(dev) then return nil end
	devices.set(dev, true)
	return dev:GetFullName()
end

--- Turn on the laser that suits the player's vision and, with an IR laser, the IR light of the same unit.
---@return string[] # full names of the devices this call turned on
local function devices_on(wc)
	-- Both lookups come before any switch, so one that raises leaves nothing lit and unrecorded.
	-- Under NVG with no IR laser this falls through to the visible one. An IR light never comes without an IR laser, so it lights only with the IR one.
	local nvg = devices.nvg_on()
	local laser = nvg and devices.pick(wc, "laser", "ir") or devices.pick(wc, "laser", "visible")
	local light = nvg and devices.pick(wc, "light", "ir")
	local names = {}
	names[#names + 1] = switch_on(laser)
	names[#names + 1] = switch_on(light)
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

--- Drop the record. Called on level load.
function M.reset()
	lit = nil
end

return M
