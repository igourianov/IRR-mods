# Device switch bind

## Intent

The Flashlight (Hold/Toggle) bind only works the gun's white light, and choosing what point aim lights takes a second bind, the Point Aim Device Menu. The user wants one bind for both, the way a real laser unit's one button works whichever mode is set: tap to toggle the gun's selected device, hold to open the menu and choose it.

## Constraints and assumptions

### Decided

* One bind, keeping the action and key profile row name `LikhosFlashlight`, so the key players saved for Flashlight in released versions carries over. Its label is `Tactical Device (Tap/Hold)`. The `LikhosDeviceMenu` row is gone. It was never released, so only a local saved mapping goes stale, which `clear-keybinds` removes. Ruled out: a new row name, which drops the released key.
* Tap toggles activation and hold opens the menu, with the bind's usual tap and hold split at `tap_ms`. A tap therefore acts on key up, and the menu opens `tap_ms` into the hold rather than on press. Momentary activation is gone. Ruled out: a hold that lights the selection while held.
* The menu behaves as the Point Aim Device Menu did, opened by the hold instead of a press: point at a slot and release to select it, release on the selected one to clear it, release on nothing to change nothing. Each gun keeps its own selection.
* The bind lights exactly what point aim lights: the selection's devices, all taken from the one attachment carrying the first, with every other tactical device on the gun off. It follows the existing selection rules of `actions/point_aim_devices.lua` and adds none of its own.
* Point aim and the tap switch one activation of the gun's selection. Activating lights the selection and turns the gun's other tactical devices off. Deactivating turns them all off. Entering point aim activates and leaving it deactivates, whoever activated. A tap toggles it, so a tap during point aim puts the selection out while the aim goes on, and entering point aim while toggled on changes nothing. Chosen because it makes the code simpler: one state switched by events, with no bookkeeping per source. Ruled out: a selection toggled on before point aim staying lit after it.
* With nothing selected a tap does nothing. Ruled out: falling back to the white light as Flashlight did.
* Activation belongs to the weapon it was switched on. Equipping another weapon drops it, and the old weapon's devices stay as they are, out of reach, as point aim already leaves them. A level load drops it too. Selections survive both.
* A selection made in the menu on an active gun lights at once, with the gun's other tactical devices off. Clearing the selection on an active gun deactivates it. Ruled out: a selection change waiting for the next activation.
* A selection whose devices have left the gun stays selected, unshown in the menu and not clearable from its empty slot. It activates nothing until the devices return, when it lights again, and selecting any filled slot replaces it. Ruled out: clearing a selection from an empty slot, or dropping it when its devices leave.
* The white light has no bind of its own. A gun whose selection is something else reaches its white light through the menu or the vanilla keys.

## Scope

Owned:

* `actions/point_aim_devices.lua`
* `actions/device_menu.lua`
* `actions/devices.lua`
* `keybinds/map.lua`: the Point Aim, Flashlight and Point Aim Device Menu entries only
* `main.lua`: wiring of the modules above
* `config.lua`: the `point_aim_devices` entry
* `README.md` and `CHANGELOG.md` of `likhos-point-and-shoot`

Context only: `actions/point_aim.lua`, `pose/hand_off.lua`, `core/player.lua`, `core/registry.lua`, `core/triggers.lua`, the vanilla attachment wheel classes the menu is built from.

## Solution

### actions/point_aim_devices.lua

Owns each gun's selection and its activation. Defines no action.

* Selection: `SELECTIONS`, `slots` and `select`, keyed by the weapon item UID.
* State, plain values only: the full name of the weapon component the selection is active on, if any, and the weapon point aim was last seen on, which the tick needs to see point aim start and end.
* Activation and deactivation switch the devices at once. Only a gun carrying at least one of its selection's devices activates, and only an active gun deactivates. A gun with nothing selected, or whose selected devices are no longer on it, keeps its devices untouched, so the vanilla keys work as before.
* The tick follows point aim, when its config flag allows: point aim starting activates, point aim ending deactivates. A weapon change drops the state of the old weapon without touching its devices.
* `toggle` deactivates the equipped gun when active and activates it otherwise. With no equipped weapon, or nothing selected on it, it does nothing beyond a debug log line.
* `select` records the selection, and on the active gun lights the new one at once, or deactivates the gun when it clears the selection.
* A reset run on level load drops the activation state. Selections stay.
* Device lookups go through `devices.try`, so a broken game name logs once and leaves the bind and point aim inert rather than raising every frame.

### actions/device_menu.lua

Defines the `LikhosFlashlight` action: its tap calls `point_aim_devices.toggle`, its hold opens the radial menu, its held feeds the mouse into the open menu, and the release after a hold selects the slot pointed at and closes the menu. A tap never opens or closes the menu. The menu itself, its ring, icons, styling, look input and hands-off pose are as the Point Aim Device Menu had them.

### actions/devices.lua

The device kinds, `pick`, `is_on`, `set` and `try`.

### main.lua

Installs `device_menu` with the other actions, runs the `point_aim_devices` tick every frame whatever `point_aim_devices` is set to, since the tap and the menu work without point aim, and resets `point_aim_devices` on level load.

### config.lua

`point_aim_devices` decides only whether point aim activates the selection. Its comment says so, and that Tactical Device works either way.

### keybinds/map.lua

* `LikhosFlashlight`, displayed as `Tactical Device (Tap/Hold)`. Its description: tap to toggle the tactical device selected for the equipped gun; hold for the menu choosing it from white light, vis laser, IR laser or IR laser + light, point at a slot and release to select it, release on the selected one to clear it; Point Aim activates the same selection; each gun keeps its own choice; switch it along with NVG.
* No `LikhosDeviceMenu` entry.
* The Point Aim description says it activates the tactical device selected with Tactical Device.

### README.md and CHANGELOG.md

One README line for Tactical Device (Tap/Hold) in place of the Point Aim Device Menu and Tactical Device lines: tap toggles the selected device, hold opens the radial menu to select it, one per gun. The Point Aim line says point aim activates the device selected there. The `# Unreleased` changelog entry says the Flashlight bind became Tactical Device, tap toggling the device selected in the device menu and hold opening that menu, saved key kept.

## Tradeoffs

* One bind over two: one button per gun as on a real gun and one key fewer, at the cost of momentary activation and of the tap acting on key up, and the menu opening only once the press counts as a hold.
* One activation owned by `point_aim_devices.lua` and switched by both point aim and the tap over tracking each source: point aim and the bind never fight over the devices, at the cost of point aim's end putting out a selection the player toggled on before aiming.
* The action defined in `device_menu.lua`, which owns most of its phases, over `point_aim_devices.lua`, which then stays free of input handling, at the cost of the menu module carrying the toggle's one-line tap.
* Keeping the `LikhosFlashlight` row name over a name matching the new label: the released key carries over, at the cost of an internal name that no longer describes the action, as with `LikhosPointShootingDirect`.
* Dropping the dedicated white light bind: at the cost of a trip through the menu to use the white light on a gun set to anything else.
