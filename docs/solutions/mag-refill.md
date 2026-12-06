# Mag refill

## Intent

Point and Shoot gets a Refill Magazine key. Pressing it starts loading the fullest non-full magazine carried in the rig or pockets one round at a time from loose ammo anywhere in the player inventory, with the SKS round insert sound per round. The magazine and the ammo stack being used are locked by the game's own in-use state while the refill runs. Pressing the key again, or the magazine filling up, stops it.

## Constraints and assumptions

### Game internals

From the CXXHeaderDump of 2026-11-12, the UE4SS object dump and the cooked assets of 1.4.0.5 (Steam build 27091646), read 2026-12-06:

- A magazine's definition has one `ItemContainers` entry of class `U_Ammunition_C` (an `InventoryEquipToContainerSettings`) whose `SupportedItems` list the calibers it takes. `ID_AR-15_Colt_A2_Stanag_556x45_30Rnd` lists `UISI_556` and `UISI_x300_Blackout`. Magazine tags sit under `Inventory.Items.Attachments.Mag.`.
- Loose rounds are stackable items (`MaxStack` 60) tagged `Inventory.Items.Ammunition.Rounds.<caliber>.<type>`, e.g. `...556x45.M855`, `...x300 Blackout.M62`. The caliber is the second to last tag segment.
- An ammo definition's `ItemStats` carry its penetration under config class `U_Penetration_C`: 5.56 FMJ 22, 5.56 M855 32, 300 BLK M62 25. Damage (`U_Damage_C`) runs the other way for armor piercing rounds: FMJ 64, M855 56.
- `InventoryComponent` has `IsContainerSupportingItem(MainContainer, ContainerIndex, ToAddItem)`. `InventoryFunctionLibrary` has the statics `GetMagCapacity(ContainerItem, Capacity, MaxCapacity)` and `PostInventoryAudioEvent(WorldContextObject, UAkAudioEvent)`.
- The SKS round insert is the Wwise event `/Game/WwiseAudio/Events/Default_Work_Unit/Weapons/Firearms/Play_SKS_LoadBullet` (`pakchunk0`).
- The inventory tile `W_InventoryItem_C` (`/Game/Blueprints/InventorySystem/Widgets/W_InventoryItem`) has an `ItemPending` border and an `ItemPendingAnim`, driven by `OnItemIsPending(FPickUpContainerState)` and `StopPending`. `EPickupState` is `None`, `Pending`, `InCart`. An item context has `bValidIfPending`.
- `InventoryComponent:RefillMag(Mag)` exists. It is taken to be the infinite ammunition refill (it sits beside `SetInfiniteAmmunition`) and takes no rounds from the inventory, so it is not used.

Seen in game with a throwaway `likhos-debug` probe on 1.4.0.5, 2026-12-06, loading the SKS round by round in the hideout:

- Each round is one `InventoryComponent:RequestInternalReload(Bullets, NewMainContainerUID)` with the loose stack and the SKS magazine's storage UID. The game splits one round off as a `RequestMoveItem` into that storage, merging it into the same type's stack there, and lowers the source with `RequestUpdateItem`. Rounds land about 1.33 s apart.
- The in-use lock is on the tiles only. Before each round, every live tile of the ammo stack gets `ItemWidget:HandlePickupStateUpdated` with state `Pending`. The SKS's own tile doesn't. The item's `CurrentState`, the component's `PickupState` and the tile's drag and context menu flags don't change.
- A magazine's rounds are items in its own storage, the main container under the magazine's `ItemUID`, with settings `U_Ammunition_C`. Loose ammo sits in `InventorySpatialContainerSettings` containers. A magazine in a rig slot sits in a container with settings such as `U_Mag_AR-15_C`.
- `InventoryFunctionLibrary:GetVendorComponent` returns the hideout's `BP_VendorComponent_C` and nothing in a raid (Delta), so vendor prices can't rank ammo in a raid.
- A magazine's capacity is `MaxEquippedCount` of its storage's one container element settings: 60 for the PMAG, 30 for the AK-12 magazine, 10 for the SKS magazine. `GetMagCapacity` can't be called from UE4SS Lua: its out params take no table.
- A magazine's storage can hold several stacks, e.g. 5.45 PS 3, BP 18, PS 9.
- `RequestInternalReload` with a loose 5.45 BP stack and an AK-12 magazine's `ItemUID` loads one round into that detachable magazine: the stack went from 60 to 59 and the magazine's BP stack from 8 to 9.
- `HandlePickupStateUpdated` called by the mod with `Pending` on the live tiles of a magazine and a stack locks both as the SKS reload does: they flash, can't be moved and their context actions are disabled. `None` unlocks them.

- A round loaded through `RequestInternalReload` is saved like a manual load, and `PostInventoryAudioEvent` with `Play_SKS_LoadBullet` is heard in first person, in the hideout and in a raid (Delta).

### Ruled out

- No mixing calibers in one magazine. 5.56 and 300 BLK both fit AR-15 magazines but no weapon fires both. A magazine holding rounds keeps their caliber. An empty magazine takes the caliber of the first source in order. Which caliber an empty magazine gets when both are carried is left undefined: magazines are rarely empty and carrying both calibers is rare. No weapon lookup.
- No ammo type mixing mode for now. A later piece of work may add one.
- One magazine per refill. A full magazine ends it, and the next press starts the next magazine.
- No hold mode for now. The key is a toggle. A later piece of work may make it a hold.
- No reload animation, no HUD progress bar. The tile's in-use flashing and the per-round sound are the feedback.
- Rounds already loaded in a magazine or a weapon are never a source. Only loose stacks are.
- Magazines attached to a weapon, or carried outside the rig and pockets, are never refilled.
- A hot reload during a refill leaves its tiles locked until the inventory rebuilds them: the reloaded mod starts with no session and no record of the old one.
- Co-op is not checked: there is no way to test a client here. The refill goes through the same request the SKS reload makes and is expected to behave like it.

## Scope

Owned:

- `likhos-point-and-shoot/Scripts/actions/mag_refill.lua`: the action, new.
- `likhos-point-and-shoot/Scripts/keybinds/map.lua`: the bind's row.
- `likhos-point-and-shoot/Scripts/inventory/inventory.lua`: shared item reads the action needs, where they fit beside the existing ones.
- `likhos-point-and-shoot/Scripts/config.lua`, `main.lua`, `README.md`, `CHANGELOG.md`, `mod.txt` (minor bump).
- `docs/modding-findings.md`: the verified magazine, ammo, lock, price and audio findings.

Context only: `core/input.lua`, `core/triggers.lua` and `core/registry.lua` (bind polling, menu gate and phases), `inventory.rig_and_pockets` and `inventory.items`.

## Solution

### Bind

`LikhosMagRefill`, row "Refill Magazine (Toggle)", unbound by default, placed after Smart Grenade in `keymap.BINDS`. Its description says a press starts loading the fullest magazine in the rig or pockets from ammo anywhere in the inventory, and another press stops it.

The action defines `press` only: a press with no refill running starts one at once, a press during one ends it. Level load ends it through the action's `reset`. The refill advances from `main.lua`'s every-frame tick loop, beside `point_aim_devices.tick`, since the bind's own phases only run while the key is down.

The press is gated like every bind: it does nothing while the mouse cursor shows, as the SKS reload can't be started or stopped from the inventory either. A refill already running keeps going with the inventory or any menu open.

### Config

- `mag_refill_round_ms = 300`: time to load one round. A 30 round magazine takes 9 s.
- `mag_refill_ammo = "best"`: which ammo type goes first when the magazine's caliber has several in the inventory. `"best"`: highest penetration first. `"worst"`: lowest first.

### Refill session

`actions/mag_refill.lua` holds one session: the magazine and the source stack, by `ItemUID`, and the time the next round lands. It holds no UObject between frames and re-reads both items from the inventory component every round.

On press:

1. Magazine: the fullest non-full magazine directly in a container from `inventory.rig_and_pockets` that has at least one source, its fill being the rounds in its storage against that storage's `MaxEquippedCount`. Ties go to grid order. Magazines elsewhere, such as the backpack, are never considered.
2. Sources, found for each magazine in turn: every loose ammo stack in the player inventory, outside any magazine or weapon, that the magazine's ammo container supports and that matches the caliber of the rounds already in the magazine, if any. Ordered by penetration as `mag_refill_ammo` says, then by type, then smallest stack first within a type. An empty magazine takes the caliber of the first source, and the rest of that caliber stay.
3. No magazine with a source: the press does nothing and logs at debug.
4. The magazine and the first source are set in use.

In use is the tiles' pending state, the one the SKS reload puts on its ammo stack: every live tile of the item gets `HandlePickupStateUpdated` with `Pending`, and `None` to release it. The lock lives on the tiles only, so the session sets it again on every round, which covers tiles built after it started, such as when the inventory is opened mid-refill.

Every `mag_refill_round_ms` while the refill runs, the session first checks the previous round's request: the magazine holds more rounds than before it, and `Play_SKS_LoadBullet` plays, or it doesn't and the session ends. Then one round is requested from the source into the magazine's storage through `RequestInternalReload`, the call the SKS reload makes. The next round is timed from when this one ran, so a stalled frame never bunches rounds.

- The request takes the source's last round: the source is released and the next source in order still in the inventory is set in use. With none left, the session ends once that round is checked.
- The magazine is full: the session ends.
- The magazine or the source is gone or has moved: the session ends.
- An error during a round ends the session.

When the session ends, by a second press, reset or any of the above, the magazine and source are released from the in-use state. A round partly timed when the session ends is not loaded.

### Result

After a press in a raid, the magazine's tile and the ammo stack's tile flash and can't be moved, a round lands every 0.3 s with the SKS insert sound and the magazine's count climbs. It switches stacks on its own, stops when the magazine is full and stops at the next press. Opening the inventory doesn't stop it.

## Tradeoffs

- Penetration alone for "best": it reads from the ammo definition anywhere, while the vendor price can't be read in a raid. Damage is left out, as armor piercing rounds trade some damage for penetration.
- An undefined caliber choice for an empty magazine over a weapon lookup: simpler, at the cost of an empty AR-15 magazine possibly getting the caliber the player didn't want when both are carried.
- Fullest magazine first: a refill yields a full magazine sooner.
- Checking a round one round later over at once: a request the game applies late still counts, at the cost of the insert sound trailing its round by one interval and the lock lasting one interval past the last round.
- One magazine per refill over moving on to the next: the player decides when to start each magazine.
- A toggle over a hold: the refill runs hands free, at the cost of the key doing nothing with the inventory open, so a refill can't be stopped from there. The SKS reload has the same limit.
- Locking the magazine as well as the stack goes beyond the SKS reload, which locks only the stack. A lock that lives on the tiles has to be set again every round, and a tile built between two rounds stays unlocked until the next one.