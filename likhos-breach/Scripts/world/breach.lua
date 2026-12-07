-- world/breach.lua : a player's shotgun slug hitting the lock of a key-locked door may unlock it and swing it ajar (docs/solutions/shotgun-breach.md).
--
-- Every game name here comes from docs/solutions/shotgun-breach.md (Recon).
-- Holds no UObject between impacts. Its only state is the last rolled shot, as plain values.

local log    = require("lib.log")
local util   = require("lib.util")
local hook   = require("lib.hook")
local config = require("config")

local M = {}

local hooks = hook.new("breach", "shooting locks does nothing")

-- EBBullet:OnImpact never reaches a Lua hook. This server RPC runs once per bullet impact.
local IMPACT_FN  = "/Script/Test_C.WeaponComponent:OnBulletImpact_Server"
local DOOR_CLASS = "/Game/Blueprints/InteractionSystem/Actors/Door/BP_Door_Master.BP_Door_Master_C"
local PAWN_CLASS = "/Script/Engine.Pawn"

local SLUG_TAG   = "Inventory.Items.Ammunition.Rounds.12x70.Slug"
local LOCKED_TAG = "Interactable.Door.Locked"
-- Safe keys ("L and C keys"), under any map.
local EXCLUDED_KEYS = { "%.Large Safe Key$", "%.Compact Safe Key$" }

-- Notify names the door's OnReceiveNotify switches on. The vanilla key unlock sends the first, the peek option the second.
local UNLOCK_NOTIFY = "Unlock Door"
local PEEK_NOTIFY   = "Peak Door"

-- A slug going into a door reports two impacts on it in the same frame, sharing the shot's spawn point. Within this window they are one slug.
local SAME_SHOT_SECONDS = 0.1

-- The last shot rolled for: { key = spawn point and door name, time = os.clock() }.
local last_shot = nil

--- True when obj is an instance of the class at class_path. False while that class isn't loaded, since then nothing can be one.
local function is_a(obj, class_path)
	local class = StaticFindObject(class_path)
	return util.valid(class) and obj:IsA(class)
end

--- The door's owned tags hold tag_name.
local function has_tag(door, tag_name)
	local comp = door.BP_GameplayTagsComponent
	if not util.valid(comp) then return false end
	local found = false
	comp.OwnedGameplayTags.GameplayTags:ForEach(function(_, elem)
		if elem:get().TagName:ToString() == tag_name then
			found = true
			return true
		end
	end)
	return found
end

--- The key tag names a key, and not a safe key.
local function breachable_key(key)
	if key == "" or key == "None" then return false end
	for _, pattern in ipairs(EXCLUDED_KEYS) do
		if key:find(pattern) then return false end
	end
	return true
end

--- The first pawn up obj's owner chain, obj included. Nil when the chain has none.
local function owning_pawn(obj)
	-- The weapon component's owner may be the weapon, owned in turn by the pawn.
	for _ = 1, 4 do
		if not util.valid(obj) then return nil end
		if is_a(obj, PAWN_CLASS) then return obj end
		obj = obj:GetOwner()
	end
	return nil
end

local function distance(a, b)
	local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- Runs on every bullet impact in the game, so it reads each param only once the checks before it pass.
-- Params are read here only: the hook is on a native path, so this runs before the body while they hold this impact's values.
local function on_impact(weapon_param, spawn_param, hit_param, _, _, bullet_data_param)
	local bullet_data = bullet_data_param:get()
	if not (util.valid(bullet_data) and bullet_data.ItemIdentifier.TagName:ToString() == SLUG_TAG) then return end
	local hit = hit_param:get()
	local comp = hit.Component:Get()
	local door = util.valid(comp) and comp:GetOwner() or nil
	if not (util.valid(door) and is_a(door, DOOR_CLASS)) then return end
	local name = door:GetFName():ToString()

	if not has_tag(door, LOCKED_TAG) then
		log.debug("slug hit %s: not locked", name)
		return
	end
	local key = door.KeyTag.TagName:ToString()
	if not breachable_key(key) then
		log.debug("slug hit %s: key '%s' not breachable", name, key)
		return
	end

	local pawn = owning_pawn(weapon_param:get())
	if not (pawn and pawn:IsPlayerControlled()) then
		log.debug("slug hit %s: not fired by a player", name)
		return
	end

	local dist = distance(hit.ImpactPoint, door.DoorLockWidget:K2_GetComponentLocation())
	log.debug("slug hit %s: %.1f cm from the lock, radius %s", name, dist, tostring(config.lock_radius))
	if dist > config.lock_radius then return end

	local spawn = spawn_param:get().Translation
	local shot = string.format("%.1f,%.1f,%.1f|%s", spawn.X, spawn.Y, spawn.Z, name)
	local now = os.clock()
	if last_shot and last_shot.key == shot and now - last_shot.time < SAME_SHOT_SECONDS then
		log.debug("slug hit %s: same slug's second impact, no roll", name)
		return
	end
	last_shot = { key = shot, time = now }

	local roll = math.random()
	if roll >= config.unlock_chance then
		log.debug("slug hit %s: roll %.2f failed against %.2f", name, roll, config.unlock_chance)
		return
	end

	door:OnReceiveNotify(pawn, FName(UNLOCK_NOTIFY))
	-- The vanilla key unlock's IA_DeactivateTarget step. Left on, the lock prompt stays and offers its no key option.
	local unlock_target = door.BP_Unlock
	if util.valid(unlock_target) then unlock_target:ToggleInteractionTarget(false) end
	door:OnReceiveNotify(pawn, FName(PEEK_NOTIFY))
	log.debug("breached %s (key '%s'): roll %.2f", name, key, roll)
end

--- Hook the bullet impact. The class is native.
function M.install()
	hooks.install(IMPACT_FN, nil, on_impact)
end

return M
