-- hud/voice_indicator.lua : the nameplate's speaker icon pops up just above the health and effects HUD while the mic sends, in the configured color while voice chat is connected.
-- Design: docs/solutions/voice-indicator.md
--
-- Holds no UObject between calls: the subsystem and the shown icon are kept by path.

local log    = require("lib.log")
local util   = require("lib.util")
local player = require("core.player")
local config = require("config")

local M = {}

local SUBSYSTEM_CLASS = "IRRVoiceChatSubsystem"
-- The nameplate's own speaker icon, the template the HUD icon copies its look from.
local TEMPLATE = "/Game/Blueprints/Gameloop/InGame/WBP_KronosExampleInGamePlayer.WBP_KronosExampleInGamePlayer_C:WidgetTree.W_IRR_BaseIcon"
local ICON_PROPERTIES = { "IconTexture", "IconColor", "IconPadding", "BorderIcon", "BorderColor" }
-- The nameplate's icon size is too small to read on the HUD.
local ICON_SIZE = 50
-- Puts the icon just above the health and effects HUD, as the magazine check card's fixed padding puts it higher up. Measured in game: the bars' slot padding 12 plus their height 40, which stays 40 with effects listed, plus a gap of 8.
local BOTTOM_PADDING = 60

-- ESlateVisibility
local COLLAPSED          = 1
local HIT_TEST_INVISIBLE = 3
-- EHorizontalAlignment, EVerticalAlignment
local H_CENTER = 2
local V_BOTTOM = 3

-- IconColor while voice chat is connected, from config.voice_indicator_connected_color, nil for the template's color. Set by install().
local live_color = nil
-- Path of the game instance's voice chat subsystem, found once per session.
local subsystem_path = nil
-- Icon state: OFF hidden, DOWN transmitting with voice chat down, LIVE transmitting with voice chat up.
local OFF, DOWN, LIVE = "off", "down", "live"
-- The state the icon was last set to. Plain value, OFF on level load.
local shown = OFF
-- Path of the icon last made visible, reused while it sits on the HUD on screen. After a level load it points to the old HUD's icon, or to nothing once that HUD is collected.
local icon_path = nil
---@return UObject?
local function subsystem()
	local found = subsystem_path and StaticFindObject(subsystem_path)
	if util.valid(found) then return found end
	found = FindFirstOf(SUBSYSTEM_CLASS)
	if not util.valid(found) then return nil end
	subsystem_path = util.path(found)
	return found
end

---@return UObject?
local function create_icon(hud, panel, template)
	local lib = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
	local icon = lib:Create(hud, template:GetClass(), hud:GetOwningPlayer())
	if not util.valid(icon) then return nil end

	-- Set before AddChild: PreConstruct applies them when the icon is first built for display. Assignment copies struct values.
	for _, property in ipairs(ICON_PROPERTIES) do icon[property] = template[property] end
	icon.IconSize = ICON_SIZE
	icon:SetVisibility(COLLAPSED)

	local slot = panel:AddChild(icon)
	slot:SetHorizontalAlignment(H_CENTER)
	slot:SetVerticalAlignment(V_BOTTOM)
	slot:SetPadding({ Left = 0, Top = 0, Right = 0, Bottom = BOTTOM_PADDING })
	return icon
end

--- Collapse the icon last shown, wherever its HUD is now.
local function hide()
	local icon = icon_path and StaticFindObject(icon_path)
	if util.valid(icon) then icon:SetVisibility(COLLAPSED) end
end

--- Show the icon on the HUD on screen in state's color, creating it there on the first show.
-- Runs only when the voice state changes: a HUD or template missing now is tried again on the next change, never every frame.
local function show(state)
	local hud = player.hud()
	-- The HUD's root overlay, which holds the health and effects HUD at the bottom center.
	local panel = hud and hud.Content
	local template = StaticFindObject(TEMPLATE)
	if not (util.valid(panel) and util.valid(template)) then return end
	local icon = icon_path and StaticFindObject(icon_path)
	local parent = util.valid(icon) and icon:GetParent() or nil
	if not (util.valid(parent) and parent:GetFullName() == panel:GetFullName()) then icon = create_icon(hud, panel, template) end
	if not icon then return end

	-- The icon applies its properties in PreConstruct, which runs once when it is built, so a color change runs it again.
	icon.IconColor = state == LIVE and live_color or template.IconColor
	icon:PreConstruct(false)
	icon:SetVisibility(HIT_TEST_INVISIBLE)
	icon_path = util.path(icon)
end

function M.tick()
	local voice = subsystem()
	if not voice then return end
	-- IsTransmitting follows the push-to-talk key whether or not voice chat is connected, so IsConnected tells a real transmission apart.
	local state = OFF
	if voice:IsTransmitting() then state = voice:IsConnected() and LIVE or DOWN end
	if state == shown then return end
	shown = state
	-- Hidden first, so a show that finds no HUD on screen leaves no icon up in the previous state.
	hide()
	if state ~= OFF then show(state) end
end

--- A level load builds a new HUD without the icon, so the next live tick shows it there.
function M.reset()
	shown = OFF
end

function M.install()
	live_color = nil
	if config.voice_indicator_connected_color then
		local tint = util.parse_color(config.voice_indicator_connected_color)
		if tint then
			live_color = { SpecifiedColor = { R = tint.R, G = tint.G, B = tint.B, A = 1.0 }, ColorUseRule = 0 }
		else
			log.error("voice indicator: voice_indicator_connected_color '%s' is not a #RRGGBB color, the icon keeps the vanilla color", tostring(config.voice_indicator_connected_color))
		end
	end
end

return M
