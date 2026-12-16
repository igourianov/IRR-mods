# Device switch bind

## Intent

The Flashlight (Hold/Toggle) bind only works the gun's white light. The user wants it replaced by a bind that activates whatever the gun has selected in the Point Aim Device Menu, the way a real laser unit's activation button works whichever mode is set: tap to toggle, hold for momentary activation.

## Constraints and assumptions

### Decided

* The bind keeps the action and key profile row name `LikhosFlashlight`, so the player's saved key carries over. Only its label and description change. Ruled out: a new row name, which drops the saved key and leaves a stale mapping for `clear-keybinds`.
* The bind's label is `Tactical Device (Hold/Toggle)`.
* The bind lights exactly what point aim lights: the selection's devices, all taken from the one attachment carrying the first, with every other tactical device on the gun off. It follows the existing selection rules of `actions/point_aim_devices.lua` and adds none of its own.
* Point aim and the bind switch one activation of the gun's selection. Activating lights the selection and turns the gun's other tactical devices off. Deactivating turns them all off. Entering point aim activates and leaving it deactivates, whoever activated. The bind's press toggles it, so a tap during point aim puts the selection out while the aim goes on, and entering point aim while toggled on changes nothing. Chosen because it makes the code simpler: one state switched by events, with no bookkeeping per source. Ruled out: a selection toggled on before point aim staying lit after it.
* With nothing selected the bind does nothing. Ruled out: falling back to the white light as Flashlight did.
* Tap and hold keep Flashlight's timing: the press toggles at once, and the release after a hold deactivates only when that press activated. A hold while active therefore deactivates on press and leaves it off.
* Activation belongs to the weapon it was switched on. Equipping another weapon drops it, and the old weapon's devices stay as they are, out of reach, as point aim already leaves them. A level load drops it too. Selections survive both, as now.
* A selection made in the menu on an active gun lights at once, with the gun's other tactical devices off. Clearing the selection on an active gun deactivates it. Ruled out: a selection change waiting for the next activation.
* The white light has no bind of its own any more. A gun whose selection is something else reaches its white light through the menu or the vanilla keys.

## Scope

Owned:

* `actions/point_aim_devices.lua`
* `actions/flashlight.lua`
* `actions/devices.lua`
* `keybinds/map.lua`: the Point Aim, Flashlight and Point Aim Device Menu entries only
* `main.lua`: wiring of the modules above
* `config.lua`: the `point_aim_devices` entry
* `README.md` and `CHANGELOG.md` of `likhos-point-and-shoot`

Context only: `actions/device_menu.lua` (calls `point_aim_devices.slots` and `select`, unchanged), `actions/point_aim.lua`, `core/player.lua`, `core/registry.lua`, `core/triggers.lua`.

## Solution

### actions/point_aim_devices.lua

Owns each gun's selection and its activation, and defines the `LikhosFlashlight` action through `registry.define` in an `install`, as `device_menu.lua` defines its own.

* Selection: `SELECTIONS`, `slots` and `select` as today, keyed by the weapon item UID.
* State, plain values only: the full name of the weapon component the selection is active on, if any, and the weapon point aim was last seen on, which the tick needs to see point aim start and end.
* Activation and deactivation switch the devices at once. Only a gun with a selection activates, and only an active gun deactivates. A gun with nothing selected keeps its devices untouched, so the vanilla keys work as before.
* The tick follows point aim, when its config flag allows: point aim starting activates, point aim ending deactivates. A weapon change drops the state of the old weapon without touching its devices.
* The bind's press with no equipped weapon does nothing beyond a debug log line. Otherwise it deactivates an active gun and activates an inactive one, which with nothing selected does nothing beyond a debug log line. Its `hold_release` deactivates when that press activated. Its `reset` drops the activation state on level load.
* `select` records the selection, and on the active gun lights the new one at once, or deactivates the gun when it clears the selection.
* Device lookups go through `devices.try`, so a broken game name logs once and leaves the bind and point aim inert rather than raising every frame.

### actions/flashlight.lua

Not part of the solution: the bind lives in `point_aim_devices.lua`.

### actions/devices.lua

The device kinds, `pick`, `is_on`, `set` and `try`, as today. Nothing outside it reaches a device by recorded full name, since activation switches the selection as a whole.

### main.lua

Installs `point_aim_devices` with the other actions and runs its tick every frame whatever `point_aim_devices` is set to, since the bind and the menu work without point aim.

### config.lua

`point_aim_devices` decides only whether point aim activates the selection. Its comment says so. The bind and the menu are always available, like every other bind.

### keybinds/map.lua

* `LikhosFlashlight`, displayed as `Tactical Device (Hold/Toggle)`, described as activating the device selected in the Point Aim Device Menu, hold for momentary activation, tap to toggle.
* The Point Aim Device Menu description says the selection is what Point Aim and Tactical Device activate.
* The Point Aim description is unchanged.

### README.md and CHANGELOG.md

The README's Flashlight line becomes a Tactical Device line saying it activates the menu's selection, tap to toggle, hold for momentary. The menu line says the selection serves both point aim and the bind. One `# Unreleased` changelog entry says the Flashlight bind became Tactical Device, activating the menu's selection, saved key kept.

## Tradeoffs

* One activation owned by one module over a separate bind module: point aim and the bind never fight over the devices, and there is no contract between two owners. The cost is that `point_aim_devices.lua` now carries a bind and a name narrower than its job.
* One activation switched by both point aim and the bind over tracking each source: simpler state and no per-tick recomputation, at the cost of point aim's end putting out a selection the player toggled on before aiming.
* Keeping the `LikhosFlashlight` row name over a name matching the new label: the saved key carries over, at the cost of an internal name that no longer describes the action, as with `LikhosPointShootingDirect`.
* Dropping the dedicated white light bind: one button per gun as on a real gun, at the cost of a trip through the menu to use the white light on a gun set to anything else.
