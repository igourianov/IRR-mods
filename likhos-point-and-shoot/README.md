# Likho's Point and Shoot

Tactical shortcuts, control tweaks and inventory QoL.

**Legend:** `⌨` adds a key under *Settings > Controls > Likho's Actions*.

Every mod feature, that isn't a new keybind, can be disabled in `config.lua`.

## Weapon handling

- **Reload on full rig:** swap magazines if they're the same size instead of dropping used mag on the ground. Works in single player and as a co-op host only. On a co-op client the host runs the reload, out of the mod's reach.
- `⌨` **Point Aim (Hold):** goes straight into the point aim pose, bypassing ADS. Optionally activates tac device selected below. Works best on a mouse side button.
- `⌨` **Tactical Device (Tap/Hold):** tap to toggle the selected device, hold for a radial menu to select it: white light, vis laser, IR laser or IR laser + light, one at a time (you only have one thumb available). Each gun keeps its own choice.
- `⌨` **White Light (Hold/Toggle):** tap to toggle the white light, hold for momentary activation, whatever device is selected above. A light toggled on stays on while you use a laser.
- `⌨` **Cycle Fire Mode (Tap/Hold):** an enhanced version of the vanilla switch. Tap to switch, hold to see the selected fire mode without switching.
- `⌨` **Select Fire Mode (Tap/Hold/Double Tap):** selects the desired fire mode directly: tap for semi, double tap for burst, hold for auto. Alternative to the above.
- **Hold Breath:** enhances the vanilla binding with a hold mode. Releasing the key lets the breath out, and a tap still toggles.
- **Magnifier binding:** mouse scroll folds and unfolds the EOTech+Magnifier combo, the same way it zooms an LPVO.

## Item shortcuts

- `⌨` **Combat Heal (Tap/Hold):** tap for a painkiller, hold to treat bleed, fracture or missing health. One problem per press. Uses items from anywhere in the inventory. Quickest items first.
- `⌨` **Adrenaline/Food (Tap/Hold):** tap to inject adrenaline, hold to consume food or drink. Uses items from anywhere in the inventory. Recommended to use with [Likho's TacMed](https://www.nexusmods.com/incursionredriver/mods/440), which makes adrenaline, food and drink passive buffs worth keeping up.
- `⌨` **Select Grenade (Tap/Hold/Double Tap):** equips a grenade by type: tap for frag, hold for smoke or gas, double tap for flashbang. Like vanilla, equips grenades only from the rig or pockets.
- `⌨` **Refill Magazine:** refill a magazine from your rig/pockets with loose ammo. Loads the best or worst ammo first (set `mag_refill_ammo` in `config.lua`). Press again to stop.

## Movement and stance

- **Low ready by default:** the gun lowers as soon as aiming, sprinting, firing or any other action ends, instead of after vanilla's 10-second delay. Reloading and interacting keep it lowered. Turn on auto low ready in the gameplay settings to use it.
- **Sprint cancels crouch:** crouched and moving, sprint stands you up into a full sprint.

## Interaction

- `⌨` **Interact (Instant):** opens containers without the hold delay. Locked containers still take the unlock time, but without holding the key. The vanilla *Interact* is unaffected.
- **Objective markers:** quest objectives get a bright blue ring instead of vanilla's pale grey one, visible from at least 10 m, so you no longer need the map to find them.

## Inventory

- **Quick sell/deliver:** *Shift+Click* sells an item in the hideout, or delivers it if a mission needs it.
- **Hide Sell option from the context menu:** off by default. Set `hide_sell_menu = true` in config.lua to take *Sell* out of the item context menu, so it can't be picked by accident instead of *Repair*. You can still use *Bulk Sale* and *Shift+Click* to sell.
- **Quick slot auto refill:** a quick slot refills with an item of the same type after use and shows how many single-use items you have left. *Click* a quick slot in the inventory to clear it.
- **Item use counts and condition:** less visual clutter in the inventory. Weapon and USB hack device condition shows as a percentage.
- **Magazine progress ring:** is driven by the magazine load rather than the source ammo stack size.

## HUD

- **Temporary health color:** recolors the temporary health added by a painkiller to be distinct from the permanent health.
- **24-hour clock:** in-game clocks show 24-hour time instead of AM/PM.
- **Voice comms:** adds visual and audio cues when using voice communication.

## Vanilla fixes

- **Right click on a keybind:** vanilla binds the right mouse button to it right away. Now *Right Click* clears the keybind to None. The right mouse button can still be bound after a *Click* on the keybind.
- **Player body volume:** config var to lower your own footsteps volume without lowering enemy footsteps. Enemies hear you as before.


# Install UE4SS (prerequisite)

The mod runs on the UE4SS experimental release, which is not included in the mod zip. Tested with the release of 2026-11-07 (v3.0.1-1217). The stable 3.0.1 does not work with this game. If you already have it installed for another mod, skip to the mod installation.

1. Download the `UE4SS_v3.0.1-*.zip` file from the [UE4SS experimental release](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/experimental-latest) and extract it into `PROJECT QUARANTINE\Test_C\Binaries\Win64\`. You should end up with `dwmapi.dll` and a `ue4ss` folder there.
2. In `PROJECT QUARANTINE\Test_C\Binaries\Win64\ue4ss\UE4SS-settings.ini` set the engine version. The game crashes on the first tick without it:

```ini
[EngineVersionOverride]
MajorVersion = 5
MinorVersion = 6
```

3. Launch the game once. If `PROJECT QUARANTINE\Test_C\Binaries\Win64\ue4ss\UE4SS.log` appears, UE4SS works.

# Install this mod

Extract `likhos-point-and-shoot.zip` into `PROJECT QUARANTINE\Test_C\Binaries\Win64\ue4ss\Mods\`. You should end up with a `likhos-point-and-shoot` folder there.

To uninstall, delete the `PROJECT QUARANTINE\Test_C\Binaries\Win64\ue4ss\Mods\likhos-point-and-shoot` folder.

