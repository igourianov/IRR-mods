-- inventory/mag_ring.lua : the progress ring on a magazine's tile shows the magazine's fill, as the weapon HUD does, instead of the progress of one load or unload.
--
-- Game names come from docs/modding-findings.md (Timed magazine loading) and the UE4SS object dump of 1.4.1.0.
-- Holds no UObject between calls.

local log       = require("lib.log")
local util      = require("lib.util")
local item_tile = require("inventory.item_tile")

local M = {}

local RING     = "W_ItemAmmuntionLoad_C"
-- The ring each item tile copies its own from.
local TEMPLATE = item_tile.CLASS .. ":WidgetTree.MagLoadProgress"
-- EIRRMagLoadProgressDisplay value.
local MAG_FILL = 2

local function set_fill(ring)
	if not util.valid(ring) or ring.ProgressDisplay == MAG_FILL then return end
	ring.ProgressDisplay = MAG_FILL
	log.debug("mag ring: %s shows the magazine's fill", util.path(ring))
end

--- Set the rings that exist, the template included once its class is loaded, then the template again ahead of every new tile.
function M.install()
	for _, ring in ipairs(FindAllOf(RING) or {}) do util.safe("mag ring", set_fill, ring) end
	-- A tile is announced before its own widgets are built, so it copies the value just set. Checked for every tile, as a reloaded class brings a fresh template.
	NotifyOnNewObject(item_tile.CLASS, function()
		util.safe("mag ring", function() set_fill(StaticFindObject(TEMPLATE)) end)
	end)
end

return M
