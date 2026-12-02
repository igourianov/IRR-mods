-- pose/sprint_stand.lua : the run mode's sprint gesture made while crouched ends the crouch and starts a sprint (docs/solutions/sprint-cancels-crouch-1405.md).
--
-- Every game name here comes from docs/solutions/sprint-cancels-crouch-1405.md (Game facts).
-- The gesture is read from the Run key, since with toggle run on a crouched tap and hold leave the same tags.
-- Holds no UObject between calls.

local log      = require("lib.log")
local util     = require("lib.util")
local player   = require("core.player")
local registry = require("core.registry")

local M = {}

local CORE_COMP = "/Script/Test_C.FirstPersonCoreComponent"
local SGA_CROUCH = "/Game/Blueprints/SimpleGameplayAbilitySystem/Abilities/SGA_Crouch.SGA_Crouch_C"
local SPRINT_CDO = "/Game/Blueprints/SimpleGameplayAbilitySystem/Abilities/SGA_Sprint.Default__SGA_Sprint_C"
local RUN_NAME = "Character.Abilities.Active.Running.Wants To Run"
local IS_RUNNING_NAME = "Character.Abilities.Active.Running.Is Running"
local CROUCHING_NAME = "Character.Abilities.Active.Crouching"

--- Whether the vanilla run mode setting is toggle. Run's tag is the setting's key in the Toggles map.
local function toggle_run(pawn)
	local core = util.component(pawn, CORE_COMP)
	if not core then return false end
	local on = false
	core.ControllerSettings.Toggles:ForEach(function(key, value)
		if key:get().TagName:ToString() == RUN_NAME then on = value:get() end
	end)
	return on
end

local function start_sprint()
	local pawn = player.pawn()
	if not pawn then return end
	local tags = pawn:GetGameplayTagsComponent()
	local abilities = pawn:GetAbilityComponent()
	local crouch_class = StaticFindObject(SGA_CROUCH)
	local sprint_cdo = StaticFindObject(SPRINT_CDO)
	if not (util.valid(tags) and util.valid(abilities) and util.valid(crouch_class) and util.valid(sprint_cdo)) then return end

	local crouching, running, is_running = false, false, false
	tags.OwnedGameplayTags.GameplayTags:ForEach(function(_, elem)
		local name = elem:get().TagName:ToString()
		crouching = crouching or name == CROUCHING_NAME
		running = running or name == RUN_NAME
		is_running = is_running or name == IS_RUNNING_NAME
	end)
	-- Is Running is missing while standing still or out of stamina, where a sprint can't start either.
	if not (crouching and running and is_running) then return end

	local crouch = util.find(abilities.ActiveAbilities, function(ability) return ability:IsA(crouch_class) end)
	if not crouch then return end
	-- StopAbilitiesByTag leaves an active crouch running.
	crouch:FinishAbility(true)
	-- A tag container built as a Lua table adds nothing. Sprint's defaults hold one with only its tag, and an empty one.
	tags:UpdateGameplayTags(sprint_cdo.GrantedAbilityTags, sprint_cdo.BlockAbilitiesWithTags)
	log.debug("crouched sprint gesture: crouch finished, sprint requested")
end

--- Phase function that acts only when `toggle` matches the run mode, whose sprint gesture this phase is.
local function gesture(toggle)
	return function()
		local pawn = player.pawn()
		if not pawn or toggle_run(pawn) ~= toggle then return end
		-- A frame later, so the game has handled the same press and had its chance to add Is Running.
		ExecuteInGameThreadAfterFrames(1, function() util.safe("sprint stand", start_sprint) end)
	end
end

--- Define the Run action: a double tap sprints with toggle run off, a hold with it on.
function M.install()
	registry.define("IA_Run", {
		double_tap = gesture(false),
		hold = gesture(true),
	})
end

return M
