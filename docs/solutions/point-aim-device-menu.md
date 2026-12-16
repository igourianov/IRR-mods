# Point aim device menu

## Intent

The player chooses what point aim lights on each gun, through a menu rather than a key toggle. Like a real gun, point aim works one thumb button: it lights either the white light or the laser unit in one of its preset modes, never a combination of the player's making.

* Holding a key shows a tactical menu of four slots, one per selection, each always in the same place: white light, visible laser, IR laser, and IR laser with IR light. A slot is empty when the gun lacks what it needs, and it still keeps its place.
* The selections are mutually exclusive. Pointing at a slot and releasing selects it, replacing the gun's previous selection. Releasing on the selected slot or on an empty one deselects, so point aim leaves the devices alone. Selecting lights nothing by itself.
* Unlike the vanilla wheel, the menu shows which slot is selected.
* While the menu is up, the weapon takes the same pose as Cycle Fire Mode's hold: the support hand comes off, as in the open inventory, and goes back on when the menu closes.
* Point aim lights the gun's selection, whatever the NVG state. The player switches the selection when switching NVG on or off, as with the mode selector of a real laser unit.
* Each gun keeps its own selection, so switching between guns, e.g. a rifle with an NGAL and a pistol with only a light, doesn't force the player to reselect after every switch.
* Different devices on a gun resolve at point aim entry as selected AND present. They never change the selection.
* Selections last for the session only.

## Constraints and assumptions

### Vanilla attachment wheel (recon)

From the UE4SS object dump (1.4.0.5, Steam build 27091646, dumped 2026-12-02) and the cooked assets decompiled with UAssetGUI on 2026-12-15. The mod's menu looks and acts like this wheel, so this is the model it follows.

* The wheel is the third party GenericRadialMenus plugin (`pakchunk17`). The live instance is `W_AttachmentWheel` in `W_InGame_C`'s widget tree, class `/Game/ThirdParty/GenericRadialMenus/Templates/W_AttachmentWheel.W_AttachmentWheel_C`, whose `IconStyle` holds the icon look.
* Its ring is `CategoryRing`, a `/Game/ThirdParty/GenericRadialMenus/UMG/UMG_RadialMenu.UMG_RadialMenu_C` with `AddChildToRadialMenu`, `ClearChildren`, `GetChild`, `GetCurrentIndex`, `UpdateSegments`, `UpdateInput` and a `SelectionChanged` delegate.
* Each option is a `/Game/ThirdParty/GenericRadialMenus/UMG/UMG_BasicRadialIcon.UMG_BasicRadialIcon_C` created with `WidgetBlueprintLibrary:Create` and given `Item` (an attachment's item struct, whose definition supplies the picture), `Action` (an `/Script/Test_C.ItemAction`) and `Settings` (`IconStyle`). Its text block `ActionText` shows `Action.Action`, an FName, set in construct when `Item.ItemUID` is valid. An icon with an invalid `ItemUID` shows as an empty slot with its label hidden. Hover lerps its `Border` color from `Settings`' unhighlight color to its highlight color.
* The wheel opens and closes on the pawn's gameplay tag `Character.Abilities.Active.AttachmentMenuOpen`, set by the ability `SGA_ToggleAttachmentWheel_C`. Open fills the ring, one icon per toggle of each attachment of the equipped weapon (`PopulateAttachments`), padded with empty icons up to 6 segments, and resets the ring index to -1. While open, its tick feeds `PlayerController:GetInputMouseDelta` (Y negated) into `CustomOnMouseMove` and `CategoryRing:UpdateInput`. Close runs the action of the option last pointed at.
* The weapon item's UID is reachable as `GetInventoryComponent(weapon).PickUpContainerItem.ContainerItem.ItemUID`, and the weapon's attachments through `PickUpOwner:GetAllAttachments(uid, true, true)`, as `PopulateAttachments` does.

### Real laser units

Checked online on 2026-12-15. Both units have one activation button and a rotary mode selector, and every position is either visible or IR:

* AN/PEQ-15 (ATPIAL), from L3Harris and USMC documentation: visible aim, off, program, IR aim low, IR dual low (aim and illuminator), IR aim high, IR illuminator high, IR dual high.
* NGAL (LA-23/PEQ), from a RECOIL article only: visible aim high and low, off, IR illuminator low, dual low, aim high, illuminator high, dual high.

The menu's selections follow these modes without the power levels. IR illuminator alone is left out.

### Assumptions the build checks

* Unverified: a weapon item's `ItemUID` stays the same across level loads within a session, so a gun keeps its selection from raid to raid. If it doesn't, a gun starts with nothing selected after each level load, and the design holds otherwise.

### Decided

* The menu is the mod's own widget, not the vanilla wheel. The vanilla wheel varies in slot count and has no selection to show. The vanilla wheel, its key and the vanilla tactical device keys (cycle and toggle) are untouched.
* The menu always has four slots, added to the ring in one fixed order: white light, visible laser, IR laser, IR laser with IR light. A slot the equipped gun can't fill is still added, as an empty slot, so each selection keeps its place wherever the ring's own layout puts it. The IR laser with IR light slot is filled when one attachment carries both, as one unit's mode switch works them. Its picture is that unit's. Releasing on an empty slot clears the gun's selection. Releasing with nothing pointed at changes nothing.
* A slot shows its label. The selected slot, when filled, shows the selected look, a blue border like the objective marker's, distinct from the others and from the green NVG tint. Hover highlight works as in the vanilla wheel. The menu shows the selection only, never whether a device is lit.
* A new bind, Point Aim Device Menu (Hold), opens the menu on press and closes it on release, acting on the slot pointed at when released. Pointing at nothing changes nothing. With no weapon equipped the menu doesn't open. Ruled out: the vanilla wheel key and a Flashlight hold or double tap.
* While the menu is open, mouse look is ignored. Other input works as usual.
* The menu's pose is Cycle Fire Mode's hold pose, shared rather than copied: one module owns taking the hand off and putting it back, and each key keeps its own pose state, so the two keys never undo each other's pose. Ruled out: the menu calling into `fire_mode.lua`, and a copy of the pose code in the menu.
* The selection is one value per gun, keyed by the weapon item's `ItemUID`: one of the four slots, or nothing. Ruled out: one selection shared by every gun, which forces reselecting after every switch, and keying by device full name, which isn't stable across weapon instances or levels.
* A gun the menu hasn't selected anything on has nothing selected, so point aim leaves its devices alone until the player picks.
* Point aim lights each device of the gun's selection that the gun carries, resolved at each point aim entry. NVG doesn't enter into it. Ruled out: choosing visible or IR devices by NVG state, which no real laser unit does, and independent arming of each device type, which allowed combinations one thumb button can't make.
* One device lights per type: the first match on the weapon, through `devices.pick`, as before. A selection of several types takes them from one attachment: the first match of its first type, the rarest, and the others on that same attachment. A second device of the same type is off like any other device outside the selection.
* Selections are plain session values. They aren't saved, so they reset on game restart and on hot reload. They aren't cleared on level load, so they carry from raid to raid.
* Selecting while in point aim takes effect at the next point aim entry.
* Point aim owns the gun's tactical devices while it lasts, whoever turned them on, when the gun has a selection. With nothing selected, point aim doesn't touch the devices, on entry or on exit, so Flashlight and the vanilla keys work through it. On entry the selection's devices are on and every other tactical device on the gun is off. On exit every tactical device on the gun is off. Nothing from before point aim is restored. Ruled out: leaving a device the player had already turned on alone, on entry or on exit.
* `config.point_aim_devices` gates only point aim lighting devices. The Point Aim Device Menu bind is always defined: a player who doesn't want it leaves it unbound. With the flag off the menu still selects, and nothing reads it.

## Scope

Owned:

* `likhos-point-and-shoot/Scripts/actions/point_aim_devices.lua`
* `likhos-point-and-shoot/Scripts/actions/device_menu.lua`
* `likhos-point-and-shoot/Scripts/pose/hand_off.lua`
* `likhos-point-and-shoot/Scripts/actions/fire_mode.lua`: the hold pose and the montage playing it shares with Select Fire Mode, only
* `likhos-point-and-shoot/Scripts/main.lua`: installing the menu
* `likhos-point-and-shoot/Scripts/config.lua`: the `point_aim_devices` comment
* `likhos-point-and-shoot/Scripts/keybinds/map.lua`: the Point Aim description and the Point Aim Device Menu entry
* `likhos-point-and-shoot/README.md`: the Point Aim Device Menu line
* `likhos-point-and-shoot/CHANGELOG.md` and the minor version in `likhos-point-and-shoot/mod.txt`

Context only: `actions/devices.lua` (used as is), `actions/flashlight.lua`, `core/player.lua`, `core/registry.lua`, `core/triggers.lua`, `hud/voice_indicator.lua` (the pattern for creating a widget on the HUD and keeping it by path), the vanilla wheel classes.

## Solution

### actions/point_aim_devices.lua

Owns the selections and what they light.

* The four selections, in menu order, each with a display label and the device types it lights, named by the kind and vision `devices.pick` takes: white light (light, visible), visible laser (laser, visible), IR laser (laser, IR), IR laser with IR light (light, IR first, then laser, IR on the same attachment).
* The selected slot per weapon item UID, nil for nothing. Module level, untouched by `M.reset`.
* A query giving, for a weapon component, its weapon's key and, per selection, its devices on that weapon, whether the slot is filled (every device it names is present) and whether it is the weapon's selection.
* A select for a weapon's key and a selection: it becomes the weapon's selection, or clears it when it already is, logged at info level.

On point aim entry with a selection, it switches on each of the selection's devices the weapon carries and switches off every other tactical device on the weapon. When that point aim ends it switches off every tactical device on the weapon it started on, if that is still the equipped weapon. A point aim entered with nothing selected switches nothing, on entry or on exit. All lookups happen before any switch. A weapon change while in point aim leaves the old weapon's devices as they are, since they are out of reach.

### actions/device_menu.lua

Defines the `LikhosDeviceMenu` action through `core/registry.lua`.

* Press: with a weapon equipped, shows the menu on the HUD, built from the plugin's ring and icon classes with the vanilla wheel's icon style, four slots filled from `point_aim_devices`' query, sets the player controller to ignore look input and asks its hand-off pose to start.
* Held, every tick: feeds the mouse delta into the ring, as the vanilla wheel's tick does, and lets a pending pose start.
* Release: reads the slot pointed at, selects it through `point_aim_devices` when the slot is filled, hides the menu, restores look input and ends its pose.
* Reset on level load: drops the menu's state and its pose state, and restores look input if the menu was open.

The menu widget is kept by path, following `hud/voice_indicator.lua`: reused while it still sits on the live HUD, created again otherwise.

### pose/hand_off.lua

Owns the hold pose that Cycle Fire Mode's hold introduced, described here because `fire_mode.lua` no longer holds it.

* It plays a weapon's character montage sets the way `SGA_OpenInventory_C` and `SGA_SwitchFireMode_C` do, through `AsyncAction_PlayMontage` on the weapon's linked anim graph. Select Fire Mode uses this to play its switch animation.
* A pose is a small per-caller state: none, pending until it can start, started once its montage plays. Asking it to start makes it pending. It starts, from the caller's every-tick call, once the `Combat` linked anim graph plays no montage, with the equipped weapon's no-mag `HandOffMontageSet`. Ending a started pose plays `HandOnMontageSet`, and only while the weapon's hand-off montage is still the active montage, since a montage that cut in or a swapped weapon leaves nothing to undo. Clearing drops the state without playing anything.

### actions/fire_mode.lua

Cycle Fire Mode's hold, held and release drive a hand-off pose of its own from `pose/hand_off.lua`, and Select Fire Mode plays its switch animation through it. Their behavior is unchanged.

### keybinds/map.lua

A `LikhosDeviceMenu` entry after Flashlight, displayed as `Point Aim Device Menu (Hold)`. Its description: hold to choose what point aim activates on the equipped gun, each gun keeping its own choice; point at a slot and release to select it, or release on the selected one or an empty one to deselect; one selection at a time, switched by the player along with NVG. The Point Aim description says point aim activates the selection made in the menu.

### config.lua, README.md and CHANGELOG.md

The `point_aim_devices` comment says the same as the Point Aim description. The README has a Point Aim Device Menu line, next to Point Aim (Hold), matching its description in short, and no separate line for point aim lighting devices. Ruled out: keeping the old tactical device line, which no longer describes the feature. The changelog entry under `# Unreleased` names the Point Aim Device Menu and the change of default behavior: point aim lights nothing until a selection is made, and NVG no longer picks the devices. `mod.txt` minor goes up by one.

## Tradeoffs

* A menu of the mod's own over reusing the vanilla wheel: fixed slots and a selection highlight, at the cost of a new bind and the mod handling the menu's input itself. It still depends on the plugin's ring and icon classes, which a game patch can change. A broken lookup logs once and the menu doesn't open, leaving point aim on the current selection.
* One exclusive selection over independent arming: it matches a real gun's single button and the laser units' presets, at the cost of no IR illuminator alone and no white light with a laser.
* Selection over NVG context: the player switches the selection along with NVG, in exchange for point aim never guessing.
* Nothing selected by default: point aim leaves a fresh gun's devices alone until the player picks, which is a change from the automatic laser before.
* Type keying over device keying: a weapon with two white lights can't choose the second one.
* A shared pose module over a copy: `fire_mode.lua` changes for a feature that isn't its own, in exchange for one place to fix the pose after a game patch.
* Per gun selection over shared state: each gun behaves as set up for it, at the cost of selecting on each gun.
* Point aim owning the devices over respecting manual ones: what lights is always the selection, at the cost of point aim putting out a light the player turned on with Flashlight or the vanilla keys before aiming.
* Session-only state over saved state: no file I/O, at the cost of selecting again after each game start.
