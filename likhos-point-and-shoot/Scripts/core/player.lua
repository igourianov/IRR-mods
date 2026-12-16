-- core/player.lua : the local player's controller, pawn and the parts features act on, resolved per call.
-- Only the PlayerController is cached: it survives respawns and the pawn does not.

local log  = require("lib.log")
local util = require("lib.util")

local M = {}

local INVENTORY_LIB   = "/Script/Test_C.Default__InventoryFunctionLibrary"
local WEAPON_COMP     = "/Script/Test_C.WeaponComponent"
local CHARACTER       = "/Script/Test_C.IRRBaseCharacter"
-- Holds the player's ControllerSettings.
local CORE_COMP       = "/Script/Test_C.FirstPersonCoreComponent"
local SGA_AIM_CDO     = "/Game/Blueprints/SimpleGameplayAbilitySystem/Abilities/SGA_Aim.Default__SGA_Aim_C"
local INPUT_SUBSYSTEM = "EnhancedInputLocalPlayerSubsystem"
local VOICE_CHAT_SUBSYSTEM = "IRRVoiceChatSubsystem"
local HUD             = "W_InGame_C"

local controller = nil

--- Call on_ready(pc) for the live PlayerController, if any, and for every one constructed after.
function M.watch(on_ready)
	local function ready(pc)
		controller = pc
		log.info("PlayerController acquired: %s", pc:GetFullName())
		util.safe("on_ready", on_ready, pc)
	end

	-- The callback receives the UObject itself, not a RemoteUnrealParam. No :get().
	-- It also fires for each Blueprint subclass's class default object as the class loads.
	-- Those are templates, not live controllers, so skip them by name.
	-- A co-op host also builds a controller for each joining player, and only the local one is the player's.
	-- A listen server marks its own controller local only once its player is assigned, after construction, so the check waits a frame. The controller is passed by path, not held.
	NotifyOnNewObject("/Script/Engine.PlayerController", function(pc)
		if not util.valid(pc) then return end
		if pc:GetFName():ToString():find("^Default__") then return end
		local path = util.path(pc)
		ExecuteInGameThreadAfterFrames(1, function()
			util.safe("player controller", function()
				local live = StaticFindObject(path)
				if util.valid(live) and live:IsLocalController() then ready(live) end
			end)
		end)
	end)

	-- Init runs as a game-thread action, which on reload, and at cold start possibly, comes after the controller is built.
	local pc = M.controller()
	if pc then ready(pc) end
end

---@return UObject?
function M.controller()
	if util.valid(controller) then return controller end
	-- A co-op host also holds a controller for each other player.
	for _, pc in ipairs(FindAllOf("PlayerController") or {}) do
		if util.valid(pc) and pc:IsLocalController() then
			controller = pc
			return pc
		end
	end
	return nil
end

---@return UObject?
function M.pawn()
	local pc = M.controller()
	local pawn = pc and pc.Pawn
	return util.valid(pawn) and pawn or nil
end

--- The player's inventory component, which holds the main containers and the quick slots.
---@return UObject? # nil outside a level with a player
function M.inventory()
	local pc = M.controller()
	local library = StaticFindObject(INVENTORY_LIB)
	if not (pc and util.valid(library)) then return nil end
	local comp = library:GetPlayerInventoryComponent(pc)
	return util.valid(comp) and comp or nil
end

--- The inventory item an actor stands for, such as a weapon or the attachment carrying a tactical device.
---@return StructValue? # its ContainerItem, nil when the actor has no inventory component
function M.item(actor)
	local library = StaticFindObject(INVENTORY_LIB)
	local inventory = util.valid(actor) and util.valid(library) and library:GetInventoryComponent(actor) or nil
	return util.valid(inventory) and inventory.PickUpContainerItem.ContainerItem or nil
end

---@return UObject?
function M.weapon_component()
	local pawn = M.pawn()
	local library = StaticFindObject(INVENTORY_LIB)
	if not (pawn and util.valid(library)) then return nil end
	return util.component(library:GetEquippedWeapon(pawn), WEAPON_COMP)
end

--- The aim ability's tag, Character.Abilities.Active.Aiming.
---@return StructValue? # nil while the ability isn't loaded
function M.aim_tag()
	local cdo = StaticFindObject(SGA_AIM_CDO)
	return util.valid(cdo) and cdo.TagToTriggerAbility or nil
end

--- Whether the player is aiming, whatever started the aim.
function M.aiming()
	local pawn = M.pawn()
	local tag = M.aim_tag()
	local character_class = StaticFindObject(CHARACTER)
	-- A pawn that isn't the game's character, as outside a raid, has no abilities.
	if not (pawn and tag and util.valid(character_class) and pawn:IsA(character_class)) then return false end
	local abilities = pawn:GetAbilityComponent()
	return util.valid(abilities) and abilities:IsAbilityActiveByTag(tag)
end

--- Whether the vanilla toggle setting of the ability tagged tag_name is on, as the aim or run mode. The ability's tag is the setting's key in the Toggles map.
function M.toggle_on(pawn, tag_name)
	local core = util.component(pawn, CORE_COMP)
	if not core then return false end
	local on = false
	core.ControllerSettings.Toggles:ForEach(function(key, value)
		if key:get().TagName:ToString() == tag_name then on = value:get() end
	end)
	return on
end

-- The input subsystem's path, resolved once. Key polling reads the subsystem every frame, and FindFirstOf walks the object array.
-- A path, not the UObject, so nothing is held across a level load.
local subsystem_path = nil

---@return UObject?
function M.input_subsystem()
	local subsystem = subsystem_path and StaticFindObject(subsystem_path)
	if util.valid(subsystem) then return subsystem end
	subsystem = FindFirstOf(INPUT_SUBSYSTEM)
	subsystem_path = util.valid(subsystem) and util.path(subsystem) or nil
	return subsystem_path and subsystem or nil
end

-- The game instance's voice chat subsystem path, resolved once. Voice features read it every frame.
local voice_chat_path = nil

---@return UObject?
function M.voice_chat()
	local subsystem = voice_chat_path and StaticFindObject(voice_chat_path)
	if util.valid(subsystem) then return subsystem end
	subsystem = FindFirstOf(VOICE_CHAT_SUBSYSTEM)
	voice_chat_path = util.valid(subsystem) and util.path(subsystem) or nil
	return voice_chat_path and subsystem or nil
end

-- The on-screen HUD's path, kept between calls so a lookup doesn't walk the object array.
local hud_path = nil

---@return UObject? # the HUD on screen
function M.hud()
	local hud = hud_path and StaticFindObject(hud_path)
	-- An earlier level's HUD outlives its level off screen and reports the current controller as its owning player. Its Slate widgets are gone, so IsVisible is false.
	-- IsInViewport is false for the live HUD too, and the hideout's controller has no mission component to read the HUD from.
	if util.valid(hud) and hud:IsVisible() then return hud end
	hud_path = nil
	for _, candidate in ipairs(FindAllOf(HUD) or {}) do
		if util.valid(candidate) and candidate:IsVisible() then
			hud_path = util.path(candidate)
			return candidate
		end
	end
	return nil
end

local PRESS_VALUE = { X = 1.0, Y = 0.0, Z = 0.0 }

--- A one-frame press of the input action at `path`, as if its key went down for one frame.
--- Continuous injection can't be used: its FInputActionValue parameter can't be built from UE4SS Lua.
function M.inject_press(path)
	local subsystem = M.input_subsystem()
	local ia = StaticFindObject(path)
	if not (subsystem and util.valid(ia)) then return end
	subsystem:InjectInputVectorForAction(ia, PRESS_VALUE, {}, {})
end

return M
