-- actions/device_menu.lua : Tactical Device (Tap/Hold) toggles the selection on tap. Its hold shows a radial menu of the four selections and selects the one pointed at on release, or clears it when already selected (docs/solutions/device-switch-bind.md).
--
-- Built from the vanilla attachment wheel's plugin classes and styled after it.
-- Holds no UObject between calls: the menu is kept by path.

local log      = require("lib.log")
local util     = require("lib.util")
local hook     = require("lib.hook")
local hand_off = require("pose.hand_off")
local player   = require("core.player")
local registry = require("core.registry")
local point_aim_devices = require("actions.point_aim_devices")

local M = {}

local hooks = hook.new("device menu", "the menu stays closed")

local RING_CLASS    = "/Game/ThirdParty/GenericRadialMenus/UMG/UMG_RadialMenu.UMG_RadialMenu_C"
local ICON_CLASS    = "/Game/ThirdParty/GenericRadialMenus/UMG/UMG_BasicRadialIcon.UMG_BasicRadialIcon_C"
local CANVAS_CLASS  = "/Script/UMG.CanvasPanel"
local WIDGET_LIB    = "/Script/UMG.Default__WidgetBlueprintLibrary"

-- The vanilla wheel's ring settings that differ from the ring's class defaults.
local RING_PROPERTIES = { "MaterialBase", "AllowResizing", "MouseDeadzone", "JoystickDeadzone", "SelectionChangedSound", "bUseCustomInput", "CustomInputRadius" }

-- FBasicIconSettings is a user defined struct, so its field names carry their GUIDs.
local ANIMATION   = "AnimationStyle_2_C5857E2F4AC7D5363326C8B5363D9ADD"
local HIGHLIGHT   = "HighlightColor_7_FCF133C849CA59F3A456E984F1122433"
local UNHIGHLIGHT = "UnhighlightColor_9_20CEE6F940EC3C0A462D609528F7D138"
local TRANSITION  = "ColorTransitionSpeed_12_2636B2604C9B6A366DD018A588954C28"
-- The selected slot's resting border color, in place of the unhighlighted one: the objective marker's blue, since green blends into the NVG tint.
local SELECTED_COLOR = util.parse_color("#33B5FF")
SELECTED_COLOR.A = 0.85

-- ESlateVisibility
local COLLAPSED          = 1
local HIT_TEST_INVISIBLE = 3
-- EHorizontalAlignment, EVerticalAlignment
local FILL = 0

-- Path of the ring, on the HUD it was made on. Its canvas stays shown, empty and click-through, and the ring shows only while the menu is open.
local ring_path = nil
-- Non-nil while the menu is open. Plain values only.
--   weapon : key of the weapon the menu opened on, whose selection a release changes
--   slots  : by ring index + 1, { selection, filled }
--   x, y   : the pointer, the mouse movement summed since the menu opened, clamped to the ring's input radius
local open = nil
-- Whether this module asked the controller to ignore look input. The controller counts requests, so each one is undone exactly once.
local look_ignored = false
-- The hands-off pose while the menu is up, as Cycle Fire Mode's hold takes it.
local pose = hand_off.new("device menu")

local function copy_color(c)
	return { R = c.R, G = c.G, B = c.B, A = c.A }
end

local function clamp(v, limit)
	return math.max(-limit, math.min(limit, v))
end

---@return UObject? # the ring last made, wherever its HUD is now
local function last_ring()
	local ring = ring_path and StaticFindObject(ring_path)
	return util.valid(ring) and ring or nil
end

--- The ring on the live HUD, created on first use there in a canvas of its own.
--- It takes the vanilla ring's settings and its slot layout, a 720 square at the center.
local function menu_ring(hud, template)
	local ring = last_ring()
	local canvas = ring and ring:GetParent()
	local parent = util.valid(canvas) and canvas:GetParent() or nil
	if util.valid(parent) and parent:GetFullName() == hud.Content:GetFullName() then return ring end

	canvas = StaticConstructObject(StaticFindObject(CANVAS_CLASS), hud.WidgetTree)
	ring = StaticFindObject(WIDGET_LIB):Create(hud, StaticFindObject(RING_CLASS), hud:GetOwningPlayer())
	if not (util.valid(canvas) and util.valid(ring)) then error("device menu widgets not created") end
	-- Set before the ring is built: PreConstruct reads them.
	for _, property in ipairs(RING_PROPERTIES) do ring[property] = template[property] end
	ring:SetVisibility(COLLAPSED)
	canvas:SetVisibility(HIT_TEST_INVISIBLE)
	local slot = hud.Content:AddChild(canvas)
	slot:SetHorizontalAlignment(FILL)
	slot:SetVerticalAlignment(FILL)
	canvas:AddChild(ring):SetLayout(template.Slot:GetLayout())
	ring_path = util.path(ring)
	return ring
end

--- Put one icon per slot on the ring, in menu order, empty ones included so each selection keeps its place.
---@return table[] # the slots as plain values, by ring index + 1
local function fill(hud, ring, style, slots)
	ring:ClearChildren()
	ring:UpdateSegments(0)
	local library = StaticFindObject(WIDGET_LIB)
	local icon_class = StaticFindObject(ICON_CLASS)
	local plain = {}
	for i, slot in ipairs(slots) do
		local filled = slot.filled
		local icon = library:Create(hud, icon_class, hud:GetOwningPlayer())
		icon.Settings = {
			[ANIMATION]   = style[ANIMATION],
			[HIGHLIGHT]   = copy_color(style[HIGHLIGHT]),
			[UNHIGHLIGHT] = (filled and slot.selected) and SELECTED_COLOR or copy_color(style[UNHIGHLIGHT]),
			[TRANSITION]  = style[TRANSITION],
		}
		-- The picture of the attachment carrying the selection's first device.
		local item = filled and player.item(slot.devices[1]:GetOwner())
		if item then icon.Item = item end
		ring:AddChildToRadialMenu(icon, {})
		if filled then
			-- The icon's construct, run inside the add, labels it only from a vanilla action, which the mod's slots don't have, and without an item shows the empty slot.
			icon.WidgetSwitcher_0:SetActiveWidgetIndex(0)
			icon.ActionText:SetText(FText(slot.selection.label))
			icon.ActionText:SetVisibility(HIT_TEST_INVISIBLE)
		end
		plain[i] = { selection = slot.selection, filled = filled }
	end
	return plain
end

local function show()
	open = nil
	local wc = player.weapon_component()
	local hud = player.hud()
	local pc = player.controller()
	if not (wc and hud and pc) then
		log.debug("Device menu: no equipped weapon or HUD")
		return
	end
	local wheel = hud.W_AttachmentWheel
	local template = util.valid(wheel) and wheel.CategoryRing or nil
	if not util.valid(template) then error("vanilla attachment wheel not found") end

	local slots, weapon = point_aim_devices.slots(wc)
	local ring = menu_ring(hud, template)
	-- Filled while hidden, so a fill that raises leaves nothing on screen. Each icon is built, and its construct run, as it is added.
	local plain = fill(hud, ring, wheel.IconStyle, slots)
	-- As the vanilla wheel does on open: nothing pointed at until the mouse moves.
	ring.Index = -1
	ring:SetVisibility(HIT_TEST_INVISIBLE)
	open = { weapon = weapon, slots = plain, x = 0, y = 0 }
	if not look_ignored then
		pc:SetIgnoreLookInput(true)
		look_ignored = true
	end
	pose.start()
end

--- Start a pending pose, and feed the mouse movement into the ring as the vanilla wheel's tick does: summed, Y up, clamped to the ring's input radius.
local function held()
	if not open then return end
	pose.update()
	local pc = player.controller()
	local ring = last_ring()
	if not (pc and ring) then return end
	local dx, dy = {}, {}
	-- Out params come back in the tables, keyed by param name.
	pc:GetInputMouseDelta(dx, dy)
	local radius = ring.CustomInputRadius
	open.x = clamp(open.x + dx.DeltaX, radius)
	open.y = clamp(open.y - dy.DeltaY, radius)
	ring:SetCustomInput({ X = open.x, Y = open.y })
	ring:UpdateInput()
end

--- Collapse the menu and give look input back.
local function hide()
	if look_ignored then
		look_ignored = false
		local pc = player.controller()
		if pc then pc:SetIgnoreLookInput(false) end
	end
	local ring = last_ring()
	if ring then ring:SetVisibility(COLLAPSED) end
end

--- Select the slot pointed at, or clear the selection on an empty one, close the menu and put the hand back on.
local function release()
	local state = open
	open = nil
	local ring = last_ring()
	local index = (state and ring) and ring.Index or -1
	hide()
	pose.stop()
	local slot = state and state.slots[index + 1]
	if slot then point_aim_devices.select(state.weapon, slot.filled and slot.selection or nil) end
end

--- Define the Tactical Device action. Its held does nothing until the hold has opened the menu.
function M.install()
	registry.define("LikhosFlashlight", {
		tap          = point_aim_devices.toggle,
		hold         = hooks.guard(show),
		held         = hooks.guard(held),
		hold_release = hooks.guard(release),
		reset        = function()
			open = nil
			pose.clear()
			hide()
		end,
	})
end

return M
