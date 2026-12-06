-- inventory/container_refresh.lua : in the hideout, rebuilds each medical item whose storage doesn't match its definition (docs/solutions/medical-pouch-support.md).
--
-- A saved item keeps the storage it was created with. An IFAK or MFAK saved before Likho's TacMed has none, and a pouch saved under TacMed keeps its storage after TacMed is removed.
-- Rebuilding gives the item the current definition's storage and stats. A pouch's contents go with its storage.
-- Game names come from docs/modding-findings.md (Items, Container items) and the object dump of 1.4.0.5.
-- Hideout only: in a raid a rebuilt item could interrupt a use, a reload or a move in progress.
-- Holds no UObject between calls.

local log    = require("lib.log")
local util   = require("lib.util")
local guid   = require("lib.guid")
local hook   = require("lib.hook")
local player = require("core.player")
local inventory = require("inventory.inventory")

local M = {}

local hooks = hook.new("container refresh", "saved first aid kits keep their old form")

local LOAD_INVENTORY     = "/Script/Test_C.InventoryComponent:LoadInventory"
local INVENTORY_LIB      = "/Script/Test_C.Default__InventoryFunctionLibrary"
local HIDEOUT_CONTROLLER = "BP_HideoutPlayerController_C"
local MEDICAL            = "Inventory.Items.Medical."
-- A weapon's attachment slots are item containers too, of another settings class.
local SPATIAL_SETTINGS   = "InventorySpatialContainerSettings"
-- EDefaultItemType::Manual: the default item names its definition, not a preset.
local DEFAULT_ITEM_MANUAL = 1
-- Lets the player inventory and the stash both finish loading before one refresh covers them.
local REFRESH_DELAY_MS   = 500

--- comp's medical items whose storage element count differs from their definition's grid count, as plain records that outlive the property reads.
--- Each record keeps the item's UID and its holder's UID, to find both again after an earlier rebuild changed MainContainers.
local function out_of_date(comp)
	local containers = comp.MainContainers
	local storage = {}
	for i = 1, #containers do storage[guid.str(containers[i].MainContainerUID)] = containers[i] end

	local found = {}
	for i = 1, #containers do
		local items = containers[i].ContainerItems
		for j = 1, #items do
			local item = items[j]
			local definition = item.ItemDefinition
			if util.valid(definition) and inventory.has_prefix(definition, MEDICAL) then
				local grids = definition.ItemContainers
				local spatial = true
				for k = 1, #grids do
					if not (util.valid(grids[k]) and util.class_name(grids[k]) == SPATIAL_SETTINGS) then
						spatial = false
						break
					end
				end
				local own = storage[guid.str(item.ItemUID)]
				local have = own and #own.ContainerElements or 0
				if spatial and #grids ~= have then
					found[#found + 1] = {
						definition = definition, grids = #grids, contents = own and #own.ContainerItems or 0,
						uid = guid.copy(item.ItemUID), holder = guid.copy(containers[i].MainContainerUID),
					}
				end
			end
		end
	end
	return found
end

--- The item of comp with uid, read from the property, so it can be passed to a UFunction.
local function find_item(comp, uid)
	local containers = comp.MainContainers
	for i = 1, #containers do
		local items = containers[i].ContainerItems
		for j = 1, #items do
			if guid.equal(items[j].ItemUID, uid) then return items[j] end
		end
	end
	return nil
end

--- Remove the item and add it back from its definition, in the same place and under the same UID.
local function rebuild(name, comp, record)
	local label = string.format("%s %s", record.definition:GetFName():ToString(), guid.str(record.uid))
	local item = find_item(comp, record.uid)
	if not item then
		log.warn("container refresh: [%s] %s no longer found", name, label)
		return
	end
	local container_index, slot_index, rotated, count = item.ContainerIndex, item.SlotIndex, item.bRotated, item.Count
	comp:RemoveItem(item, true, true)
	-- Read after the removal: removing the item's own storage shifts the indexes after it.
	local holder = comp:GetMainContainerIndexByUID(record.holder)
	comp:AddDefaultItem({ ItemType = DEFAULT_ITEM_MANUAL, ItemDefinition = record.definition, Count = count },
		holder, container_index, slot_index, rotated, record.uid)

	if record.grids > 0 then
		log.info("container refresh: [%s] %s: kit rebuilt as a container", name, label)
	else
		log.info("container refresh: [%s] %s: container rebuilt as a kit, %d item(s) discarded", name, label, record.contents)
	end
	if not find_item(comp, record.uid) then log.warn("container refresh: [%s] %s missing after the rebuild", name, label) end
end

local pending = false

local function refresh()
	pending = false
	local pc = player.controller()
	if not (pc and util.class_name(pc) == HIDEOUT_CONTROLLER) then
		log.debug("container refresh: not in the hideout")
		return
	end
	local library = StaticFindObject(INVENTORY_LIB)
	if not util.valid(library) then return end

	local comps = {}
	local own = library:GetPlayerInventoryComponent(pc)
	if util.valid(own) then comps[#comps + 1] = { name = "inventory", comp = own } end
	local stash = library:GetStashInventoryComponent(pc)
	if util.valid(stash) and not (util.valid(own) and stash:GetAddress() == own:GetAddress()) then
		comps[#comps + 1] = { name = "stash", comp = stash }
	end

	for _, entry in ipairs(comps) do
		local records = out_of_date(entry.comp)
		log.debug("container refresh: [%s] %d main containers, %d item(s) out of date", entry.name, #entry.comp.MainContainers, #records)
		for _, record in ipairs(records) do rebuild(entry.name, entry.comp, record) end
	end
end

-- LoadInventory runs per component, in a raid too, so the refresh waits for the rest to load and checks for the hideout itself.
local function on_load_inventory()
	log.debug("container refresh: LoadInventory ran%s", pending and ", refresh already queued" or "")
	if pending then return end
	pending = true
	ExecuteInGameThreadWithDelay(REFRESH_DELAY_MS, hooks.guard(refresh))
end

--- Refresh the player's inventory and stash once they load in the hideout.
function M.install()
	hooks.install(LOAD_INVENTORY, nil, function() end, on_load_inventory)
end

return M
