# Unreleased
* new White Light keybind: tap toggles the white light, hold lights it while held, whatever device is selected in the device menu
* point aim and Tactical Device now switch only the attachment carrying the selected device, so a white light stays on next to a laser
* Shift+Click in the hideout delivers mission items again, since the game has brought back Deliver in the item context menu
* reverted interaction range increase for objective markers - it was allowing objectives to be used through walls

# 3.1.463
* removed the mix_even and mix_ratio Refill Magazine modes - unfortunately I couldn't make them work reliably on co-op clients.

# 3.0.456
* rebuilt Refill Magazine feature to use new animation and widgets added in 1.4.1.0

# 3.0.442
* reworked point aim device activation to use explicit selection from the new device menu (default=none)
* replaced the Flashlight keybind with Tactical Device: tap toggles the device selected in the device menu, hold opens that menu
* added 2 new modes (mix_even and mix_ratio) to the Refill Magazine function (set in config.lua)
* fixed Refill Magazine sometimes stopping when an ammo stack runs out even though another stack of the same ammo is available
* fixed Refill Magazine picking up ammo stacks that have been moved out reach after refill started
* fixed reload on full rig dropping P90 magazines in some rigs
* set `restrict_ammo_source=true`, `mag_refill_ammo="mix_even"` and `player_body_volume=60` config defaults

# 2.16.414
* added audio icon and mic static sound when using PTT
* removed the TacMed first aid kit migration, since TacMed no longer turns the IFAK and MFAK into pouches
* adjusted food prioritization to be less wasteful

# 2.15.378
* added feature to swap magazines in place instead of dropping them on full rig
* added `restrict_ammo_source` in config.lua to make Refill Magazine take ammo only from the rig and pockets
* Adrenaline/Food hold picks the food or drink restoring the most health when health is missing, otherwise the one restoring the least

# 2.14.369
* added `hide_sell_menu` in config.lua to take Sell out of the item context menu

# 2.13.363
* fixed a co-op host's mod acting on a joining player's controller, pawn and inventory instead of the host's own (untested in co-op)
* renamed the Smart Heal keybind back to Combat Heal
* refactoring and performance tweaks

# 2.13.352
* added magazine refill keybind
* added config for medical items selection from inventory
* renamed several bindings for clarity (saved keys preserved)

# 2.11.336
* added `player_body_volume` in config.lua to lower your own footsteps, breathing and hit reacts

# 2.10.325
* re-enabled sprint cancels crouch for 1.4.0.5 hotfix: sprinting while crouched and moving stands you up into a full sprint

# 2.10.324
* removed the fix for Cancel on the keybind conflict dialog, since the game fixed it in 1.4.0.5
* disabled sprint crouch override feature as 1.4.0.5 broke core abilities in several ways - will wait for next patch to fix or remove it
* tactical device activation now also applies to vanilla point aim and can be disabled with `point_aim_devices` in config.lua

# 2.9.317
* fixed vanilla right click on a keybind binding the right mouse button. It now clears the keybind to None
* fixed vanilla Cancel on the keybind conflict dialog showing the rejected key
* renamed the Point Shooting + Laser (Hold) keybind to Point Aim (Hold)

# 2.8.313
* moved IR light activation from the flashlight keybind to the point shooting (as it should be IRL)
* polished keybinds tooltips

# 2.7.309
* added feature to show ingame clocks in 24h format
* temporary health from painkillers now has a more distinct color
* refactoring

# 2.5.296
* fixed point shooting breaking with the vanilla aim mode set to toggle
* fixed Smart Fire Mode playing the switch animation twice on weapons with burst
* merged Use Adrenaline and Consume Food/Drink into the Adrenaline/Food (Tap/Hold) keybind

# 2.5.269
* added the Smart Fire Mode keybind to select a fire mode directly

# 2.4.264
* sprint (double tap run) now overrides crouch, so you can panic gtfo when discovered sneaking about
* added the Smart Grenade keybind to select grenades predictably

# 2.2.248
* fixed holding Switch Fire Mode (Tap/Hold) not showing the fire mode card after loading from the hideout into a raid (was looking up stale HUD)

# 2.2.237
* added the Switch Fire Mode (Tap/Hold) keybind that allows checking current mode without switching
* moved fire mode card to the center (same place as ammo check) to make it easier to see
* reusing inventory animation for firemode check
* delivery mission drop-off boxes are now marked as objectives

# 2.1.221
* increased interaction markers' tolerance for showing through walls: pickups clipping into tables are now easier to see
* weapon condition shows as a percentage in the inventory
* increased mod stability on UE4SS hot reload (less CTD)

# 2.0.203
* fixed the controls menu showing every vanilla key as unbound in raid. The mod's keybinds now wait for the game's own to load

# 2.0.197
* major refactoring of mod's internals

# 1.8.186
* merged Likho's Backpack mod into this mod, as they have much overlap in inventory management. Delete the `likhos-backpack` folder if you had it installed
* added tooltips for the mod keybinds
* a spent single use item shows `~` instead of `0/1` in the inventory

# 1.7.179
* fixed IV ranking by Smart Heal to not waste Blood IV if Saline IV is enough
* removed the `low_ready_run_delay_ms` as a config option. It was misleading users.

# 1.7.176
* updated for game version 1.4.0.3
* renamed the Use Medical (Tap/Hold) keybind to Smart Heal (Tap/Hold). A key already set on it is kept
* tapping Smart Heal takes the fastest painkiller at any health, even with a dose active, since the game now refreshes the dose
* holding Smart Heal treats a heavy bleed, bleed or fracture, then starts an IV. It uses the fastest item and no longer takes Painkillers
* Consume Food/Drink picks the food or drink by grid position in each container, instead of one from the middle. Smart Heal and Use Adrenaline do the same between items they rank equal

# 1.6.172
* renamed the Combat Heal (Tap/Hold) keybind to Use Medical (Tap/Hold). A key already set on it is kept
* holding Use Medical with no IV and no active dose takes Painkillers. Morphine and the MFAK are left for a tap
* holding Use Medical treats a heavy bleed, bleed or fracture before starting an IV, using the slowest item for it so the fast ones are kept for a fight. It also works at full health
* the blue objective marker also covers mission phones, quest pickups and mission boxes, and shows from at least 10 m away (`plant_marker_range`)
* the objective marker's gear icon stays white and fades out of reach as in vanilla. Only the ring is blue. `plant_marker_min_opacity` is removed

# 1.6.164
* Combat Heal no longer heals or starts an IV on a press. Hold the key to start an IV. The keybind is renamed to Combat Heal (Tap/Hold) and a key already set on it is kept
* Combat Heal takes a painkiller at any missing health when there is nothing else to treat and no dose is active
* the vanilla Hold Breath key also works as hold: keep it down and releasing it lets the breath out. A tap still toggles

# 1.5.161
* the marker on a quest placement spot, where a bomb or bug is planted, is drawn in bright blue so it stands out and stays clearly visible while out of reach. Other interaction markers stay vanilla

# 1.4.144
* added the `Use Adrenaline` keybind: injects an Adrenaline Injector from anywhere in the inventory
* added the `Combat Heal` keybind that intelligently picks a medical item to use

# 1.2.132
* added the Consume Food/Drink keybind: uses the first food or drink item in the inventory, like Quick Heal does for medical items

# 1.1.129
* renamed the Point Shooting (Direct) keybind to Point Shooting + Laser (Hold). A key already set on it is kept

# 1.1.128
* moved the mod's keybinds to their own Likho's Actions section at the top of the controls page

# 1.1.123
* verified on UE4SS experimental v3.0.1-1217 (2026-11-07)

# 1.1.122
* fixed the mod's keybinds sometimes showing as None in the controls menu while still working

# 1.1.117
* fixed the zoom input not folding the magnifier while NVG is on

# 1.1.115
* auto low ready lowers the gun while walking after running
* reduced animation transition jitter

# 1.1.92
* auto low ready lowers the gun right after aiming, sprinting or any other action instead of after 10 seconds of idle

# 1.0.82
* fixed direct point shooting jittering above 60 fps

# 1.0.81
* fixed instant interact softlocking on locked doors/containers after picking up world item

# 1.0.80
* fixed instant interact softlocking after picking up world item

# 1.0.77
* new Interact (Instant) keybind to open containers without hold

# 1.0.73
* moved med item drop on use and whole number item tags out into backpack mod

# 1.0.63
* use counts of medical items, keys and other items with uses show as whole numbers on inventory tiles

# 1.0.60
* spent bandages and painkillers drop on the floor at the end of their use animation, like used health injectors

# 1.0.57
* hooked up magnifier flip to the zoom (mouse scroll) action

# 1.0.53
* fixed occasional crash on mod hot reload

# 1.0.50
* new keybind for flashlight activation

# 1.0.49
* removed flashlights from auto activation

# 1.0.48
* fixed a crash after reloading mods from the UE4SS console

# 1.0.47
* direct point aim picks now picks laser module contextual to NVG

# 1.0.45
* direct point aim turns on the weapon's visible laser while held and turns it off on release; a laser that was already on is left on
* fixed the mod failing to load when the controls menu was not ready at game start

# 1.0.36
* zip now holds the bare mod folder: extract it straight into `ue4ss\Mods`

# 1.0.35
* initial release
* added key binding for direct point aim access
