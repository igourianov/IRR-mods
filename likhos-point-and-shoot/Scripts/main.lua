-- likhos-point-and-shoot : tactical shortcuts, control and inventory tweaks for Incursion Red River.
--
-- Entry point. UE4SS loads this once at startup for every enabled mod.
-- Hot reload (Ctrl+R in the UE4SS console) re-runs this file, so keep it idempotent: no duplicate registrations, no duplicate loops.

local log      = require("lib.log")
local util     = require("lib.util")
-- Before the other modules: core.triggers reads config values when it loads.
local config   = util.load_config()
local player   = require("core.player")
local input    = require("core.input")
local triggers = require("core.triggers")
local registry = require("core.registry")
local keymap   = require("keybinds.map")
local magnifier = require("actions.magnifier")
local point_aim_devices = require("actions.point_aim_devices")
local mag_refill = require("actions.mag_refill")
local voice_indicator = require("hud.voice_indicator")
local ptt_static = require("audio.ptt_static")

--- The binds of keybinds/map.lua whose action a feature module defined, so a feature its config flag leaves out has no bind. Binds take their keys from the controls menu and are polled from the tick loop, so they get a release event.
local function active_binds()
	local active = {}
	for _, bind in ipairs(keymap.BINDS) do
		if registry.defines(bind.name) then
			active[#active + 1] = bind
			log.info("registered bind '%s' (polled)", bind.name)
		else
			log.debug("bind '%s' has no action defined", bind.name)
		end
	end
	log.info("%d of %d bind(s) active", #active, #keymap.BINDS)
	return active
end

local loop_handle = nil

local function start_tick_loop(binds)
	if loop_handle then return end

	-- LoopAsync runs its callback on UE4SS's async thread. Calling ExecuteInGameThread from there every tick corrupted the Lua state (random crashes inside UE4SS's Lua runtime).
	-- This timer runs on the game thread only.
	-- It runs every frame because PointAim holds IA_Aim with a one-frame press, and a frame without one reads as releasing aim. A fixed-delay loop jittered aim above 60 fps.
	-- UE4SS cancels the mod's delayed actions on unload, so a hot reload needs no explicit cancel. This build has no ModRef:OnUnload despite Types.lua declaring it.
	loop_handle = LoopInGameThreadAfterFrames(1, function()
		util.safe("tick", function()
			input.poll(binds)
			triggers.tick(binds)
			point_aim_devices.tick()
			mag_refill.tick()
			if config.voice_indicator then voice_indicator.tick() end
			if config.ptt_static then ptt_static.tick() end
		end)
	end)
	log.debug("tick loop started, every frame")
end

local function init()
	log.setup("PointAndShoot", config.log_level)
	log.info("loading")

	if not config.enabled then
		log.warn("config.enabled is false - loaded inert")
		return
	end

	player.watch(function()
		triggers.reset()
		registry.reset()
		magnifier.reset()
		point_aim_devices.reset()
		voice_indicator.reset()
		-- A hot reload needs no call: the registration lives in the engine's user settings, not in Lua.
		keymap.when_live("controller")
	end)
	require("keybinds.menu").install()
	if config.keybind_fixes then require("keybinds.key_button").install() end
	require("actions.point_aim").install()
	require("actions.device_menu").install()
	require("actions.white_light").install()
	require("actions.fire_mode").install()
	require("actions.consumables").install()
	require("actions.smart_grenade").install()
	mag_refill.install()
	require("world.instant_interact").install()
	if config.hold_breath then require("actions.hold_breath").install() end
	if config.magnifier_zoom then magnifier.install() end
	if config.low_ready_default then require("pose.low_ready").install() end
	if config.sprint_cancels_crouch then require("pose.sprint_stand").install() end
	if config.objective_marker then require("world.objective_marker").install() end
	if config.whole_uses then require("inventory.tile_counts").install() end
	if config.mag_ring_fill then require("inventory.mag_ring").install() end
	if config.quick_sell then require("inventory.quick_sell").install() end
	if config.hide_sell_menu then require("inventory.quick_sell").hide_menu() end
	if config.quick_slot_refill then require("inventory.quick_slots").install() end
	if config.reload_swap then require("inventory.reload_swap").install() end
	if config.clock_24h then require("hud.clock").install() end
	if config.temp_health_color then require("hud.temp_health").install() end
	if config.voice_indicator then voice_indicator.install() end
	if config.player_body_volume then require("audio.body").install() end

	local binds = active_binds()
	if #binds > 0 or config.voice_indicator or config.ptt_static then start_tick_loop(binds) end

	RegisterConsoleCommandHandler("kb_status", function()
		log.info("player controller: %s", player.controller() and "acquired" or "none")
		for _, b in ipairs(keymap.BINDS) do
			log.info("  %-28s %-12s %s", b.name, keymap.describe(b.name), registry.defines(b.name) and "on" or "off")
		end
		return true
	end)

	log.info("ready. console command: kb_status")
end

-- On Ctrl+R UE4SS runs this file off the game thread while the game thread keeps running the mod's hooks and queued actions against the same Lua state, which corrupts it.
-- Init runs as one game-thread action, so nothing of the mod's runs on the game thread until it returns.
ExecuteInGameThread(function() util.safe("init", init) end)
