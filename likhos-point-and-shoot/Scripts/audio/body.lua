-- audio/body.lua : every sound on the local player's own Wwise emitter, footsteps, breathing, hit reacts and the rest, plays at config.player_body_volume percent.
-- Design: docs/solutions/player-footsteps-volume.md
--
-- Every game name here comes from that doc.
-- Holds no UObject between calls.

local log    = require("lib.log")
local util   = require("lib.util")
local hook   = require("lib.hook")
local player = require("core.player")
local config = require("config")

local M = {}

local hooks = hook.new("body volume", "player body sounds keep the game's volume")

local CHARACTER_NAME = "BP_IRR_PlayerCharacter_C"
local CHARACTER_CLASS = "/Game/Blueprints/Gameloop/BP_IRR_PlayerCharacter." .. CHARACTER_NAME
-- The player Blueprint's only AkComponent, AdvancedAk_Player. Player_Footsteps, breathing and hit reacts all play on it.
local EMITTER_CLASS = "/Script/Test_C.AdvancedAkComponent"

-- Output bus volume, 0 to 1, set by install().
local volume = nil

-- Teammates' pawns in co-op are player characters too, and keep the game's volume.
local function apply(pawn, source)
	if not (util.valid(pawn) and pawn:IsLocallyControlled()) then return end
	local emitter = util.component(pawn, EMITTER_CLASS)
	if not emitter then error("no " .. EMITTER_CLASS .. " on " .. util.path(pawn)) end
	emitter:SetOutputBusVolume(volume)
	log.debug("body volume: %s at %.2f on %s", util.path(emitter), volume, source)
end

function M.install()
	local setting = config.player_body_volume
	local percent = tonumber(setting)
	if not (percent and percent >= 0 and percent <= 200) then
		log.error("body volume: player_body_volume '%s' is not a number from 0 to 200, player body sounds keep the game's volume", tostring(setting))
		return
	end
	if percent == 100 then return end
	volume = percent / 100

	-- Which of the two runs on the local machine for the local pawn, alone and in co-op, isn't settled. Applying twice is harmless.
	for _, event in ipairs({ "ReceivePossessed", "OnPossessed_Client" }) do
		hooks.install(CHARACTER_CLASS .. ":" .. event, CHARACTER_CLASS, function(context)
			apply(context:get(), event)
		end)
	end
	-- A hot reload, or an init after the pawn was possessed, finds the pawn already in place.
	-- Outside a level with a player the pawn isn't a player character.
	hooks.try(function()
		local pawn = player.pawn()
		if pawn and util.class_name(pawn) == CHARACTER_NAME then apply(pawn, "install") end
	end)
end

return M
