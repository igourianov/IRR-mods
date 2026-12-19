-- actions/white_light.lua : White Light (Hold/Toggle) toggles the white light on tap and lights it while held, whatever Tactical Device has selected (docs/solutions/white-light-bind.md).

local registry = require("core.registry")
local point_aim_devices = require("actions.point_aim_devices")

local M = {}

-- Full name of the weapon component the last press lit the light on, nil when it put the light out or found none.
local pressed = nil

--- Define the White Light action. A tap's release does nothing, which leaves the light as the press set it.
function M.install()
	registry.define("LikhosWhiteLight", {
		press        = function() pressed = point_aim_devices.toggle(point_aim_devices.WHITE_LIGHT) end,
		hold_release = function()
			if pressed then point_aim_devices.turn_off(point_aim_devices.WHITE_LIGHT, pressed) end
		end,
		reset        = function() pressed = nil end,
	})
end

return M
