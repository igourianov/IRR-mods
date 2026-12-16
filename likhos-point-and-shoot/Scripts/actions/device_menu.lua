-- actions/device_menu.lua : Point Aim Device Menu (Hold) shows a radial menu of the four point aim selections and selects the one pointed at on release, or clears it when already selected (docs/solutions/point-aim-device-menu.md).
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
local INVENTORY_LIB = "/Script/Test_C.Default__InventoryFunctionLibrary"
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

-- Path of the canvas holding the ring, on the HUD it was made on.
local canvas_path = nil
-- Non-nil while the menu is open. Plain values only.
--   weapon : key of the weapon the menu opened on, whose selection a release changes
--   slots  : by ring index + 1, { key, filled }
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

--- The canvas on the live HUD that holds the ring, created on first use there.
--- Its ring takes the vanilla ring's settings and its slot layout, a 720 square at the center.
local function menu_canvas(hud, template)
	local canvas = canvas_path and StaticFindObject(canvas_path)
	local parent = util.valid(canvas) and canvas:GetParent() or nil
	if util.valid(parent) and parent:GetFullName() == hud.Content:GetFullName() then return canvas end

	canvas = StaticConstructObject(StaticFindObject(CANVAS_CLASS), hud.WidgetTree)
	local ring = StaticFindObject(WIDGET_LIB):Create(hud, StaticFindObject(RING_CLASS), hud:GetOwningPlayer())
	if not (util.valid(canvas) and util.valid(ring)) then error("device menu widgets not created") end
	-- Set before the ring is built: PreConstruct reads them.
	for _, property in ipairs(RING_PROPERTIES) do ring[property] = template[property] end
	canvas:SetVisibility(COLLAPSED)
	local slot = hud.Content:AddChild(canvas)
	slot:SetHorizontalAlignment(FILL)
	slot:SetVerticalAlignment(FILL)
	canvas:AddChild(ring):SetLayout(template.Slot:GetLayout())
	canvas_path = util.path(canvas)
	return canvas
end

--- The item of the attachment carrying dev, which gives its slot the attachment's picture.
local function device_item(dev)
	local owner = dev:GetOwner()
	local inventory = util.valid(owner) and StaticFindObject(INVENTORY_LIB):GetInventoryComponent(owner) or nil
	if not util.valid(inventory) then return nil end
	return inventory.PickUpContainerItem.ContainerItem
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
		local item = filled and device_item(slot.devices[1])
		if item then icon.Item = item end
		ring:AddChildToRadialMenu(icon, {})
		if filled then
			-- The icon's construct, run inside the add, labels it only from a vanilla action, which the mod's slots don't have, and without an item shows the empty slot.
			icon.WidgetSwitcher_0:SetActiveWidgetIndex(0)
			icon.ActionText:SetText(FText(slot.selection.label))
			icon.ActionText:SetVisibility(HIT_TEST_INVISIBLE)
		end
		plain[i] = { key = slot.selection.key, filled = filled }
	end
	return plain
end

local function press()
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
	local canvas = menu_canvas(hud, template)
	local ring = canvas:GetChildAt(0)
	-- Shown before filling, so each icon is built, and its construct run, as it is added.
	canvas:SetVisibility(HIT_TEST_INVISIBLE)
	-- A fill that raises would leave a partly built ring on screen until release.
	local ok, plain = pcall(fill, hud, ring, wheel.IconStyle, slots)
	if not ok then
		canvas:SetVisibility(COLLAPSED)
		error(plain, 0)
	end
	-- As the vanilla wheel does on open: nothing pointed at until the mouse moves.
	ring.Index = -1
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
	local canvas = canvas_path and StaticFindObject(canvas_path)
	if not (pc and util.valid(canvas)) then return end
	local ring = canvas:GetChildAt(0)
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
	local canvas = canvas_path and StaticFindObject(canvas_path)
	if util.valid(canvas) then canvas:SetVisibility(COLLAPSED) end
end

--- Select the slot pointed at, if the weapon can fill it, close the menu and put the hand back on.
local function release()
	local state = open
	open = nil
	local canvas = canvas_path and StaticFindObject(canvas_path)
	local index = (state and util.valid(canvas)) and canvas:GetChildAt(0).Index or -1
	hide()
	pose.stop()
	local slot = state and state.slots[index + 1]
	if slot and slot.filled then point_aim_devices.select(state.weapon, slot.key) end
end

--- Define the Point Aim Device Menu action.
function M.install()
	registry.define("LikhosDeviceMenu", {
		press   = hooks.guard(press),
		held    = hooks.guard(held),
		release = hooks.guard(release),
		reset   = function()
			open = nil
			pose.clear()
			hide()
		end,
	})
end

return M
