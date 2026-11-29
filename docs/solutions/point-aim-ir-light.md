# Point Shooting IR light

## Intent

In Point and Shoot, a weapon's devices fall into two kinds of unit. A flashlight is a white light only unit. A PEQ-15 or similar is an IR unit whose IR laser and IR light work together off one button.

The Point Shooting + Laser (Hold) action is that button for the IR unit: under NVG it lights the IR laser and the IR light together. The Flashlight (Hold/Toggle) action is the flashlight's button and works with white lights only, so it never switches the IR light, NVG or not.

## Constraints and assumptions

- Game names for lasers, lights and night vision are the ones `actions/devices.lua` already uses. No new game name is needed.
- A light is IR when its `bHasInfraredMode` flag is true, which holds only for the PEQ-15's IR illuminator. A laser is IR or visible by its default laser material. Both are existing findings in `actions/devices.lua`.
- An IR light comes only as part of an IR unit, so a weapon with an IR light also has an IR laser. An IR laser may come without an IR light. The IR light is therefore lit only together with an IR laser, never with the visible laser fallback.
- One IR unit per weapon is assumed. The IR light is paired with the IR laser by presence on the weapon, not by which attachment carries each. Pairing by attachment would need a game name for a device's owning attachment, which has no recon.
- The game lists an IR unit's laser and light as two separate entries in the weapon's `TacticalAttachments`, each with its own device state. So the mod switches them as two devices to act as one button.
- Ruled out: Point Shooting falling back to a white light under NVG when the weapon has no IR light. A white light under NVG gives the player away and washes out the image, so no light is turned on instead.
- Ruled out: Point Shooting turning on any light without NVG. Without NVG it turns on the visible laser only, as before.
- Ruled out: changing the laser rule. Under NVG the laser is the IR one, or the visible one when the weapon has no IR laser. Without NVG it is the visible one.
- The Flashlight action keeps its tap to toggle and hold for momentary behavior. Only which light it picks changes.

## Scope

Owned:
- `likhos-point-and-shoot/Scripts/actions/devices.lua`
- `likhos-point-and-shoot/Scripts/actions/point_aim.lua`
- `likhos-point-and-shoot/Scripts/actions/flashlight.lua`
- The `LikhosPointShootingDirect` and `LikhosFlashlight` entries in `likhos-point-and-shoot/Scripts/keybinds/map.lua`: their descriptions only. Row names stay, since the saved key is stored under them.
- The Point Shooting and Flashlight lines in `likhos-point-and-shoot/README.md`.
- An entry under `# Unreleased` in `likhos-point-and-shoot/CHANGELOG.md`, and the minor version in `mod.txt`, since this is a new feature.

Context only: `core/player.lua` (pawn and weapon component lookup), `core/registry.lua` (action definition), `lib/hook.lua` (`devices.try`).

## Solution

### actions/devices.lua

Knows tactical devices and the player's vision. Each action applies its own vision rule on top of it.

- Exposes whether the player's NVG is on, read from the night vision subsystem at call time.
- Finds the first device on a weapon component of a given kind (`laser` or `light`) and vision (`ir` or `visible`), or nil when the weapon has none. Selection is by presence, so an already-on device counts.
- Offers `try`, `find`, `is_on`, `set` and `off` for switching a device and reaching one recorded earlier by full name.
- A missing game name raises, and callers that must go on without the device call through `devices.try`.

Its header points to this doc.

### actions/point_aim.lua

On press, besides the point sight and aim handling, reads NVG once and turns on:
- the laser by the laser rule: IR laser under NVG, else the visible one, without NVG the visible one;
- under NVG, the IR light of the IR unit. Since an IR light comes only with an IR laser, it is lit only alongside the IR laser.

Each device present and off is turned on and recorded. Both lookups run before either device is switched, so a failed lookup leaves both devices off and the hold goes on without them.

The hold state records the full names of the devices this press turned on, zero, one or two. Release turns each of them off through `devices.off` when the weapon is still the one the press found, so release puts out exactly what the press lit. After a weapon swap mid-hold they stay on.

### actions/flashlight.lua

Switches the first white light on the weapon, whether NVG is on or off. A tap toggles it, a hold lights it until release.

### Keybind descriptions and README

- Point Shooting: says it turns on the first laser on the gun, IR when present and NVG is on, and under NVG also the IR light when present.
- Flashlight: says it turns on the first white light on the gun.

### Result the player sees

- NVG on, PEQ-15 mounted: holding Point Shooting lights the IR laser and the IR illuminator, and releasing puts both out.
- NVG off: holding Point Shooting lights the visible laser only.
- Flashlight under NVG on a gun with a white light and a PEQ-15: switches the white light. On a gun with only a PEQ-15: nothing.

## Tradeoffs

- Each action holds its own vision rule (the laser falls back to visible, the IR light comes only with the IR laser, the white light is independent of NVG). That costs a short rule per action, and in return `devices.lua` stays one parameterized lookup instead of a fallback table keyed by caller.
- The IR light is reachable only through Point Shooting under NVG or the vanilla radial menu.
