-- inventory/quick_sell.lua : Shift+Click on an item in the hideout sells it, as Sell from its context menu does (docs/solutions/hideout-quick-sell.md), or delivers a mission item, as Deliver does (docs/solutions/quick-deliver.md).
-- Separately, can take Sell out of the context menu, with or without Shift+Click selling (docs/solutions/hide-sell-menu.md).
--
-- Every game name here comes from those solution docs.
-- Shift+Click goes through vanilla's Deliver and Sell contexts, which are not offered in raid, so Shift+Click there stays vanilla's drop.
-- Holds no UObject between calls.

local log  = require("lib.log")
local util = require("lib.util")
local guid = require("lib.guid")
local hook = require("lib.hook")
local item_tile = require("inventory.item_tile")

local M = {}

local hooks = hook.new("quick sell", "Shift+Click stays vanilla")
local menu_hooks = hook.new("hide sell menu", "Sell stays in the context menu")

-- Tried in order, the first one vanilla offers for the item runs. An item a mission needs is delivered even if it could be sold.
local CONTEXT_CLASSES = { "U_Deliver_C", "U_Sell_C" }
local SELL_CLASS      = "/Game/Blueprints/InventorySystem/Objects/ItemContexts/U_Sell.U_Sell_C"

-- True while quick sell asks the contexts itself, so the menu hook leaves vanilla's answer to it.
local own_check = false

local function item_str(item)
	return item.ItemDefinition:GetFName():ToString() .. " " .. guid.str(item.ItemUID)
end

local function deliver_or_sell(path, uid)
	local tile = StaticFindObject(path)
	if not util.valid(tile) or not guid.equal(tile.ContainerItem.ItemUID, uid) then
		log.debug("quick sell: the clicked tile is gone or shows another item")
		return
	end
	local item = tile.ContainerItem
	local owner = tile:GetOwningPlayer()
	local name = item_str(item)
	for _, class in ipairs(CONTEXT_CLASSES) do
		local context = FindFirstOf(class)
		if not util.valid(context) then error("no " .. class .. " instance") end
		own_check = true
		local ok, offered = pcall(function() return context:ShouldAddToContextList(owner, tile, item) end)
		own_check = false
		if not ok then error(offered) end
		if offered and context:IsValidContext(owner, tile, item) then
			context:Execute(owner, tile, item)
			log.debug("quick sell: %s executed on %s", class, name)
			return
		end
	end
	log.debug("quick sell: neither deliver nor sell offered for %s", name)
end

-- The sale or delivery waits a tick, since it removes the clicked tile.
local function on_click(tile, mods)
	if not mods.shift then return end
	local path = util.path(tile)
	local uid = guid.copy(tile.ContainerItem.ItemUID)
	ExecuteInGameThreadWithDelay(1, hooks.guard(function() deliver_or_sell(path, uid) end))
end

--- Handle Shift+Click on inventory tiles.
function M.install()
	item_tile.on_click("quick sell", hooks.guard(on_click))
end

--- Leave Sell out of the item context menu. Quick sell still sells.
function M.hide_menu()
	menu_hooks.install_override(SELL_CLASS .. ":ShouldAddToContextList", SELL_CLASS, function()
		if not own_check then return false end
	end)
end

return M
