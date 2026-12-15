-- inventory/reload_swap.lua : a reload with a full rig puts the old magazine where the new one was instead of dropping it (docs/solutions/reload-mag-swap.md).
--
-- Game names and timings are in docs/modding-findings.md under magazine reload, seen in game on 1.4.0.5.
-- With no free rig cell the reload's plan has no unload target and the game drops the old magazine with RequestDropItem. The drop's pre-hook swaps the two magazines instead and stops the drop.
-- Holds no UObject between calls.

local log       = require("lib.log")
local util      = require("lib.util")
local guid      = require("lib.guid")
local hook      = require("lib.hook")
local player    = require("core.player")
local inventory = require("inventory.inventory")

local M = {}

local DROP_FN = "/Script/Test_C.InventoryComponent:RequestDropItem"
-- Every weapon actor has one, the hideout's racks included.
local ABILITY = "SGA_Reload_C"

local hooks = hook.new("reload swap", "a reload with a full rig drops the old magazine")

local function id_of(item)
	local definition = item.ItemDefinition
	return util.valid(definition) and inventory.item_id(definition) or "?"
end

--- The equipped weapon's reload ability whose plan unloads the magazine uid.
local function ability_for(uid)
	local weapon_comp = player.weapon_component()
	if not weapon_comp then return nil end
	local address = weapon_comp:GetAddress()
	for _, ability in ipairs(FindAllOf(ABILITY) or {}) do
		if util.valid(ability) and ability:GetOuter():GetAddress() == address and guid.str(ability.ReloadData.UnloadMag.ItemUID) == uid then return ability end
	end
	return nil
end

--- The items of comp under the given guid.str UIDs, read from MainContainers, with the UID of the storage holding each: uid -> { item, holder }.
local function find(comp, uids)
	local found = {}
	local containers = comp.MainContainers
	for i = 1, #containers do
		local container = containers[i]
		local held = container.ContainerItems
		for j = 1, #held do
			local uid = guid.str(held[j].ItemUID)
			if uids[uid] then found[uid] = { item = held[j], holder = guid.str(container.MainContainerUID) } end
		end
	end
	return found
end

local function on_drop(context, target, item, count)
	local comp = player.inventory()
	if not (comp and comp:GetAddress() == context:get():GetAddress()) then return end
	local old_uid = guid.str(item:get().ItemUID)
	local ability = ability_for(old_uid)
	if not ability then return end
	local data = ability.ReloadData
	-- A plan with an unload target is the player's own quick reload, which drops on purpose.
	if not guid.is_zero(data.UnloadContainer.MainContainerUID) then return end
	local new_uid = guid.str(data.ToLoadMag.ItemUID)
	local weapon_uid = guid.str(data.WeaponContainer.MainContainerUID)
	local found = find(comp, { [old_uid] = true, [new_uid] = true })
	local old, new = found[old_uid], found[new_uid]
	-- The plan outlives its reload, so only a magazine still in the weapon, with the new one still outside it, is this reload's drop.
	if not (old and new and old.holder == weapon_uid and new.holder ~= weapon_uid) then
		log.debug("ReloadSwap: plan doesn't match the inventory, drop left alone")
		return
	end
	-- Out params come back in their tables, keyed by param name. bOutBRotated is how the old magazine fits the new one's cell.
	local out_rotated = {}
	if not comp:CanSwapItems(comp, new.item, comp, old.item, false, {}, out_rotated, false) then
		log.debug("ReloadSwap: %s doesn't fit the cell of %s, drop left alone", id_of(old.item), id_of(new.item))
		return
	end
	-- Deferred: the swap lands about 0.22 s later, ahead of the draw at about 0.5 s, which then finds the new magazine already in the weapon.
	-- A swap whose rotation doesn't fit the cell takes the old magazine out of the weapon and drops it anyway, past the stopped drop.
	comp:RequestSwapItem(comp, comp, old.item, new.item, out_rotated.bOutBRotated == true)
	count:set(0)
	log.debug("ReloadSwap: %s swapped into the cell of %s instead of dropped", id_of(old.item), id_of(new.item))
end

function M.install()
	hooks.install(DROP_FN, nil, on_drop)
end

return M
