-- pose/hand_off.lua : the hold pose that takes the support hand off the weapon, with the open inventory's montages, and puts it back on (docs/solutions/point-aim-device-menu.md).
--
-- Each caller drives a pose of its own, so two keys never undo each other's pose.
-- Holds no UObject between calls.

local log    = require("lib.log")
local util   = require("lib.util")
local player = require("core.player")

local M = {}

local PLAY_MONTAGE = "/Script/Test_C.Default__AsyncAction_PlayMontage"
-- The inventory ability waits for this linked anim graph to play no montage before taking the hand off.
local COMBAT_GRAPH = "Combat"

-- A pose's state: nil, PENDING until it can start, STARTED once its montage plays.
local PENDING, STARTED = "pending", "started"

--- Play one of the weapon's character montage sets the way SGA_OpenInventory_C and SGA_SwitchFireMode_C do.
function M.play_montages(pawn, wc, data, set, stop_previous)
	local factory = StaticFindObject(PLAY_MONTAGE)
	local weapon = wc:GetOwner()
	if not (util.valid(factory) and util.valid(weapon)) then return end
	local montages = { TP_Animation = set.TP_Animation, FP_Animation = set.FP_Animation, Weapon_Animation = set.Weapon_Animation }
	local proxy = factory:CreateProxyObjectForPlayCharacterMontage(pawn, weapon, data:GetLinkedAnimGraph(), FName("None"), montages, 1.0, stop_previous, false, true)
	if util.valid(proxy) then proxy:Activate() end
end

local function linked_anim(pawn, tag)
	local mesh = pawn.Mesh
	local anim = util.valid(mesh) and mesh:GetLinkedAnimGraphInstanceByTag(tag)
	return util.valid(anim) and anim or nil
end

--- A hand-off pose for one caller, named `name` in log lines.
--- start asks for the pose, update starts a pending one once no montage is in the way and runs every tick the caller holds it, stop puts the hand back on and clear forgets the pose without playing anything.
function M.new(name)
	local pose = nil
	local self = {}

	function self.update()
		if pose ~= PENDING then return end
		local pawn = player.pawn()
		local wc = player.weapon_component()
		if not (pawn and wc) then return end
		local anim = linked_anim(pawn, FName(COMBAT_GRAPH))
		if not anim or anim:IsAnyMontagePlaying() then return end
		local data = wc:GetWeaponDataAsset()
		if not util.valid(data) then return end

		M.play_montages(pawn, wc, data, data:GetNoMagMontageSet().HandOffMontageSet, false)
		pose = STARTED
		log.debug("%s: hand off", name)
	end

	function self.start()
		pose = PENDING
		self.update()
	end

	--- Put the hand back on, as the closing inventory does, while the equipped weapon's hand-off montage still holds the pose.
	function self.stop()
		local started = pose == STARTED
		pose = nil
		if not started then return end
		local pawn = player.pawn()
		local wc = player.weapon_component()
		local data = wc and wc:GetWeaponDataAsset()
		if not (pawn and util.valid(data)) then return end

		local set = data:GetNoMagMontageSet()
		local off = set.HandOffMontageSet.FP_Animation
		local anim = linked_anim(pawn, data:GetLinkedAnimGraph())
		local active = anim and anim:GetCurrentActiveMontage()
		-- The hand-off montage stops on its last frame, so Montage_IsPlaying is false while it holds the pose. It stays the active montage until another replaces it.
		-- A montage that cut in, or a swapped weapon's, leaves nothing to undo.
		if not (util.valid(off) and util.valid(active) and active:GetFullName() == off:GetFullName()) then return end
		M.play_montages(pawn, wc, data, set.HandOnMontageSet, true)
		log.debug("%s: hand on", name)
	end

	function self.clear()
		pose = nil
	end

	return self
end

return M
