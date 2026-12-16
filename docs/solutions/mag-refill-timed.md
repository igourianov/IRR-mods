# Refill Magazine on vanilla timed loading

## Intent

Game 1.4.1.0 (Steam build 27444198) made magazine loading timed in a raid: an ammo stack dragged onto a magazine loads one round at a time, the player's weapon is holstered while the hands load, other actions are blocked, each round plays the magazine's own round sound, the magazine's tile shows a progress ring with an X that cancels, and the weapon HUD shows the load and a stop key. In the hideout loading stays instant. Point and Shoot's Refill Magazine bypasses all of it: it loads through `RequestInternalReload` on its own 300 ms timer with the SKS insert sound and flashing tiles, and runs while the player keeps shooting and sprinting.

Refill Magazine keeps what it adds over vanilla, the key that works outside the inventory, the automatic magazine pick, the `"best"` and `"worst"` ammo order and the ammo source restriction, and otherwise loads the way vanilla does: vanilla's pace, round sound, weapon holster, hands animation and action blocking, tile progress ring and cancel X, HUD, and instant in the hideout. It runs vanilla's own load operation for the magazine and stack it picked, rather than imitating it.

Whatever interrupts vanilla's load interrupts the refill: aiming (right mouse button), the stop key, the tile's X and any other action vanilla lets break it. An interrupted refill stays stopped. It never starts its next stack after the player broke it off.

The `"mix_even"` and `"mix_ratio"` ammo modes go. Vanilla's operation loads one stack, so a mix would have to replace it on every change of type, which restarts its pace, its ring and its stack's flashing each round.

This is a tweak to the mod's own behavior. The minor version stays.

## Constraints and assumptions

### Game internals

From the UE4SS object dump of 1.4.1.0 and its cooked assets, read 2026-12-16:

- `InventoryComponent` holds one replicated `MagLoadOperation` (`IRRMagLoadOperation`): `Mode` (`EIRRMagLoadMode` None 0, Load 1, Unload 2), `Serial`, `MagUID`, `MagIdentifier`, `AmmoUID`, `RoundsDone`, `RoundsTotal`, `bWaitingForHands`, `MagRoundsAtStart`, `MagCapacity`, `SecondsPerRound`, `RoundStartServerTime`, `EndReason` (`EIRRMagLoadEndReason` None 0, Completed 1, MagFull 2, MagEmpty 3, AmmoGone 4, NoSpace 5, Cancelled 6, MagMoved 7, Replaced 8, OwnerDead 9, Failed 10). It also has `IsMagLoadActive`, `CancelMagLoad`, `TryStartMagUnload(Mag)`, the RPCs `ServerStartMagUnload`, `ServerCancelMagLoad(Serial)` and `ServerMagLoadHandsReady(Serial)`, and the delegates `OnMagLoadStarted`, `OnMagLoadProgress` and `OnMagLoadEnded(Operation, Reason)`. There is no load counterpart of `TryStartMagUnload`.
- `DefaultGame.ini` sets `InventorySettings.MagLoadAbilityClass` to `SGA_MagLoad_C`, a Blueprint subclass of the native `SimpleGameplayAbility_LoadMagazine` with no script of its own: `LoadSecondsPerRound` 0.25, `UnloadSecondsPerRound` 0.2, `bPlayHandsAnimation` true, montages `AM_FP_LoadMag_General` and `AM_TP_LoadMag_General`, `BlockAbilitiesWithTags` running, sprinting, firing, reloading, inspecting, equipment slots and interact. `LoadIntervalScale` 0.75 and `LoadRampRounds` 20 come from the native class.
- The tile's ring and X (`W_ItemAmmuntionLoad_C`, a `MagLoadProgressWidget`) and the weapon HUD's `W_ShowMagLoading_C` read the component's operation natively and have no Blueprint logic.

Seen in game with the `likhos-debug` probe on 1.4.1.0, 2026-12-16, on Bunker and in the hideout:

- A drag of a loose stack onto a magazine is one `InventoryComponent:RequestMoveItem(comp, comp, stack, magazine ItemUID, 0, -1, false, true, nil)`. The same call from Lua starts the same operation for the stack and magazine it names, and so does `TryMoveItem`, which makes it. The operation takes the stack by its UID: `RoundsTotal` is the lesser of the stack's rounds and the magazine's free space, whatever `Count` the passed item carries.
- A raid operation waits about 2.1 s for the hands (`bWaitingForHands`), the weapon holstering, then lands a round every `SecondsPerRound`: 0.25 s, shortening each round to 0.1875 s at round 20. Each round is a one-round `RequestMoveItem` into the magazine and two `RequestUpdateItem`. 30 rounds take about 8.5 s. It ends with `Mode` 0 and `EndReason` Completed when `RoundsTotal` is done, whether that emptied the stack or filled the magazine.
- A new operation started the frame the previous one completed waits for the hands again: the weapon draws and holsters between them. A `RequestMoveItem` while an operation runs replaces it at once with a new `Serial`, no hands wait, the per-round time back at 0.25 s and the tile's ring restarted.
- Right mouse button and the tile's X end the operation with `EndReason` Cancelled. The X calls `MagLoadProgressWidget:HandleStopClicked`, and neither fires a Lua hook on `CancelMagLoad` or `ServerCancelMagLoad`. `CancelMagLoad` called from Lua ends it the same way.
- In the hideout the same `RequestMoveItem`, or `TryMoveItem`, moves the rounds into the magazine within the call and starts no operation. There it honors the passed item's `Count`: a Lua table copy of the stack's `ContainerItem` with `Count` 3 moved 3 rounds of a 60 round stack.
- A running operation flashes its stack's tile in the in-use look. Setting `Pending` on a tile every frame freezes it dimmed instead.
- `MagLoadWidgetBase:ProgressDisplay` (`EIRRMagLoadProgressDisplay` Operation 0, Round 1, MagFill 2) is Operation on the tile rings (`W_ItemAmmuntionLoad_C`, the tile's `MagLoadProgress`) and MagFill on the HUD's `W_ShowMagLoading_C`. A live tile ring set to MagFill follows the magazine's fill across replaced operations.
- The magazine's round sound comes with the operation. `InventoryFunctionLibrary:GetMagRoundSound` gives `sfx_wea_foley_general_fill_mag` for the AK-12 magazine.

### Assumptions


- A co-op client's `TryMoveItem` reaches the server and starts the operation there, as its drag and drop must, and the operation replicates back within the session's short wait. Not testable here. Which of `TryMoveItem` and `RequestMoveItem` is the RPC isn't in the dump, so the refill calls `TryMoveItem`, the entry a client's UI uses either way.

### Ruled out

- `RequestInternalReload` per round on the mod's own timer. It keeps none of vanilla's holster, blocking, ring, X or HUD.
- Any change to vanilla's ability defaults or widgets, such as turning off `bPlayHandsAnimation` or showing magazine fill on the tile ring: it would change vanilla's own drag and drop too.
- Keeping the weapon out across a stack change. A stack's operation ends on its last round, so the next stack's operation holsters again. Starting it early, by replacing the operation one round before the stack runs out, would leave that round behind.
- The mod's own load sound and tile locks. The operation brings vanilla's.
- Mixing ammo types, as covered in Intent.
- Everything ruled out in `mag-refill.md` that this doc doesn't revisit: one magazine per refill, one caliber per magazine, no rounds taken from magazines or weapons, magazines only in the rig and pockets.

## Scope

Owned:

- `likhos-point-and-shoot/Scripts/actions/mag_refill.lua`
- The `mag_refill_*` entries in `likhos-point-and-shoot/Scripts/config.lua`
- The Refill Magazine row's description in `likhos-point-and-shoot/Scripts/keybinds/map.lua`
- The Refill Magazine sections of `likhos-point-and-shoot/README.md` and an entry under `# Unreleased` in `likhos-point-and-shoot/CHANGELOG.md`
- `docs/modding-findings.md`: the timed magazine load findings above that hold beyond this work, against 1.4.1.0
- `likhos-debug/Scripts/probes/magload.lua` and its install line in `likhos-debug/Scripts/main.lua`: recon tooling, gone once its findings are recorded

Context only: `inventory.inventory`, `core.player`, `core.registry`, `main.lua`'s tick loop, `lib.guid`, `lib.util`.

## Solution

### Unchanged

The bind, its press as a toggle and its `reset`, the magazine pick and the source rules stay as `mag_refill.lua` has them: the fullest non-full magazine directly in the rig or pockets that has a source, and loose stacks of its caliber that its storage takes, within the rig and pockets when `restrict_ammo_source` is set.

### Stacks in order

A refill's sources are one list of stacks in use order: types by penetration, highest first for `"best"` and lowest first for `"worst"`, then by tag, and within a type smallest stack first. A stack moved since the refill started, so it now sits in a magazine or outside the allowed containers, is skipped when its turn comes, as now.

### Session

`actions/mag_refill.lua` holds one session: the magazine and its holder and slot, the stacks in order by `ItemUID` with the index of the current one, and the operation it follows, the `Serial` of the operation started for the current stack. It holds no UObject between frames.

The refill makes progress only through vanilla's operation. Every load is a `TryMoveItem` of the current stack into the magazine's storage, the client-side entry that makes the drop's `RequestMoveItem`. The session never moves a round itself and keeps no timer.

### Flow

On press, the session asks for its first stack. Each tick while it runs, it reads the component's `MagLoadOperation`:

1. A load operation names the session's magazine and current stack: it is the session's. The session notes its `Serial` and waits.
2. The session's operation has ended with Completed: if the magazine is full, or no stack is left, the session ends. Otherwise it asks for the next stack. The weapon draws and holsters again, as between two vanilla drags.
3. Anything else ends the session: an operation the session didn't ask for (the player dragged a stack), an end reason other than Completed (Cancelled by aim, the stop key or the X, MagMoved, AmmoGone, OwnerDead and the rest), or the magazine gone or moved.

A request that within a short wait neither starts an operation nor moves any rounds ends the session.

### Hideout

The same call loads at once and starts no operation. The session sees the magazine take the stack's rounds within the request and goes on to the next stack in the same tick, so the refill fills the magazine at once from as many stacks as it needs.

### Ending

The key is a single control. A press while any magazine load or unload runs, the refill's or one the player started by drag and drop or the Unload menu, cancels it through `CancelMagLoad`, ends the session if one runs, and starts nothing. A press with none running ends a session still waiting for its load to show up, or otherwise starts a refill. Reset ends the session without a cancel: the level is going. The session ending on its own never cancels an operation.

### Config

`mag_refill_round_ms` goes: the pace is vanilla's. `mag_refill_ammo` takes `"best"` or `"worst"`, default `"best"`, and its LuaLS annotation and comment list those two. Any other value, a saved `"mix_even"` or `"mix_ratio"` included, falls back to `"best"` as an unknown value does now. `restrict_ammo_source` stays.

### Changelog and README

The changelog entry says the refill now runs on vanilla's timed loading and that the mix modes and `mag_refill_round_ms` are removed. The README describes the refill as it now behaves: weapon holstered, interrupted by what interrupts vanilla's load, instant in the hideout. It leaves out the actions vanilla's load blocks, which the holstered weapon already implies.

### Result

In a raid, a press holsters the weapon and loads the fullest magazine in the rig or pockets with vanilla's hands animation, round sound, pace, ring and X and HUD, from the best or worst ammo first. Each stack loads in one operation, and the weapon draws and holsters between stacks. Aiming, the stop key, the X, a drag of the player's own or a second press stops the refill for good. In the hideout, a press fills the magazine at once.

## Tradeoffs

- Vanilla's operation over imitating it: the refill gets vanilla's pace, sound, animation, blocking, ring, X, HUD and hideout rule with no copy of any of them to keep in step with later patches. The cost is the hands-free running the refill has now: the weapon is holstered and firing and sprinting are blocked while it loads.
- Dropping the mix modes over replacing the operation on every change of type: the refill stays a plain chain of vanilla loads with nothing of vanilla's to override, at the cost of a shipped feature and the current default. Players on `"mix_even"` get `"best"` without a message.
- A stack change costs a draw and holster, about 2 s, as two vanilla drags do. Avoiding it would strand a round per stack.
- Ending on any operation the session didn't ask for: a drag by the player mid-refill takes over, and the refill doesn't resume after it.
