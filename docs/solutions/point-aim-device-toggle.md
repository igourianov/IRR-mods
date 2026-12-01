# Point aim tactical devices as their own feature

## Intent

In Point and Shoot, tactical device activation is part of the Point Aim (Hold) keybind. It can't be turned off, and it doesn't happen when the player reaches point aim the vanilla way.

Tactical device activation becomes its own feature with its own config toggle. It follows point aim itself, so it works the same whether the player got there through the mod's Point Aim (Hold) keybind or through vanilla aim in point aim mode.

## Constraints and assumptions

Constraints:

- Point aim means the player is aiming and the equipped weapon's point aim mode is on. Aiming is the aim ability being active. The mode is the weapon component's `bIsPointSight`. Only the game's own character has abilities, so a pawn that isn't an `IRRBaseCharacter` (`/Script/Test_C`, from the object dump), such as one outside a raid, is never aiming. Without that check, reading its abilities would raise every frame. If a patch renames the class, aiming reads false without an error. Accepted.
- The mode is sticky in vanilla and can be on while not aiming. It doesn't count as point aim until the player aims.
- Under NVG the game forces the point sight on optics that can't be used with it. That isn't point aim: `bIsPointSight` stays false, and devices stay off. `IsPointSightActive` is ruled out as the mode's source, since nothing is known about what it returns there.
- The choice of devices doesn't change. NVG off: the first visible laser. NVG on: the first IR laser with the first IR light, or the first visible laser when the weapon has no IR laser. A white light is never touched.
- A device that was already on is left alone and stays on afterwards. A device the player turns off during point aim stays off until the next time point aim starts.
- NVG is read once, when point aim starts. Toggling NVG during point aim changes nothing until it next starts. Ruled out: following NVG live.
- No hooks on `TacticalComponent` or `WeaponComponent` functions. Native hooks there crashed the game when the vanilla toggle fired.
- Ruled out: detecting point aim through ability start and end hooks. A mode switch made by a direct `TriggerPointSight` call, as Point Aim (Hold) makes, starts no ability, and whether the mode has flipped by the time the hook for the vanilla switch runs is unknown.

Verified in game on 2026-12-01:

- The aim ability stays active without gaps for the whole aim, with the vanilla aim mode set to hold or to toggle, and while Point Aim (Hold) holds it through injected presses.
- The vanilla point aim mode switch changes `bIsPointSight` at once, during an aim and outside one.
- Reading the aim ability and the mode every frame has no noticeable cost. The tick loop already reads every bind's keys every frame.

## Scope

Owned, all in `likhos-point-and-shoot`:

- `Scripts/actions/point_aim_devices.lua`: the feature.
- `Scripts/actions/point_aim.lua`
- `Scripts/core/player.lua`: the aim ability's state only.
- `Scripts/config.lua`: the toggle.
- `Scripts/main.lua`: installing the feature, its part of the tick loop and its reset on level load.
- `Scripts/actions/devices.lua`: device lookup, switching and NVG.
- `README.md`: the Point Aim entry and the feature's own entry.
- `CHANGELOG.md`: an entry under `# Unreleased`. `mod.txt`: the minor version, since this is a new feature.

Context only: `keybinds/map.lua` (the Point Aim (Hold) description, which covers the aim and the devices it activates by default and stays the same with the toggle off), `lib/hook.lua` (`devices.try`), `actions/flashlight.lua`.

## Solution

### config.lua

`point_aim_devices` turns the feature on. It is on by default. With it off, the mod never switches a device on point aim, and Point Aim (Hold) works as plain point aim.

### core/player.lua

Says which tag the aim ability has and whether the player is aiming. Both `actions/point_aim.lua` and `actions/point_aim_devices.lua` use it, so the aim ability's game names live in one place.

### actions/point_aim_devices.lua

Owns device activation and the rule for which devices suit the player's vision. It is checked every frame from the tick loop and knows nothing about what started the aim.

- When point aim starts on a weapon: the chosen devices that are off are turned on and recorded by full name, together with the weapon. Every lookup runs before any device is switched, so a failed one leaves nothing lit and unrecorded.
- While it lasts on the same weapon: nothing.
- When it ends, by the aim ending or the mode being switched off: the recorded devices still on are turned off.
- When the equipped weapon changes: the record is dropped and nothing is turned off on the old weapon. Point aim on the new weapon counts as a new start.
- Level load drops the record.
- A failure logs once per session and leaves aiming untouched. It isn't retried until point aim starts again.

It holds only plain values between frames, no UObject.

### actions/point_aim.lua

Switches the mode and drives aim, as before. It has no knowledge of devices.

### README

The README lists tactical device activation as a feature of its own under Weapon handling, applying to vanilla point aim and Point Aim (Hold).

### Result the player sees

- Aiming with the vanilla aim key in point aim mode lights the devices, and they go out when the aim ends.
- Switching to point aim mode during an aim lights them, and switching back puts them out.
- Point Aim (Hold) lights them for the time of the aim, as before, including when vanilla aim was already toggled on.
- When the game refuses or ends the aim while the Point Aim (Hold) key is down, the devices are out. They no longer follow the key itself.
- With `point_aim_devices = false`, none of this happens.

## Tradeoffs

- Checking every frame over hooks: one check covers both aim modes, both ways into point aim, mode switches and weapon changes, with no dependency on event order. It costs a few reflection calls per frame.
- Following point aim over following the Point Aim (Hold) key: one rule for both ways in. Devices light a frame or two after the key press, and go out when the aim ends rather than on release.
- On by default: a player who updates gets devices in vanilla point aim without asking. Off by default would drop the activation Point Aim (Hold) has today.
- One toggle for both ways in: devices can't be kept for Point Aim (Hold) and off for vanilla point aim.
- NVG read at the start only: a long toggled aim keeps the wrong device until it is restarted.
