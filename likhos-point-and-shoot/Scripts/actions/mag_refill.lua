-- actions/mag_refill.lua : the Refill Magazine key loads the fullest magazine in the rig or pockets from loose ammo anywhere in the inventory, or only in the rig and pockets when config.restrict_ammo_source is set, through a timed magazine load of its own (docs/solutions/mag-refill-owned.md).
-- config.mag_refill_ammo picks the order of the ammo types, or mixes them in shares.
--
-- Game names come from docs/modding-findings.md (Items, Magazines and ammo).
-- The refill writes a load operation into the inventory component and publishes it as replication does, so vanilla brings the holster, ring, X, sound and interruptions, in a raid and in the hideout alike.
-- The component never lands a round of it: the refill loads each round itself at vanilla's pace, from the stack it picks for that round.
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
local END_NONE, END_COMPLETED = 0, 1
-- SecondsPerRound the operation carries. The component lands rounds itself on a timer it sets from this, and ends an operation it didn't start with MagMoved once a round is due.
local NEVER_S = 100000
-- Vanilla's pace when the component's ability can't be read: SimpleGameplayAbility_LoadMagazine's LoadSecondsPerRound, LoadIntervalScale and LoadRampRounds.
local PACE = { LoadSecondsPerRound = 0.25, LoadIntervalScale = 0.75, LoadRampRounds = 20 }

-- config.mag_refill_ammo values. order: the sign on penetration when types are sorted ascending. weight: a type's target weight from its loose rounds at start.
-- Weight 0 ties every type on every round, so the first type in order with stacks left takes it.
local MODES = {
	best      = { order = -1, weight = function() return 0 end },
	worst     = { order = 1,  weight = function() return 0 end },
	mix_even  = { order = -1, weight = function() return 1 end },
	mix_ratio = { order = -1, weight = function(rounds) return rounds end },
}

-- The running refill, or nil.
-- mag: guid.str UID. mag_where: its holder and slot when the session took it, so a move ends the refill.
-- types: ammo types in order. Each has id, stacks (source UIDs in use order), at (index of the current stack, past the end once the last is used up), rounds (loose rounds at start), weight and loaded (rounds this refill loaded from it).
-- serial: Serial of the session's operation. done: rounds loaded. pace: vanilla's pace values. next_at: os.clock() the next round is due, nil until the hands are ready.
-- lit: UIDs of the stacks whose tiles the session set flashing.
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

--- Ammo types for the magazine in order, each with its source UIDs in use order and its loose rounds: loose stacks the magazine takes, of its caliber, held in the containers of only when given.
--- Types go by penetration times order ascending, then by tag. A type's stacks go smallest first.
---@return { id: string, stacks: string[], rounds: integer }[]
local function pick_types(comp, items, storages, mag_key, only, order)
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
	-- Sorted by tag before count, so a type's stacks sit together.
	local types = {}
	for _, c in ipairs(candidates) do
		if caliber(c.id) == want then
			local ammo = types[#types]
			if not (ammo and ammo.id == c.id) then
				ammo = { id = c.id, stacks = {}, rounds = 0 }
				types[#types + 1] = ammo
			end
			ammo.stacks[#ammo.stacks + 1] = c.key
			ammo.rounds = ammo.rounds + c.count
		end
	end
	return types
end

--- The fullest magazine directly in the rig or pockets that isn't full and has ammo, first in grid order on a tie, with its ammo types.
---@return string? uid
---@return { id: string, stacks: string[], rounds: integer }[]? types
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
		local types = pick_types(comp, items, storages, mag.key, only, order)
		if #types > 0 then return mag.key, types end
	end
	return nil
end

--- Move each type past stacks that are gone, empty or no longer a valid source.
--- A stack leaves the inventory with its last round, and one moved since the refill started may now sit in a magazine or outside the allowed containers.
local function advance(items, only)
	for _, ammo in ipairs(session.types) do
		local key = ammo.stacks[ammo.at]
		while key do
			local entry = items[key]
			if entry and entry.item.Count > 0 and loose_in(items, entry, only) then break end
			if entry then log.debug("MagRefill: skipped stack %s, no longer a valid source", id_of(entry.item)) end
			ammo.at = ammo.at + 1
			key = ammo.stacks[ammo.at]
		end
	end
end

--- The type the next round takes: the one furthest below its target share of the rounds loaded from the types with stacks left, the first in order on a tie. Nil once every type is used up.
local function next_type()
	local loaded, weight = 0, 0
	for _, ammo in ipairs(session.types) do
		if ammo.stacks[ammo.at] then loaded, weight = loaded + ammo.loaded, weight + ammo.weight end
	end
	local pick, pick_score
	for _, ammo in ipairs(session.types) do
		if ammo.stacks[ammo.at] then
			-- The type's shortfall after one more round, scaled by the total weight to stay in integers.
			local score = ammo.weight * (loaded + 1) - ammo.loaded * weight
			if not pick or score > pick_score then pick, pick_score = ammo, score end
		end
	end
	return pick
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

--- Flash the tiles of the active stacks, the current stack of every type the next rounds can come from, and release those that stopped being active.
--- Vanilla flashes no stack of an operation it didn't start. Set again every round for tiles built since, as when the inventory opens.
local function sync_tiles(next_ammo)
	local active, states = {}, {}
	for key in pairs(session.lit) do states[key] = PICKUP_NONE end
	for _, ammo in ipairs(session.types) do
		local key = ammo.stacks[ammo.at]
		-- Only a mix mode gives weight, so "best" and "worst" have the next type's stack alone.
		if key and (ammo == next_ammo or ammo.weight > 0) then
			active[key] = true
			states[key] = PICKUP_PENDING
		end
	end
	session.lit = active
	set_tiles(states)
end

local function stop(reason)
	if not session then return end
	local states = {}
	for key in pairs(session.lit) do states[key] = PICKUP_NONE end
	-- Cleared first, so a failure to release the tiles still ends the refill.
	session = nil
	log.debug("MagRefill: stopped, %s", reason)
	set_tiles(states)
end

--- Apply writes, a list of { field, value } in order, to the component's operation and call its OnRep with the operation as it was, as replication does on a client.
--- The OnRep is what starts the hands, refreshes the ring and plays the round sound.
local function publish(comp, writes)
	local op = comp.MagLoadOperation
	local old = {
		Mode = op.Mode, Serial = op.Serial, MagUID = guid.copy(op.MagUID), MagIdentifier = { TagName = op.MagIdentifier.TagName },
		AmmoUID = guid.copy(op.AmmoUID), RoundsDone = op.RoundsDone, RoundsTotal = op.RoundsTotal, bWaitingForHands = op.bWaitingForHands,
		MagRoundsAtStart = op.MagRoundsAtStart, MagCapacity = op.MagCapacity, SecondsPerRound = op.SecondsPerRound,
		RoundStartServerTime = op.RoundStartServerTime, EndReason = op.EndReason,
	}
	for _, write in ipairs(writes) do op[write[1]] = write[2] end
	comp:OnRep_MagLoadOperation(old)
end

--- The next round: the magazine's entry, fill and capacity with the type and stack entry it comes from, read from the index given or a fresh one.
--- Nil with the reason once the refill is over, and with true when it is over because the magazine is full or no stack is left.
---@return { mag: table, fill: integer, capacity: integer, ammo: table, source: table }?
---@return string? reason
---@return boolean? completed
local function next_round(comp, items, storages)
	if not items then items, storages = index(comp) end
	local mag = items[session.mag]
	if not (mag and where(mag) == session.mag_where) then return nil, "magazine gone or moved", false end
	local fill, capacity = fill_of(storages[session.mag])
	if not fill then return nil, "magazine has no ammo storage", false end
	if fill >= capacity then return nil, "magazine full", true end
	advance(items, config.restrict_ammo_source and inventory.rig_and_pockets(comp) or nil)
	local ammo = next_type()
	if not ammo then return nil, "out of ammo", true end
	return { mag = mag, fill = fill, capacity = capacity, ammo = ammo, source = items[ammo.stacks[ammo.at]] }
end

--- End the session's operation: completed as vanilla completes a load, otherwise cancelled.
local function finish(comp, reason, completed)
	if completed then
		publish(comp, { { "Mode", MODE_NONE }, { "EndReason", END_COMPLETED } })
	else
		comp:CancelMagLoad()
	end
	stop(reason)
end

--- Seconds the round after done rounds takes: vanilla's per-round time, shortened linearly over the ramp.
local function round_time(done)
	local pace = session.pace
	local ramp = math.min(done, pace.LoadRampRounds) / pace.LoadRampRounds
	return pace.LoadSecondsPerRound * (1 - (1 - pace.LoadIntervalScale) * ramp)
end

--- Load one round, publish it and pick the stack for the next one, or end the refill.
local function load_round(comp)
	local round, reason, completed = next_round(comp)
	if not round then
		finish(comp, reason, completed)
		return
	end
	comp:RequestInternalReload(round.source.item, guid.copy(round.mag.item.ItemUID))
	-- Read afresh: the request updates the arrays the old entries read.
	local items, storages = index(comp)
	if (fill_of(storages[session.mag]) or 0) <= round.fill then
		finish(comp, "round not loaded", false)
		return
	end
	round.ammo.loaded = round.ammo.loaded + 1
	session.done = session.done + 1

	-- Picked now, so the operation names the next stack and the refill ends with its last round rather than one round later.
	local after
	after, reason, completed = next_round(comp, items, storages)
	local writes = { { "RoundsDone", session.done } }
	if after then writes[2] = { "AmmoUID", guid.copy(after.source.item.ItemUID) } end
	publish(comp, writes)
	if not after then
		finish(comp, reason, completed)
		return
	end
	session.next_at = os.clock() + round_time(session.done)
	sync_tiles(after.ammo)
end

--- Vanilla's pace, read from the component's ability.
local function pace_of(comp)
	local ability = comp.MagLoadAbility
	if not util.valid(ability) then return PACE end
	local pace = {}
	for name in pairs(PACE) do pace[name] = ability[name] end
	return pace
end

--- The server's clock, which the operation's round start is kept in.
local function server_time()
	local pawn = player.pawn()
	local world = pawn and pawn:GetWorld()
	local state = util.valid(world) and world.GameState or nil
	return util.valid(state) and state:GetServerWorldTimeSeconds() or 0
end

--- Game thread.
local function start()
	local comp = player.inventory()
	if not comp then
		log.debug("MagRefill: no inventory")
		return
	end
	local items, storages = index(comp)
	local mode = MODES[config.mag_refill_ammo] or MODES.best
	local mag_key, types = pick_mag(comp, items, storages, mode.order)
	if not mag_key then
		log.debug("MagRefill: no magazine with ammo to fill in the rig or pockets")
		return
	end
	local available = 0
	for _, ammo in ipairs(types) do
		ammo.at, ammo.weight, ammo.loaded = 1, mode.weight(ammo.rounds), 0
		available = available + ammo.rounds
	end
	local op = comp.MagLoadOperation
	session = { mag = mag_key, mag_where = where(items[mag_key]), types = types, serial = op.Serial + 1, done = 0, pace = pace_of(comp), lit = {} }

	local round, reason = next_round(comp)
	if not round then
		stop(reason)
		return
	end
	local mag = round.mag.item
	log.debug("MagRefill: filling %s %d/%d from %d ammo type(s)", id_of(mag), round.fill, round.capacity, #types)
	-- Mode goes last: the operation counts as running once it is Load.
	publish(comp, {
		{ "Serial", session.serial },
		{ "MagUID", guid.copy(mag.ItemUID) },
		{ "MagIdentifier", { TagName = mag.ItemDefinition.ItemIdentifier.TagName } },
		{ "AmmoUID", guid.copy(round.source.item.ItemUID) },
		{ "RoundsDone", 0 },
		{ "RoundsTotal", math.min(round.capacity - round.fill, available) },
		{ "bWaitingForHands", true },
		{ "MagRoundsAtStart", round.fill },
		{ "MagCapacity", round.capacity },
		{ "SecondsPerRound", NEVER_S },
		{ "RoundStartServerTime", server_time() },
		{ "EndReason", END_NONE },
		{ "Mode", MODE_LOAD },
	})
	sync_tiles(round.ammo)
end

--- Follow the session's operation: end the refill once something else ended or replaced it, and load a round whenever one is due after the hands are ready.
local function follow()
	local comp = player.inventory()
	if not comp then
		stop("no inventory")
		return
	end
	local op = comp.MagLoadOperation
	if op.Serial ~= session.serial or op.Mode ~= MODE_LOAD then
		stop(string.format("load ended or replaced, serial %d mode %d reason %d", op.Serial, op.Mode, op.EndReason))
		return
	end
	-- TODO co-op client: the hands-ready call reaches a server that has no such operation, so bWaitingForHands may never clear on a client. Clear it after a timeout if the co-op test shows that, or fall back to a vanilla started load on a client.
	if op.bWaitingForHands then return end
	local now = os.clock()
	if not session.next_at then
		session.next_at = now + round_time(0)
	elseif now >= session.next_at then
		load_round(comp)
	end
end

--- Game thread, every frame.
function M.tick()
	if not session then return end
	-- An error would otherwise repeat every frame.
	if util.safe("mag refill", follow) then return end
	local serial = session and session.serial
	-- The operation never lands a round itself, so left running it would keep the weapon holstered.
	-- Cancelled before the stop, whose tile release may fail the same way the follow did.
	util.safe("mag refill cancel", function()
		local comp = player.inventory()
		local op = comp and comp.MagLoadOperation
		if op and op.Serial == serial and op.Mode == MODE_LOAD then comp:CancelMagLoad() end
	end)
	stop("error")
end

--- Define the Refill Magazine action.
function M.install()
	registry.define("LikhosMagRefill", {
		-- The key is a single control: it cancels any running load or unload, the refill's own and the player's, as the tile's X does, before it starts anything.
		press = function()
			local comp = player.inventory()
			if comp and comp:IsMagLoadActive() then
				comp:CancelMagLoad()
				stop("pressed during a load")
			else
				stop("pressed again")
				start()
			end
		end,
		reset = function() stop("reset") end,
	})
end

return M
