# Point aim device menu

## Intent

The player chooses which tactical devices point aim lights, through a menu rather than a key toggle.

* Holding a key shows a tactical menu of four slots, one per device type, each always in the same place. A slot is empty when the weapon lacks that type, and it still keeps its place.
* The player arms or disarms each type by pointing at its slot and releasing. Arming lights nothing by itself. The one exception to independent arming: arming the visible laser disarms the white light and the reverse.
* Unlike the vanilla wheel, the menu shows which types are armed.
* While the menu is up, the weapon takes the same pose as Cycle Fire Mode's hold: the support hand comes off, as in the open inventory, and goes back on when the menu closes.
* Armed devices light in point aim as they do now, filtered by vision: the visible laser and the white light without NVG, the IR laser and the IR light under NVG.
* Each weapon keeps its own armed state, so switching between weapons, e.g. a rifle with an NGAL and a pistol with only a light, doesn't force the player to rearm in the menu after every switch.
* Different devices on a weapon resolve at point aim entry as armed AND present. They never change the armed state.
* Armed state lasts for the session only.

## Constraints and assumptions

### Vanilla attachment wheel (recon)

From the UE4SS object dump (1.4.0.5, Steam build 27091646, dumped 2026-12-02) and the cooked assets decompiled with UAssetGUI on 2026-12-15. The mod's menu looks and acts like this wheel, so this is the model it follows.

* The wheel is the third party GenericRadialMenus plugin (`pakchunk17`). The live instance is `W_AttachmentWheel` in `W_InGame_C`'s widget tree, class `/Game/ThirdParty/GenericRadialMenus/Templates/W_AttachmentWheel.W_AttachmentWheel_C`, whose `IconStyle` holds the icon look.
* Its ring is `CategoryRing`, a `/Game/ThirdParty/GenericRadialMenus/UMG/UMG_RadialMenu.UMG_RadialMenu_C` with `AddChildToRadialMenu`, `ClearChildren`, `GetChild`, `GetCurrentIndex`, `UpdateSegments`, `UpdateInput` and a `SelectionChanged` delegate.
* Each option is a `/Game/ThirdParty/GenericRadialMenus/UMG/UMG_BasicRadialIcon.UMG_BasicRadialIcon_C` created with `WidgetBlueprintLibrary:Create` and given `Item` (an attachment's item struct, whose definition supplies the picture), `Action` (an `/Script/Test_C.ItemAction`) and `Settings` (`IconStyle`). Its text block `ActionText` shows `Action.Action`, an FName, set in construct when `Item.ItemUID` is valid. An icon with an invalid `ItemUID` shows as an empty slot with its label hidden. Hover lerps its `Border` color from `Settings`' unhighlight color to its highlight color.
* The wheel opens and closes on the pawn's gameplay tag `Character.Abilities.Active.AttachmentMenuOpen`, set by the ability `SGA_ToggleAttachmentWheel_C`. Open fills the ring, one icon per toggle of each attachment of the equipped weapon (`PopulateAttachments`), padded with empty icons up to 6 segments, and resets the ring index to -1. While open, its tick feeds `PlayerController:GetInputMouseDelta` (Y negated) into `CustomOnMouseMove` and `CategoryRing:UpdateInput`. Close runs the action of the option last pointed at.
* The weapon item's UID is reachable as `GetInventoryComponent(weapon).PickUpContainerItem.ContainerItem.ItemUID`, and the weapon's attachments through `PickUpOwner:GetAllAttachments(uid, true, true)`, as `PopulateAttachments` does.

### Assumptions the build checks

* Unverified: a ring and icons the mod creates and puts on the HUD select by mouse direction when fed the mouse delta the way the vanilla wheel's tick feeds it.
* Unverified: `PlayerController:SetIgnoreLookInput` stops mouse look while the menu is open, and the mouse delta still reads.
* Unverified: an icon keeps a label of the mod's choosing through its construct.
* Unverified: a weapon item's `ItemUID` stays the same across level loads within a session, so a weapon keeps its armed state from raid to raid. If it doesn't, a weapon starts from the defaults after each level load, and the design holds otherwise.
* Unverified: each tactical device component in the weapon component's `TacticalAttachments` can be matched to the attachment item carrying it, so its slot shows that item's picture. If no match is found, the slot shows its label alone. Either way the design holds.

### Decided

* The menu is the mod's own widget, not the vanilla wheel. The vanilla wheel varies in slot count and has no armed state to show. The vanilla wheel, its key and the vanilla tactical device keys (cycle and toggle) are untouched.
* The menu always has four slots, added to the ring in one fixed order: visible laser, white light, IR laser, IR light. A slot whose type the equipped weapon doesn't carry is still added, as an empty slot, so each type keeps its place wherever the ring's own layout puts it. Releasing on an empty slot does nothing.
* A slot shows its type's label. A slot whose type is armed and present shows the armed look, a blue border like the objective marker's, distinct from the unarmed one and from the green NVG tint. Hover highlight works as in the vanilla wheel. The menu shows the armed state only, never whether a device is lit.
* A new bind, Point Aim Device Menu (Hold), opens the menu on press and closes it on release, toggling the slot pointed at when released. Pointing at nothing toggles nothing. With no weapon equipped the menu doesn't open. Ruled out: the vanilla wheel key and a Flashlight hold or double tap.
* While the menu is open, mouse look is ignored. Other input works as usual.
* The menu's pose is Cycle Fire Mode's hold pose, shared rather than copied: one module owns taking the hand off and putting it back, and each key keeps its own pose state, so the two keys never undo each other's pose. Ruled out: the menu calling into `fire_mode.lua`, and a copy of the pose code in the menu.
* Armed state is one value per device type per weapon, keyed by the weapon item's `ItemUID`. Ruled out: one state shared by every weapon, which forces rearming after every weapon switch, and keying by device full name, which isn't stable across weapon instances or levels. What point aim lights is resolved at each point aim entry as armed AND present on the equipped weapon. Changing devices never writes the armed state, only the menu does.
* A weapon the menu hasn't armed or disarmed anything on yet has the defaults: visible laser armed, IR laser armed, IR light disarmed. The white light starts automatic: it resolves as armed only on a weapon with no visible laser. This is resolution, not a state change. The white light leaves its automatic state when it is toggled, or when arming the visible laser disarms it.
* The white light and the visible laser are exclusive at selection: arming one disarms the other. Disarming either leaves the other as it is. Combined with the automatic start, point aim never has both to light.
* The IR laser and the IR light are independent. The IR light lights on its own when it is armed and the IR laser isn't.
* Arming is independent of the current vision: all four slots act whether NVG is on or off.
* Under NVG only IR types light. A weapon with no armed IR device lights nothing in point aim under NVG. Ruled out: falling back to the visible laser under NVG, as the code did before.
* One device lights per type: the first match on the weapon, through `devices.pick`, as today. A second device of the same type stays as it is.
* Armed state is a plain session value. It isn't saved, so it resets on game restart and on hot reload. It isn't cleared on level load, so it carries from raid to raid.
* Arming or disarming while in point aim takes effect at the next point aim entry.
* The white light and visible laser rule covers only what point aim lights. Ruled out: point aim skipping a type because the player turned a device on by hand, and Flashlight putting out a laser point aim lit.
* A device the player already had on is not recorded, so point aim leaves it on when it ends.
* `config.point_aim_devices` gates only point aim lighting devices. The Point Aim Device Menu bind is always defined: a player who doesn't want it leaves it unbound. With the flag off the menu still arms and disarms, and nothing reads it.

## Scope

Owned:

* `likhos-point-and-shoot/Scripts/actions/point_aim_devices.lua`
* `likhos-point-and-shoot/Scripts/actions/device_menu.lua` (new)
* `likhos-point-and-shoot/Scripts/pose/hand_off.lua` (new)
* `likhos-point-and-shoot/Scripts/actions/fire_mode.lua`: the hold pose and the montage playing it shares with Select Fire Mode, only
* `likhos-point-and-shoot/Scripts/main.lua`: installing the menu
* `likhos-point-and-shoot/Scripts/config.lua`: the `point_aim_devices` comment
* `likhos-point-and-shoot/Scripts/keybinds/map.lua`: the Point Aim description and the Point Aim Device Menu entry
* `likhos-point-and-shoot/README.md`: the tactical device line and a Point Aim Device Menu line
* `likhos-point-and-shoot/CHANGELOG.md` and the minor version in `likhos-point-and-shoot/mod.txt`

Context only: `actions/devices.lua` (used as is), `actions/flashlight.lua`, `core/player.lua`, `core/registry.lua`, `core/triggers.lua`, `hud/voice_indicator.lua` (the pattern for creating a widget on the HUD and keeping it by path), the vanilla wheel classes.

## Solution

### actions/point_aim_devices.lua

Owns the device types and the armed state.

* The four types, in menu order, each named by the kind and vision `devices.pick` takes and a display label.
* The armed state: per weapon item UID, a boolean per type, with the white light's automatic start as a third value until it leaves it. A weapon with no entry has the defaults. Module level, untouched by `M.reset`.
* A query giving, for a weapon component, its weapon's key and each type's device or nil and whether it is effectively armed: armed and present, with the white light's automatic value resolved against the visible laser's presence.
* A toggle for a weapon's key and a type that applies the visible pair's exclusivity, logged at info level.

On point aim entry it reads NVG once, takes the effectively armed types of that vision from the query and switches their devices on.

| Vision | Lights |
|---|---|
| No NVG | the visible laser or the white light, whichever is effectively armed |
| NVG | the IR laser and the IR light, each if effectively armed |

Everything else stays as today: all lookups happen before any switch, only devices this feature turned on are recorded and put out when point aim ends, and a weapon change drops the record.

### actions/device_menu.lua

Defines the `LikhosDeviceMenu` action through `core/registry.lua`.

* Press: with a weapon equipped, shows the menu on the HUD, built from the plugin's ring and icon classes with the vanilla wheel's icon style, four slots filled from `point_aim_devices`' query, sets the player controller to ignore look input and asks its hand-off pose to start.
* Held, every tick: feeds the mouse delta into the ring, as the vanilla wheel's tick does, and lets a pending pose start.
* Release: reads the slot pointed at, toggles its type through `point_aim_devices` when the slot is filled, hides the menu, restores look input and ends its pose.
* Reset on level load: drops the menu's state and its pose state, and restores look input if the menu was open.

### pose/hand_off.lua

Owns the hold pose that Cycle Fire Mode's hold introduced, described here because `fire_mode.lua` no longer holds it.

* It plays a weapon's character montage sets the way `SGA_OpenInventory_C` and `SGA_SwitchFireMode_C` do, through `AsyncAction_PlayMontage` on the weapon's linked anim graph. Select Fire Mode uses this to play its switch animation.
* A pose is a small per-caller state: none, pending until it can start, started once its montage plays. Asking it to start makes it pending. It starts, from the caller's every-tick call, once the `Combat` linked anim graph plays no montage, with the equipped weapon's no-mag `HandOffMontageSet`. Ending a started pose plays `HandOnMontageSet`, and only while the weapon's hand-off montage is still the active montage, since a montage that cut in or a swapped weapon leaves nothing to undo. Clearing drops the state without playing anything.

### actions/fire_mode.lua

Cycle Fire Mode's hold, held and release drive a hand-off pose of its own from `pose/hand_off.lua`, and Select Fire Mode plays its switch animation through it. Their behavior is unchanged.

The menu widget is kept by path, following `hud/voice_indicator.lua`: reused while it still sits on the live HUD, created again otherwise. Whether it is a bare ring or a second instance of the vanilla wheel class is the build's choice.

### keybinds/map.lua

A `LikhosDeviceMenu` entry after Flashlight, displayed as `Point Aim Device Menu (Hold)`. Its description: hold to choose the tactical devices point aim lights on the equipped weapon, each weapon keeping its own choice, point at one and release to arm or disarm it, the white light and visible laser exclude each other. The Point Aim description says point aim lights the armed devices that suit the player's vision.

### config.lua, README.md and CHANGELOG.md

The `point_aim_devices` comment and the README tactical device line say the same as the Point Aim description, and the README gains a Point Aim Device Menu line matching its description. The changelog entry under `# Unreleased` names the Point Aim Device Menu and the change of default behavior: under NVG point aim no longer lights the IR light until it is armed, and no longer falls back to the visible laser. `mod.txt` minor goes up by one.

## Tradeoffs

* A menu of the mod's own over reusing the vanilla wheel: fixed slots and an armed highlight, at the cost of a new bind and the mod handling the menu's input itself. It still depends on the plugin's ring and icon classes, which a game patch can change. A broken lookup logs once and the menu doesn't open, leaving point aim on the current armed state.
* Type keying over device keying: a weapon with two white lights can't choose the second one.
* A shared pose module over a copy: `fire_mode.lua` changes for a feature that isn't its own, in exchange for one place to fix the pose after a game patch.
* Per weapon state over shared state: each weapon behaves as set up for it, at the cost of arming each weapon on its own.
* Session-only state over saved state: no file I/O, at the cost of arming again after each game start.
