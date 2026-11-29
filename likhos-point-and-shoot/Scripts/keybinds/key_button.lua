-- keybinds/key_button.lua : fixes to the vanilla key button of every controls row, WB_KeyBindingButton_C, mod rows included (docs/solutions/keybind-row-fixes.md).
--
-- Right click on an idle row clears it to None, where vanilla binds Right Mouse Button.
-- Cancel on the keybinding conflict dialog shows the kept key, where vanilla shows the rejected one.
-- Holds no UObject between calls.

local log  = require("lib.log")
local util = require("lib.util")
local hook = require("lib.hook")

local M = {}

local hooks = hook.new("key button", "keybinding rows stay vanilla")

local CLASS      = "/Game/ThirdParty/UltimateShooterKit/UltimateMenu/UserInterface/MenuElements/WB_KeyBindingButton.WB_KeyBindingButton_C"
local CLASS_NAME = "WB_KeyBindingButton_C"
local CDO        = "/Game/ThirdParty/UltimateShooterKit/UltimateMenu/UserInterface/MenuElements/WB_KeyBindingButton.Default__WB_KeyBindingButton_C"

-- ReceiveInput stores the pressed key in ReceivedKey, then calls this with itself as the world context, before anything is mapped or shown.
-- It is the first native call on that path, and only a native hook runs before the body and can rewrite params.
local CONFLICTS_FN = "/Script/IRRCoreUI.IRRSettingKeyBindingLibrary:FindKeyBindingConflicts"

-- The conflict dialog's buttons are [Cancel, Continue], and its callback gets the pressed one's index.
local CONTINUE_INDEX = 1

-- OnMouseButtonDown passes every mouse button to ReceiveInput. An idle row's inner button takes left click, so a right click on an idle row reaches here as the key to bind.
-- A listening row has its inner button disabled, so right click there still binds Right Mouse Button.
local function on_find_conflicts(_, world_context, key)
	local button = world_context:get()
	if not (util.valid(button) and util.class_name(button) == CLASS_NAME) then return end
	if key:get().KeyName:ToString() ~= "RightMouseButton" then return end
	if not button.KeyBindingButton:GetIsEnabled() then return end

	-- ApplyNewKeybind maps and labels the row from ReceivedKey. An FKey caches its key details outside reflection, so a key renamed in place still shows as the old key.
	-- The class default's ReceivedKey is a whole None key, and a struct copy carries its empty details.
	button.ReceivedKey = StaticFindObject(CDO).ReceivedKey
	-- The conflict check compares keys by name, so the name alone keeps a clear from matching the RMB binds.
	key:set({ KeyName = FName("None") })
	log.debug("key button: right click clears the row, ReceivedKey now '%s'", button.ReceivedKey.KeyName:ToString())
end

-- A Blueprint hook runs after the body. Vanilla has by then mapped the kept key back on Cancel and labelled the row from the rejected key.
-- Reset_Keybinding_Name labels it from the key actually mapped.
local function after_conflict(context, index)
	local pressed = index:get()
	log.debug("key button: conflict dialog index %s", tostring(pressed))
	if pressed == CONTINUE_INDEX then return end
	context:get():Reset_Keybinding_Name()
end

--- Hook the native conflict check, and the vanilla key button once its class is loaded.
function M.install()
	hooks.install(CONFLICTS_FN, nil, on_find_conflicts)
	hooks.install(CLASS .. ":OnKeybindConflictCallback", CLASS, after_conflict)
end

return M
