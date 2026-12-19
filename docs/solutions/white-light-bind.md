# White light bind

## Intent

Bring back a dedicated key in Point and Shoot for just the white weapon light, next to Tactical Device. The white light is then one press away whatever Tactical Device has selected, without opening the device menu.

- Tap: toggles the white light.
- Hold: lights it for as long as the key is held.

The gun's devices behave like real ones: each attachment has its own button, and whichever key works an attachment presses that same button.

- Working one attachment leaves the others as they are. A white light toggled on stays on while point aim or Tactical Device works a laser unit.
- Keys that work the same attachment share its state. A white light toggled on with its key goes out at the end of a point aim that has White Light selected, and one lit by that point aim goes out on a press of the White Light key.

## Constraints and assumptions

Constraints:

- The bind has its own mapping name, `LikhosWhiteLight`, unbound by default. `LikhosFlashlight`, the name of the old Flashlight key, carries the players' saved Tactical Device key and stays with Tactical Device.
- The key neither reads nor changes the gun's Tactical Device selection. It works with NVG on or off and with `point_aim_devices` off.
- A selection stays a single choice per gun, since the player has one thumb. The device menu offers no laser and white light combination.
- The attachment is what a button belongs to. Every weapon flashlight in the game is a white light only attachment, and the laser units carry lasers and IR lights only. An attachment with both a white light and a laser would be one button, so lighting one would put the other out.
- The mod's input actions are built once per game session, so the new row appears after a game restart, not after a hot reload.
- Ruled out: remembering which key lit a device. The devices' own state is the only record, so the keys can't disagree about it.
- Switching a device on one attachment leaves the devices on the gun's other attachments as they are (seen in game).

## Scope

Owned:

- `likhos-point-and-shoot/Scripts/actions/devices.lua`: finding a gun's tactical devices, the selections, switching them on and off for point aim, Tactical Device and the White Light key, and the White Light action.
- `likhos-point-and-shoot/Scripts/actions/device_menu.lua`: only its calls into `actions/devices.lua`.
- `likhos-point-and-shoot/Scripts/keybinds/map.lua`: the `LikhosWhiteLight` entry of `BINDS`.
- `likhos-point-and-shoot/Scripts/main.lua`: installing the module.
- `likhos-point-and-shoot/README.md`, `CHANGELOG.md` and `mod.txt`: the feature's line, its entries and the minor version.

Context only: the rest of `actions/device_menu.lua` (the radial menu and the Tactical Device action, which calls the toggle and the select), `core/triggers.lua` (tap and hold phases), `core/registry.lua` (action definition and reset on level load), `keybinds/menu.lua` (builds the row from `BINDS`).

## Solution

`actions/devices.lua` is the one module for tactical devices. It switches a selection on one gun, and only on the attachment that carries it:

- On: the selection's devices are lit and the same attachment's other devices are off.
- Off: all of that attachment's devices are off.
- A selection counts as on when its devices are lit, whoever lit them. No separate activation state is kept.
- A gun without the selection's devices is left alone.

Three callers use it:

- **Point aim** switches the gun's selection on when it starts and off when it ends, whether or not it was on before. The only thing it keeps is the weapon point aim was last seen on, to tell start from end. A weapon change drops that, and the old weapon's devices stay as they are.
- **Tactical Device's tap** toggles the gun's selection.
- **The White Light key** toggles the White Light selection, whatever the gun has selected.

Changing the gun's selection in the menu while the old one is on moves the light over: the old selection goes off and the new one on. Clearing the selection turns it off. While the old one is off, changing it lights nothing.

It also defines the White Light action through `core/registry.lua`, like the other bind features, and holds no UObject between calls. The light reacts on the press. The release of a hold puts the light out if that press lit it and the same gun is still equipped. The release of a tap, or of a press that put the light out, changes nothing. A level load drops what the press left behind. Without an equipped gun or a white light on it, the key does nothing.

`keybinds/map.lua` lists `LikhosWhiteLight` right after Tactical Device, shown in the controls menu as **White Light (Hold/Toggle)**. Its description says a tap toggles the white light, a hold lights it while held and the key works whatever Tactical Device has selected.

Results the player can observe:

| Selected | White light before | Action | White light after |
| --- | --- | --- | --- |
| Laser | on | point aim, then leave it | on throughout, the laser comes and goes beside it |
| Laser | on | Tactical Device taps | on throughout, the laser toggles |
| White Light | on, lit with its key | point aim, then leave it | on while aiming, off after |
| White Light | on, lit by point aim | White Light key while aiming | off, and still off after |
| White Light | on, lit with either key | tap either key | off |

`README.md` has a **White Light (Hold/Toggle)** line after Tactical Device. `CHANGELOG.md` has the new keybind under `# Unreleased`, and that point aim and Tactical Device no longer turn off devices on other attachments. `mod.txt`'s minor version is one higher than before the feature, patch unchanged.

## Tradeoffs

- One button per attachment over a selection that takes over the whole gun: a light doesn't go out because the player point aimed with a laser. The cost is that a device left on elsewhere, such as a second laser unit lit with the vanilla keys, stays on until it is switched off itself.
- Reading the devices' state over tracking activation: the keys always agree and a tap always has a visible effect, also after a weapon swap. The cost is that a light toggled on with its key also counts as the White Light selection being on, so changing the selection from White Light to a laser at that moment puts the light out and lights the laser.
- Switching on the press over on the release: the light comes on without the tap delay and a hold is momentary from its first frame. It leaves no room for a different function on hold.
- A held White Light key burns alongside a laser held by point aim, which one thumb couldn't do on a real gun. Enforcing it would mean putting the laser out and restoring it on release.
