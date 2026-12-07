-- pose/low_ready.lua : low ready is the weapon's resting position (docs/solutions/low-ready-default.md).
--
-- Every game name here comes from docs/solutions/low-ready-default.md.
-- Starts low ready itself after every ability end, since the game's own auto low ready never lowers the gun while the character moves.
-- The menu's auto low ready toggle stays the player's switch for it.
-- Holds no UObject between ability ends.

local log    = require("lib.log")
local hook   = require("lib.hook")
local util   = require("lib.util")
local player = require("core.player")

local M = {}

local hooks = hook.new("low ready default", "the game's own auto low ready stays")

local HOOK_FN = "/Script/Test_C.FirstPersonAutoLowReady:OnAbilityEnded"
local RUN_TAG = "Character.Abilities.Active.Running.Wants To Run"
-- The shortest wait that lets the run to walk transition finish. Shorter makes the gun dip as the run ends.
local RUN_DELAY_MS = 150
local HOLSTERING_TAG = { TagName = FName("Character.Abilities.Active.Holstering") }

-- Counts ability ends, so a start still pending from an earlier end skips itself.
local pending = 0

local function try_low_ready(auto, id)
	if id ~= pending or not util.valid(auto) then return end
	if not auto.FirstPersonCoreComponent.ControllerSettings.bAutoLowReadyOnIdle then return end
	local abilities = auto.GameplayAbilityComponent
	local low_ready = auto.LowReadyAbilityTag
	-- The start check allows low ready while it is already active, and also during holstering.
	if abilities:IsAbilityActiveByTag(low_ready) or abilities:IsAbilityActiveByTag(HOLSTERING_TAG) then return end
	if not abilities:CanStartAbilityByTag(low_ready, false) then return end
	abilities:TryStartAbilitiesByTag(low_ready)
end

local function on_ability_ended(context, ability_tag)
	local auto = context:get()
	-- A co-op host runs the other players' abilities too. Their ends must neither lower their guns nor cancel the local pending start.
	local owner = auto.FirstPersonCoreComponent:GetOwner()
	local pawn = player.pawn()
	if not (pawn and util.valid(owner) and owner:GetAddress() == pawn:GetAddress()) then return end
	pending = pending + 1
	local id = pending
	local start = hooks.guard(function() try_low_ready(auto, id) end)
	-- One frame is the earliest the start check allows. A later start shows the raised pose first.
	-- After a run, a one frame start dips the gun through the run to walk transition.
	if ability_tag:get().TagName:ToString() == RUN_TAG then
		ExecuteInGameThreadWithDelay(RUN_DELAY_MS, start)
	else
		ExecuteInGameThreadAfterFrames(1, start)
	end
end

--- Hook the auto low ready's ability end handler. The class is native.
function M.install()
	hooks.install(HOOK_FN, nil, function() end, on_ability_ended)
end

return M
