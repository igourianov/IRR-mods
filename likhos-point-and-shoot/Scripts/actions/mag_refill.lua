-- actions/mag_refill.lua : the Refill Magazine key loads the fullest magazine in the rig or pockets from loose ammo anywhere in the inventory, or only in the rig and pockets when config.restrict_ammo_source is set, through vanilla's own timed magazine load (docs/solutions/mag-refill-timed.md).
-- config.mag_refill_ammo picks the order of the ammo types.
--
-- Game names come from docs/modding-findings.md (Items, Magazines and ammo).
-- One vanilla load, started as a drag and drop starts it, runs through every stack: the session raises its total to the magazine's free space and points it at the next stack when one runs out, as the operation takes each round from the stack its AmmoUID names at that moment.
-- Vanilla brings the holster, pace, sound, ring, X and HUD, and its interruptions end the refill.
-- A press starts a refill and a second press ends it. tick() follows it from main.lua's frame loop.
-- Holds no UObject between frames: the session keeps item UIDs and re-reads the inventory when it acts.

local log       = require("lib.log")
local util      = require("lib.util")
local guid      = require("lib.guid")
local config    = require("config")
local player    = require("core.player")
local inventory = require("inventory.inventory")
local registry  = require("core.registry")

local M = {}

local AMMO        = "Inventory.Items.Ammunition.Rounds."
local MAG         = "Inventory.Items.Attachments.Mag."
local WEAPON      = "Inventory.Items.Weapons."
-- Settings class of a magazine's own storage.
local MAG_STORAGE = "U_Ammunition_C"
-- Config class of an ammo definition's penetration stat.
local PENETRATION = "U_Penetration_C"
local TILE        = "W_InventoryItem_C"
-- EPickupState. Pending is the in-use state, which flashes the tile.
local PICKUP_NONE, PICKUP_PENDING = 0, 1
local ZERO_GUID   = { A = 0, B = 0, C = 0, D = 0 }
-- EIRRMagLoadMode and EIRRMagLoadEndReason values.
local MODE_NONE, MODE_LOAD = 0, 1
local END_COMPLETED, END_AMMO_GONE = 1, 4
-- Seconds a load may take to show up after its request. A co-op client sees it only once it replicates back.
local START_WAIT_S = 2

-- config.mag_refill_ammo values: the sign on penetration when types are sorted ascending.
local ORDER = { best = -1, worst = 1 }

-- The running refill, or nil.
-- mag: guid.str UID. mag_where: its holder and slot when the session took it, so a move ends the refill.
-- stacks: source UIDs in use order. at: index of the current stack, the one the load's AmmoUID names.
-- serial: Serial of the load the session follows, nil while waiting for it. asked_at: os.clock() of its request. from: UID of the stack it was requested from. done: its RoundsDone already seen.
-- lit: UID of the stack whose tile the session set flashing, or nil.
local session = nil

--- uid -> { item, holder } for every item of comp, and uid -> main container for every storage.
local function index(comp)
	local items, storages = {}, {}
	local containers = comp.MainContainers
	for i = 1, #containers do
		local container = containers[i]
		local holder = guid.str(container.MainContainerUID)
		storages[holder] = container
		local held = container.ContainerItems
		for j = 1, #held do
			local item = held[j]
			items[guid.str(item.ItemUID)] = { item = item, holder = holder }
		end
	end
	return items, storages
end

local function where(entry)
	return string.format("%s/%d/%d", entry.holder, entry.item.ContainerIndex, entry.item.SlotIndex)
end

local function id_of(item)
	local definition = item.ItemDefinition
	return util.valid(definition) and inventory.item_id(definition) or ""
end

--- The caliber segment of an ammo tag: Inventory.Items.Ammunition.Rounds.<caliber>.<type>.
local function caliber(id)
	return id:sub(#AMMO + 1):match("^(.+)%.[^.]+$")
end

--- Rounds held and capacity of a magazine's storage, or nil for an item without one.
---@return integer? fill
---@return integer? capacity
local function fill_of(storage)
	local elements = storage and storage.ContainerElements
	local settings = elements and #elements == 1 and elements[1].ContainerSettings or nil
	if not (util.valid(settings) and util.class_name(settings) == MAG_STORAGE) then return nil end
	local fill = 0
	local rounds = storage.ContainerItems
	for i = 1, #rounds do fill = fill + rounds[i].Count end
	return fill, settings.MaxEquippedCount
end

--- The definition's penetration stat, or 0 without one.
local function penetration(definition)
	local stat = inventory.config_stat(definition, PENETRATION)
	return stat and stat.Value or 0
end

--- Whether an item sits loose, not held by a magazine's or a weapon's storage, in the containers of only when given.
local function loose_in(items, entry, only)
	if only and not only[entry.holder] then return false end
	local holder = items[entry.holder]
	local holder_id = holder and id_of(holder.item) or ""
	-- A weapon's storage holds its chambered round.
	return holder_id:sub(1, #MAG) ~= MAG and holder_id:sub(1, #WEAPON) ~= WEAPON
end

--- Source UIDs for the magazine in use order: loose stacks the magazine takes, of its caliber, held in the containers of only when given.
--- Types go by penetration times order ascending, then by tag. A type's stacks go smallest first.
---@return string[]
local function pick_stacks(comp, items, storages, mag_key, only, order)
	local storage = storages[mag_key]
	local loaded = storage.ContainerItems
	local want = #loaded > 0 and caliber(id_of(loaded[1])) or nil

	local candidates = {}
	for key, entry in pairs(items) do
		local item = entry.item
		local id = id_of(item)
		if id:sub(1, #AMMO) == AMMO and item.Count > 0 and (not want or caliber(id) == want) and loose_in(items, entry, only)
			and comp:IsContainerSupportingItem(storage, 0, item) then
			candidates[#candidates + 1] = { key = key, id = id, count = item.Count, rank = order * penetration(item.ItemDefinition), n = #candidates }
		end
	end

	table.sort(candidates, function(a, b)
		if a.rank ~= b.rank then return a.rank < b.rank end
		if a.id ~= b.id then return a.id < b.id end
		if a.count ~= b.count then return a.count < b.count end
		return a.n < b.n
	end)

	-- An empty magazine takes the caliber of the first source.
	want = want or (candidates[1] and caliber(candidates[1].id))
	local stacks = {}
	for _, c in ipairs(candidates) do
		if caliber(c.id) == want then stacks[#stacks + 1] = c.key end
	end
	return stacks
end

--- The fullest magazine directly in the rig or pockets that isn't full and has ammo, first in grid order on a tie, with its sources.
---@return string? uid
---@return string[]? stacks
local function pick_mag(comp, items, storages, order)
	local rig_and_pockets = inventory.rig_and_pockets(comp)
	local only = config.restrict_ammo_source and rig_and_pockets or nil
	local mags = {}
	for item in inventory.items(comp, true, rig_and_pockets) do
		local key = guid.str(item.ItemUID)
		if id_of(item):sub(1, #MAG) == MAG then
			local fill, capacity = fill_of(storages[key])
			if fill and fill < capacity then mags[#mags + 1] = { key = key, fill = fill, n = #mags } end
		end
	end
	table.sort(mags, function(a, b)
		if a.fill ~= b.fill then return a.fill > b.fill end
		return a.n < b.n
	end)
	for _, mag in ipairs(mags) do
		local stacks = pick_stacks(comp, items, storages, mag.key, only, order)
		if #stacks > 0 then return mag.key, stacks end
	end
	return nil
end

--- Whether the component's load is the session's: a load of its magazine from its current stack.
local function ours(op)
	return op.Mode == MODE_LOAD and guid.str(op.MagUID) == session.mag and guid.str(op.AmmoUID) == session.stacks[session.at]
end

--- The current stack's entry, after moving past stacks that are gone, empty or no longer a valid source, or nil once none is left.
--- A stack leaves the inventory with its last round, and one moved since the refill started may now sit in a magazine or outside the allowed containers.
local function current(comp, items)
	local only = config.restrict_ammo_source and inventory.rig_and_pockets(comp) or nil
	while session.at <= #session.stacks do
		local entry = items[session.stacks[session.at]]
		if entry and entry.item.Count > 0 and loose_in(items, entry, only) then return entry end
		if entry then log.debug("MagRefill: skipped stack %s, no longer a valid source", id_of(entry.item)) end
		session.at = session.at + 1
	end
	return nil
end

--- Set the tiles of the items in states, uid -> EPickupState, that aren't in that state yet.
--- A tile already flashing is left alone, as setting it again restarts the flash, and every frame freezes it dimmed.
local function set_tiles(states)
	if next(states) == nil then return end
	for _, tile in ipairs(FindAllOf(TILE) or {}) do
		if util.valid(tile) then
			local state = states[guid.str(tile.ContainerItem.ItemUID)]
			if state and tile.PickupState ~= state then
				tile:HandlePickupStateUpdated({ State = state, ReplicationUID = ZERO_GUID })
			end
		end
	end
end

--- Flash the current stack's tile and release the one lit before it.
--- Vanilla flashes only the stack the load started from. Set again every round for tiles built since, as when the inventory opens.
local function light(key)
	local states = {}
	if session.lit and session.lit ~= key then states[session.lit] = PICKUP_NONE end
	if key then states[key] = PICKUP_PENDING end
	session.lit = key
	set_tiles(states)
end

local function stop(reason)
	if not session then return end
	local lit = session.lit
	-- Cleared first, so a failure to release the tile still ends the refill.
	session = nil
	log.debug("MagRefill: stopped, %s", reason)
	if lit then set_tiles({ [lit] = PICKUP_NONE }) end
end

--- Ask for the current stack, or the next one still usable. In the hideout the load lands within the request, so this goes on through the stacks until the magazine is full.
local function request(comp)
	while true do
		local items, storages = index(comp)
		local mag = items[session.mag]
		if not (mag and where(mag) == session.mag_where) then
			stop("magazine gone or moved")
			return
		end
		local fill, capacity = fill_of(storages[session.mag])
		if not fill then
			stop("magazine has no ammo storage")
			return
		end
		if fill >= capacity then
			stop("magazine full")
			return
		end

		local source = current(comp, items)
		if not source then
			stop("out of ammo")
			return
		end

		log.debug("MagRefill: loading %s x%d", id_of(source.item), source.item.Count)
		session.serial, session.asked_at, session.from = nil, os.clock(), session.stacks[session.at]
		light(nil)
		-- The client-side entry a drag and drop goes through. In a raid it starts vanilla's timed load, which takes the stack by its UID.
		comp:TryMoveItem(comp, comp, source.item, guid.copy(mag.item.ItemUID), 0, -1, false, nil)

		-- Read afresh: the request may have moved items within the arrays the old entries read.
		local _, after = index(comp)
		local new_fill = fill_of(after[session.mag])
		if not (new_fill and new_fill > fill) then return end
		-- Loaded within the request, as in the hideout: no load to wait for.
		log.debug("MagRefill: loaded at once, %d -> %d", fill, new_fill)
	end
end

--- Game thread.
local function start()
	local comp = player.inventory()
	if not comp then
		log.debug("MagRefill: no inventory")
		return
	end
	local items, storages = index(comp)
	local order = ORDER[config.mag_refill_ammo] or ORDER.best
	local mag, stacks = pick_mag(comp, items, storages, order)
	if not mag then
		log.debug("MagRefill: no magazine with ammo to fill in the rig or pockets")
		return
	end
	session = { mag = mag, mag_where = where(items[mag]), stacks = stacks, at = 1 }
	log.debug("MagRefill: filling %s from %d stack(s)", id_of(items[mag].item), #stacks)
	request(comp)
end

--- Point the load at the current stack after a round landed, before the next round is due: the load ends with AmmoGone at a round whose stack is gone.
--- With no stack left it is left alone to end that way.
local function steer(comp, op)
	local source = current(comp, index(comp))
	if not source then return end
	local key = session.stacks[session.at]
	if guid.str(op.AmmoUID) ~= key then
		op.AmmoUID = guid.copy(source.item.ItemUID)
		log.debug("MagRefill: next round from %s x%d", id_of(source.item), source.item.Count)
	end
	-- Vanilla flashes the stack the load started from.
	light(key ~= session.from and key or nil)
end

--- Follow the session's load: note it once it shows up, steer it after every round, ask again if it ends with room and stacks left, end the refill on anything else.
local function follow()
	local comp = player.inventory()
	if not comp then
		stop("no inventory")
		return
	end
	local op = comp.MagLoadOperation

	if not session.serial then
		if ours(op) then
			session.serial, session.done = op.Serial, op.RoundsDone
			-- Vanilla sizes the load from its first stack alone. Raised to the magazine's free space, it runs on across stacks until the magazine is full.
			op.RoundsTotal = op.MagCapacity - op.MagRoundsAtStart
		elseif op.Mode == MODE_LOAD then
			stop("another load took over")
		elseif os.clock() - session.asked_at > START_WAIT_S then
			stop("load didn't start")
		end
		return
	end

	if op.Serial ~= session.serial then
		stop("another load took over")
		return
	end
	local done = op.RoundsDone
	if op.Mode == MODE_LOAD then
		if done ~= session.done then
			session.done = done
			steer(comp, op)
		end
		return
	end
	local reason = op.EndReason
	if reason ~= END_COMPLETED and reason ~= END_AMMO_GONE then
		stop(string.format("load ended, reason %d", reason))
		return
	end
	-- Ends the refill when the magazine is full or no stack is left. Otherwise the steering missed, as on a co-op client, whose writes reach only its replicated copy, and a new load goes on from the current stack.
	-- TODO co-op client: the ended state can replicate before the last round's inventory changes, so this may ask again for the emptied stack and stop with "load didn't start". Wait for the magazine's fill to reach MagRoundsAtStart + RoundsDone first.
	request(comp)
end

--- Game thread, every frame.
function M.tick()
	if not session then return end
	-- An error would otherwise repeat every frame.
	if not util.safe("mag refill", follow) then stop("error") end
end

--- Define the Refill Magazine action.
function M.install()
	registry.define("LikhosMagRefill", {
		-- The key is a single control: it cancels any running load or unload, the player's own included, as the tile's X does, before it starts anything.
		press = function()
			local comp = player.inventory()
			if comp and comp:IsMagLoadActive() then
				comp:CancelMagLoad()
				stop("pressed during a load")
			elseif session then
				-- TODO co-op client: a press before the session's load replicates back finds nothing to cancel, and the load then runs unattended. Keep a pending cancel for the magazine and stack until START_WAIT_S runs out.
				stop("pressed again")
			else
				start()
			end
		end,
		reset = function() stop("reset") end,
	})
end

return M
