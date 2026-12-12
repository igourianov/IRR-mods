-- hud/voice_indicator.lua : the nameplate's speaker icon pops up just above the health and effects HUD while the mic sends, in the configured color while voice chat is connected.
-- Design: docs/solutions/voice-indicator.md
--
-- Holds no UObject between calls: the subsystem and the shown icon are kept by path.

local log    = require("lib.log")
local util   = require("lib.util")
local config = require("config")

local M = {}

local SUBSYSTEM_CLASS = "IRRVoiceChatSubsystem"
local HUD_CLASS = "W_InGame_C"
local ICON_CLASS = "W_IRR_BaseIcon_C"
-- The nameplate's own speaker icon, the template the HUD icon copies its look from.
local TEMPLATE = "/Game/Blueprints/Gameloop/InGame/WBP_KronosExampleInGamePlayer.WBP_KronosExampleInGamePlayer_C:WidgetTree.W_IRR_BaseIcon"
local ICON_PROPERTIES = { "IconTexture", "IconColor", "IconPadding", "BorderIcon", "BorderColor" }
-- The nameplate's icon size is too small to read on the HUD.
local ICON_SIZE = 50
-- Space between the icon and the top of the health and effects HUD.
local GAP = 8

-- ESlateVisibility
local COLLAPSED          = 1
local HIT_TEST_INVISIBLE = 3
-- EHorizontalAlignment, EVerticalAlignment
local H_CENTER = 2
local V_BOTTOM = 3

-- IconColor while voice chat is connected, from config.voice_indicator_color, nil for the template's color. Set by install().
local live_color = nil
-- Path of the game instance's voice chat subsystem, found once per session.
local subsystem_path = nil
-- Icon state: OFF hidden, DOWN transmitting with voice chat down, LIVE transmitting with voice chat up.
local OFF, DOWN, LIVE = "off", "down", "live"
-- The state the icon was last set to. Plain value, OFF on level load.
local shown = OFF
-- Path of the icon last made visible, nil while none is. Its HUD may be gone by the hide, and then there is nothing to hide.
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

---@return UObject?, UObject? # hud's health and effects HUD and the root overlay holding it
local function bars_and_panel(hud)
	local bars = hud.W_StaminaAndHealthBars
	local panel = util.valid(bars) and bars:GetParent()
	if not util.valid(panel) then return nil end
	return bars, panel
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
	return icon
end

---@return UObject? # the icon this mod put in panel
local function find_icon(panel)
	-- By index: GetAllChildren's result is neither a TArray nor a table of UObjects that the class check reads.
	for i = 0, panel:GetChildrenCount() - 1 do
		local child = panel:GetChildAt(i)
		if util.valid(child) and util.class_name(child) == ICON_CLASS then return child end
	end
	return nil
end

--- Bottom padding that puts the icon just above the health and effects HUD, whose height changes with the effects it lists.
local function bottom_padding(bars)
	local margin = bars.Slot.Padding
	return margin.Bottom + bars:GetDesiredSize().Y + GAP
end

--- Collapse the icon last shown, wherever its HUD is now.
local function hide()
	local icon = icon_path and StaticFindObject(icon_path)
	icon_path = nil
	if util.valid(icon) then icon:SetVisibility(COLLAPSED) end
end

--- Show the icon on the HUD on screen in state's color, creating it there on the first show.
-- Runs only when the voice state changes: a HUD or template missing now is tried again on the next change, never every frame.
local function show(state)
	local hud = nil
	for _, candidate in ipairs(FindAllOf(HUD_CLASS) or {}) do
		-- An earlier level's HUD outlives its level off screen, with its Slate widgets gone, so IsVisible is false.
		if util.valid(candidate) and candidate:IsVisible() then hud = candidate end
	end
	local bars, panel = nil, nil
	if hud then bars, panel = bars_and_panel(hud) end
	local template = StaticFindObject(TEMPLATE)
	if not (panel and util.valid(template)) then return end
	local icon = find_icon(panel) or create_icon(hud, panel, template)
	if not icon then return end

	icon.Slot:SetPadding({ Left = 0, Top = 0, Right = 0, Bottom = bottom_padding(bars) })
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
	if state == OFF then hide() else show(state) end
end

--- A level load builds a new HUD without the icon, so the next live tick shows it there.
function M.reset()
	shown = OFF
end

function M.install()
	live_color = nil
	if config.voice_indicator_color then
		local tint = util.parse_color(config.voice_indicator_color)
		if tint then
			live_color = { SpecifiedColor = { R = tint.R, G = tint.G, B = tint.B, A = 1.0 }, ColorUseRule = 0 }
		else
			log.error("voice indicator: voice_indicator_color '%s' is not a #RRGGBB color, the icon keeps the vanilla color", tostring(config.voice_indicator_color))
		end
	end
end

return M
