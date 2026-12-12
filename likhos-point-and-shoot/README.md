# Likho's Point and Shoot

Tactical shortcuts, control tweaks and inventory QoL.

**Legend:** `⌨` adds a key under *Settings > Controls > Likho's Actions*.

## Weapon handling

- **Reload on full rig:** swap magazines if they're the same size instead of dropping used mag on the ground.
- `⌨` **Point Aim (Hold):** goes straight into the point aim pose, bypassing ADS. Works best on a mouse side button.
- **Tactical device in point aim:** activates the equipped tactical device (contextual to NVG), in both vanilla and modded point aim.
- `⌨` **Flashlight (Hold/Toggle):** activates the white weapon light, without the radial menu.
- **Hold Breath:** enhances the vanilla binding with a hold mode. Releasing the key lets the breath out, and a tap still toggles.
- `⌨` **Cycle Fire Mode (Tap/Hold):** an enhanced version of the vanilla switch. Tap to switch, hold to see the selected fire mode without switching.
- `⌨` **Select Fire Mode (Tap/Hold/Double Tap):** selects the desired fire mode directly: tap for semi, double tap for burst, hold for auto. Alternative to the above.
- **Magnifier binding:** mouse scroll folds and unfolds the EOTech+Magnifier combo, the same way it zooms an LPVO.

## Item shortcuts

- `⌨` **Combat Heal (Tap/Hold):** tap for a painkiller, hold to treat bleed, fracture or missing health. One problem per press. Uses items from anywhere in the inventory.
- `⌨` **Adrenaline/Food (Tap/Hold):** tap to inject adrenaline, hold to consume food or drink. Uses items from anywhere in the inventory. Recommended to use with [Likho's TacMed](https://www.nexusmods.com/incursionredriver/mods/440), which makes adrenaline, food and drink passive buffs worth keeping up.
- `⌨` **Select Grenade (Tap/Hold/Double Tap):** equips a grenade by type: tap for frag, hold for smoke or gas, double tap for flashbang. Like vanilla, equips grenades only from the rig or pockets.
- `⌨` **Refill Magazine:** loads the fullest magazine in your rig or pockets one round at a time (like the SKS reload) from loose ammo anywhere in the inventory. Press again to stop.

## Movement and stance

- **Low ready by default:** the gun lowers as soon as aiming, sprinting, firing or any other action ends, instead of after vanilla's 10-second delay. Reloading and interacting keep it lowered. Turn on auto low ready in the gameplay settings to use it.
- **Sprint cancels crouch:** crouched and moving, sprint stands you up into a full sprint.

## Interaction

- `⌨` **Interact (Instant):** opens containers without the hold delay. Locked containers still take the unlock time, but without holding the key. The vanilla *Interact* is unaffected.
- **Objective markers:** quest objectives get a bright blue ring instead of vanilla's pale grey one, visible from at least 10 m, so you no longer need the map to find them. Interaction markers also show through walls, so a quest item clipped into a table is still marked.

## Inventory

- **Quick sell:** *Shift+Click* sells an item in the hideout.
- **Hide Sell option from the context menu:** off by default. Set `hide_sell_menu = true` in config.lua to take *Sell* out of the item context menu, so it can't be picked by accident instead of *Repair*. You can still use *Bulk Sale* and *Shift+Click* to sell.
- **Quick slot auto refill:** a quick slot refills with an item of the same type after use and shows how many single-use items you have left. *Click* a quick slot in the inventory to clear it.
- **Item use counts and condition:** less visual clutter in the inventory. Weapon and USB hack device condition shows as a percentage.

## HUD

- **Temporary health color:** recolors the temporary health added by a painkiller to be distinct from the permanent health.
- **24-hour clock:** in-game clocks show 24-hour time instead of AM/PM.
- **Voice indicator:** the speaker icon pops up above the health bar while your mic is sending. It turns green while voice chat is connected. In solo, where voice chat doesn't connect, it keeps the vanilla color.

## Vanilla fixes

- **Right click on a keybind:** vanilla binds the right mouse button to it right away. Now *Right Click* clears the keybind to None. The right mouse button can still be bound after a *Click* on the keybind.
- **Player body volume:** config var to lower your own footsteps volume without lowering enemy footsteps. Enemies hear you as before. Set in `config.lua`, off by default.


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

# Configuration

Every feature added by this mod can be disabled in `PROJECT QUARANTINE\Test_C\Binaries\Win64\ue4ss\Mods\likhos-point-and-shoot\Scripts\config.lua`.

Other settings there:

- `tap_ms`: longest press that counts as a tap, in milliseconds. A longer press is a hold.
- `double_tap_ms`: longest gap after a tap for a second press to count as a double tap, in milliseconds. On a key that also takes a double tap, a single tap waits out this window.
- `restrict_medical_source`: `true` makes Combat Heal and the adrenaline tap use only the medical items in your rig or pockets.
- `mag_refill_round_ms`: time Refill Magazine takes to load one round, in milliseconds.
- `restrict_ammo_source`: `true` makes Refill Magazine load only the loose ammo in your rig or pockets.
- `mag_refill_ammo`: the order Refill Magazine loads ammo in when the inventory holds several types of the magazine's caliber. `"best"` loads the highest penetration first, `"worst"` the lowest.
- `objective_marker_color`: objective ring color as `"#RRGGBB"`.
- `objective_marker_range`: distance in meters at which an objective marker first shows.
- `temp_health_color`: painkiller temporary health color as `"#RRGGBB"`.
- `player_body_volume`: volume of your own body sounds, from 0 to 100 percent of the game's volume.

