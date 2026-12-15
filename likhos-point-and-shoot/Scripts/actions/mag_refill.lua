-- actions/mag_refill.lua : the Refill Magazine key loads the fullest magazine in the rig or pockets one round at a time from loose ammo anywhere in the inventory, or only in the rig and pockets when config.restrict_ammo_source is set (docs/solutions/mag-refill.md).
--
-- Game names come from docs/modding-findings.md (Items, Magazines and ammo).
-- A press starts a refill and a second press ends it. tick() runs it from main.lua's frame loop, since the bind's own phases run only while the key is down.
-- Holds no UObject between frames: the session keeps item UIDs and re-reads both items every round.

local log       = require("lib.log")
local util      = require("lib.util")
local guid      = require("lib.guid")
local config    = require("config")
local player    = require("core.player")
local inventory = require("inventory.inventory")
local registry  = require("core.registry")

local M = {}

local LIBRARY      = "/Script/Test_C.Default__InventoryFunctionLibrary"
local AMMO         = "Inventory.Items.Ammunition.Rounds."
local MAG          = "Inventory.Items.Attachments.Mag."
local WEAPON       = "Inventory.Items.Weapons."
-- Settings class of a magazine's own storage.
local MAG_STORAGE  = "U_Ammunition_C"
-- Config class of an ammo definition's penetration stat.
local PENETRATION  = "U_Penetration_C"
local TILE         = "W_InventoryItem_C"
local LOAD_SOUND   = "/Game/WwiseAudio/Events/Default_Work_Unit/Weapons/Firearms/Play_SKS_LoadBullet.Play_SKS_LoadBullet"
-- EPickupState. Pending is the in-use state the SKS reload puts on its ammo stack's tiles.
local NONE, PENDING = 0, 1
local ZERO_GUID = { A = 0, B = 0, C = 0, D = 0 }
local ROUND_S = config.mag_refill_round_ms / 1000

-- The running refill, or nil.
-- mag and source: guid.str UIDs. where: the item's holder and slot when the session took it, so a move ends the refill.
-- sources: the source UIDs in use order, at: index of the current one, past the end once the last is used up.
-- fill: the magazine's rounds before the last request, nil before the first. next_at: os.clock() when the next round runs.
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

--- Set every live tile of the items under uids to state.
--- The lock lives on the tiles only, so a tile built later, as when the inventory opens, needs it set again.
local function set_tiles(uids, state)
	for _, tile in ipairs(FindAllOf(TILE) or {}) do
		if util.valid(tile) and uids[guid.str(tile.ContainerItem.ItemUID)] then
			tile:HandlePickupStateUpdated({ State = state, ReplicationUID = ZERO_GUID })
		end
	end
end

local function stop(reason)
	if not session then return end
	local uids = { [session.mag] = true }
	local source = session.sources[session.at]
	if source then uids[source] = true end
	-- Cleared first, so a failure to release the tiles still ends the refill.
	session = nil
	log.debug("MagRefill: stopped, %s", reason)
	set_tiles(uids, NONE)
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

--- Source UIDs for the magazine in use order: loose stacks the magazine takes, of its caliber, held in the containers of only when given, by penetration as config says, then smallest stack first.
---@return string[]
local function pick_sources(comp, items, storages, mag_key, only)
	local storage = storages[mag_key]
	local loaded = storage.ContainerItems
	local want = #loaded > 0 and caliber(id_of(loaded[1])) or nil
	-- Sorted ascending, so "best" negates penetration to put the highest first.
	local sign = config.mag_refill_ammo == "worst" and 1 or -1

	local candidates = {}
	for key, entry in pairs(items) do
		local item = entry.item
		local id = id_of(item)
		if id:sub(1, #AMMO) == AMMO and item.Count > 0 and (not want or caliber(id) == want) and loose_in(items, entry, only)
			and comp:IsContainerSupportingItem(storage, 0, item) then
			candidates[#candidates + 1] = { key = key, id = id, count = item.Count, rank = sign * penetration(item.ItemDefinition), n = #candidates }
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
	local out = {}
	for _, c in ipairs(candidates) do
		if caliber(c.id) == want then out[#out + 1] = c.key end
	end
	return out
end

--- The fullest magazine directly in the rig or pockets that isn't full and has ammo, first in grid order on a tie, with its sources.
---@return string? uid
---@return string[]? sources
local function pick_mag(comp, items, storages)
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
		local sources = pick_sources(comp, items, storages, mag.key, only)
		if #sources > 0 then return mag.key, sources end
	end
	return nil
end

--- Game thread.
local function start()
	local comp = player.inventory()
	if not comp then
		log.debug("MagRefill: no inventory")
		return
	end
	local items, storages = index(comp)
	local mag, sources = pick_mag(comp, items, storages)
	if not mag then
		log.debug("MagRefill: no magazine with ammo to fill in the rig or pockets")
		return
	end

	local mag_entry, first = items[mag], sources[1]
	local first_entry = items[first]
	session = {
		mag = mag, mag_where = where(mag_entry),
		sources = sources, at = 1, source_where = where(first_entry),
		next_at = os.clock() + ROUND_S,
	}
	set_tiles({ [mag] = true, [first] = true }, PENDING)
	log.debug("MagRefill: filling %s from %d stack(s), first %s", id_of(mag_entry.item), #sources, id_of(first_entry.item))
end

---@return UObject?
local function load_sound()
	local event = StaticFindObject(LOAD_SOUND)
	if util.valid(event) then return event end
	LoadAsset(LOAD_SOUND)
	event = StaticFindObject(LOAD_SOUND)
	return util.valid(event) and event or nil
end

--- Check the previous round's request, then request the next round.
local function run_round()
	local comp = player.inventory()
	local pawn = player.pawn()
	if not (comp and pawn) then
		stop("no pawn or inventory")
		return
	end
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
	-- Checked a round later rather than at once, so a request the game applies late still counts.
	if session.fill then
		if fill <= session.fill then
			stop("round not loaded")
			return
		end
		local library = StaticFindObject(LIBRARY)
		local sound = load_sound()
		if util.valid(library) and sound then library:PostInventoryAudioEvent(pawn, sound) end
	end
	if fill >= capacity then
		stop("magazine full")
		return
	end
	local source_key = session.sources[session.at]
	if not source_key then
		stop("out of ammo")
		return
	end
	local source = items[source_key]
	if not (source and where(source) == session.source_where) then
		stop("ammo gone or moved")
		return
	end

	-- Set again every round, as the SKS reload does, for tiles built since the last one.
	set_tiles({ [session.mag] = true, [source_key] = true }, PENDING)
	session.fill = fill
	-- Everything from items is read before the request: an entry's item reads the live array, which the request updates at once.
	-- The emptied stack leaves its container's array, so an item after it would then read its neighbour's slot.
	local last = source.item.Count <= 1
	local next_key
	if last then
		local sources = session.sources
		-- Checked again here, as a stack moved since the refill started may now sit in a magazine or outside the allowed containers.
		local only = config.restrict_ammo_source and inventory.rig_and_pockets(comp) or nil
		local next_source
		repeat
			session.at = session.at + 1
			next_key = sources[session.at]
			next_source = next_key and items[next_key]
			if next_source and not loose_in(items, next_source, only) then
				log.debug("MagRefill: skipped stack %s, no longer a valid source", id_of(next_source.item))
				next_source = nil
			end
		until not next_key or next_source
		if next_key then
			session.source_where = where(next_source)
			log.debug("MagRefill: next stack %s", id_of(next_source.item))
		end
	end
	comp:RequestInternalReload(source.item, guid.copy(mag.item.ItemUID))

	if last then
		-- Released here, as a stack the request failed to empty would otherwise stay locked.
		set_tiles({ [source_key] = true }, NONE)
		if next_key then set_tiles({ [next_key] = true }, PENDING) end
	end
end

--- Run a round when one is due. Game thread, every frame.
function M.tick()
	if not session or os.clock() < session.next_at then return end
	session.next_at = os.clock() + ROUND_S
	-- An error would otherwise repeat every round with the tiles locked.
	if not util.safe("mag refill round", run_round) then stop("error") end
end

--- Define the Refill Magazine action.
function M.install()
	registry.define("LikhosMagRefill", {
		press = function()
			if session then stop("pressed again") else start() end
		end,
		reset = function() stop("reset") end,
	})
end

return M
