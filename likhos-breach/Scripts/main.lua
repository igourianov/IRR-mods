-- likhos-breach : shotgun slugs shoot key-locked doors open in Incursion Red River (docs/solutions/shotgun-breach.md).
--
-- Entry point. UE4SS loads this once at startup for every enabled mod.
-- Hot reload (Ctrl+R in the UE4SS console) re-runs this file, so keep it idempotent: no duplicate registrations.

local log    = require("lib.log")
local util   = require("lib.util")
local config = util.load_config()

local function init()
	log.setup("Breach", config.log_level)
	log.info("loading")

	if not config.enabled then
		log.warn("config.enabled is false - loaded inert")
		return
	end

	require("world.breach").install()
	log.info("ready")
end

-- On Ctrl+R UE4SS runs this file off the game thread while the game thread keeps running the mod's hooks against the same Lua state, which corrupts it.
-- Init runs as one game-thread action, so nothing of the mod's runs on the game thread until it returns.
ExecuteInGameThread(function() util.safe("init", init) end)
