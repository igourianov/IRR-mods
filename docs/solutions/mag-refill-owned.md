# Refill Magazine runs its own load operation

## Intent

The user wants Point and Shoot's Refill Magazine to work the same way in a raid and in the hideout, and to control every round itself, so that the ammo modes `mix_even` and `mix_ratio` come back.

- In the hideout the refill finishes at once with no sign that anything happened. There it should look like a raid refill: the weapon holsters, the ring fills, the round sound plays and aiming interrupts it.
- In a raid the weapon holsters once for the whole refill, whatever the number of stacks and types.
- `config.mag_refill_ammo` takes `"best"`, `"worst"`, `"mix_even"` and `"mix_ratio"` again, with `"mix_even"` as the default.

## Constraints and assumptions

Game internals, from `docs/modding-findings.md` (Items, Timed magazine loading, game 1.4.1.0):

- The component's own ability (`InventoryComponent.MagLoadAbility`) supplies the hands: holster, montage, blocking of firing, sprinting and reloading, and the stop ability that aiming and right mouse button trigger. Nothing outside a load operation starts it in a usable state. `TryStartAbilityByClass` fails, and a forced start of a new instance holsters nothing.
- Lua runs a load operation of its own in solo play, in a raid and in the hideout:
	- **Start:** write every field of `comp.MagLoadOperation`, then call `OnRep_MagLoadOperation` with the previous operation. The weapon holsters, the progress widget shows, and the game clears `bWaitingForHands` itself about 2.1 s later.
	- **No rounds from the component:** the component lands rounds on a native timer it sets from `SecondsPerRound`. It ends a faked operation with MagMoved as soon as a round is due. A `SecondsPerRound` no round ever reaches keeps it out of the way, and a later write doesn't move its timer.
	- **Rounds:** each round goes in through `RequestInternalReload`, followed by a `RoundsDone` write and the OnRep. The ring fills and vanilla plays the round sound.
	- **End:** `Mode` None with `EndReason` Completed plus the OnRep ends the load cleanly. `CancelMagLoad`, aiming and right mouse button end it with Cancelled. The weapon draws again either way.
- The source stack's tile doesn't flash for a faked operation. `ItemWidget:HandlePickupStateUpdated` with `Pending`, set once per tile, flashes it. Set every frame, it freezes the tile dimmed.
- A partial move destroys ammo, so no round goes in by moving a copy of a stack with a lower `Count`.
- Vanilla's load pace: `LoadSecondsPerRound` 0.25 s, shortened linearly to `LoadIntervalScale` 0.75 of that at round `LoadRampRounds` 20 (0.1875 s). These are values on `SimpleGameplayAbility_LoadMagazine`.
- Rounds merge only into the magazine's last stack when it is the same type, so a mix keeps its load order in the magazine.

Assumptions, unverified:

- A co-op client runs the faked operation the same way. Its writes reach only its own copy, the server's copy stays None and doesn't overwrite it, and blocking happens on the client's own ability component. The hands-ready call goes to a server that has no such operation, so `bWaitingForHands` may never clear on a client. This is tested after the build.

Ruled out:

- Starting the load through a drag-style `TryMoveItem` and steering it, as on branch `mag-refill-steered`. The hideout has no timed load to steer, and the raid would need its own path.
- Forcing the hideout into a timed load through the move itself. The decision is native and also covers unload.
- Starting `SGA_MagLoad_C` by class or as a new instance, without the component's operation.
- Letting the component land the rounds. It ends a faked operation with MagMoved.
- The mod's own sound, ring or holster.
- A minor version bump. This tweaks the mod's own behavior, and the mix modes were in the last release.

## Scope

Owned:

- `likhos-point-and-shoot/Scripts/actions/mag_refill.lua`
- `mag_refill_ammo` in `likhos-point-and-shoot/Scripts/config.lua`
- The Refill Magazine line in `likhos-point-and-shoot/README.md`
- The Refill Magazine entries under `# Unreleased` in `likhos-point-and-shoot/CHANGELOG.md`
- The temporary probe `likhos-debug/Scripts/probes/magability.lua` and its install line in `likhos-debug/Scripts/main.lua`. They go once the build confirms the behavior.

Context only:

- `main.lua` calls `mag_refill.install()` and runs `mag_refill.tick()` every frame.
- `core.registry`, `core.player`, `inventory.inventory`, `lib.guid` and `lib.util`.

## Solution

### `actions/mag_refill.lua`

The module keeps its current shape:
- `install()` defines the `LikhosMagRefill` action.
- `tick()` follows the session from `main.lua`'s frame loop.
- The session holds item UIDs and no UObject across frames, and re-reads the inventory when it acts.

**Picking.**
- The magazine is the fullest one directly in the rig or pockets that isn't full and has ammo for it, as now.
- The sources are loose stacks that the magazine takes, of its caliber, from the whole inventory or only the rig and pockets when `config.restrict_ammo_source` is set. They are grouped into ammo types.
- `best`, `mix_even` and `mix_ratio` order the types highest penetration first, and `worst` lowest first. Within a type, the smallest stack goes first.

**Per-round pick.** Every round comes from the current stack of a chosen type.
- Each type has a weight: 0 for `best` and `worst`, 1 for `mix_even`, and its loose rounds at the start for `mix_ratio`.
- The next round goes to the type furthest below its weighted share of the rounds loaded so far from types that still have stacks. A tie goes to the first type in order.
- With weight 0 every type ties, so `best` and `worst` use up the types in order.
- Before each pick, stacks that are gone, empty or no longer a valid loose source are skipped.

**Start.** The refill writes a Load operation:
- a new `Serial`
- the magazine's UID and identifier
- the first pick's stack as `AmmoUID`
- `RoundsTotal`: the lesser of the magazine's free space and the loose rounds picked
- `RoundsDone` 0, `MagRoundsAtStart` and `MagCapacity`
- `bWaitingForHands` set
- a `SecondsPerRound` no round ever reaches
- the server time as `RoundStartServerTime`
- `Mode` Load last

It then calls the OnRep with the previous operation. A press while any load or unload runs, the refill's own included, cancels it instead of starting anything.

**Rounds.** Once `bWaitingForHands` clears, a round lands at vanilla's pace and ramp, counted from the refill's first round. Each round:
1. Re-checks that the magazine still sits where the refill started and isn't full.
2. Picks the type and stack.
3. Loads one round with `RequestInternalReload`.
4. Checks that the magazine's fill rose.
5. Counts the round to its type.
6. Writes `RoundsDone` and `AmmoUID` and calls the OnRep.

**Stack tiles.** Every active stack's tile flashes. That is the current stack of every type that still has rounds to give: all of them in a mix mode, and only the next pick's stack in `best` and `worst`. A tile is set to `Pending` when its stack becomes active and to `None` when its stack stops being active or the refill ends. The tiles are synced at the start and after every round. A tile built in between, for example by opening the inventory during the hands wait, starts flashing at the next round.

**Ending.**
- **Full or out of ammo:** the refill writes `Mode` None with `EndReason` Completed and calls the OnRep.
- **Magazine gone or moved, a round that doesn't land, or an error while following:** the refill ends its own load with `CancelMagLoad`, so the weapon never stays holstered behind a stopped refill.
- **Load ended or replaced by something else:** if the operation's `Serial` changes or its `Mode` leaves Load for any other reason (aiming, right mouse button, the tile's X, the press, a vanilla load or unload), the refill ends without touching the operation.
- Every ending releases the tiles.

**Co-op.** The press handler and the follow step carry a `TODO` for the deferred co-op client test. It covers the hands wait that may never clear, and a fallback for a client if the faked operation doesn't hold there.

### `config.lua`

`mag_refill_ammo` lists the four values with a line each. It is annotated `"best"|"worst"|"mix_even"|"mix_ratio"` and set to `"mix_even"`. An unknown value falls back to `"best"`.

### README and changelog

- **README:** the Refill Magazine line says it loads the fullest magazine in the rig or pockets from loose ammo in the rig or pockets, the shipped `restrict_ammo_source` default, mixing types or best first as set in `config.lua`. The weapon holsters and the rounds go in one by one, in a raid and in the hideout. Aiming or the stop key interrupts it, and pressing again stops it.
- **Changelog:** the `# Unreleased` entries describe the change against 3.0.442. Refill Magazine runs the game's timed magazine loading (game 1.4.1.0) as one load across all its ammo stacks and types, in a raid and in the hideout: weapon holstered once, vanilla pace, sound, progress ring and stop key, interrupted by aiming, and the stacks it draws from flash. A second entry records that the `mag_refill_round_ms` setting is gone.

### Result

- Pressing the Refill Magazine key holsters the weapon in a raid or in the hideout.
- About 2 s later the rounds go in one by one at vanilla pace, with vanilla's sound and the ring filling. In a mix mode they alternate types.
- The stacks in use flash. The weapon draws again once the magazine is full or the ammo runs out.
- Aiming, the stop key, the tile's X or a second press ends the refill early. The rounds already loaded stay.

## Tradeoffs

- **A faked operation over a vanilla-started one.** It gives one path for the raid and the hideout, full control of the stacks and a single holster. The cost is that the refill depends on undocumented behavior: the component's timer and the hands handshake. A game patch that checks the operation more strictly would break it with nothing to fall back to, and co-op is unverified.
- **Rounds through `RequestInternalReload`** instead of the component's own per-round move. The refill sets the pace itself from vanilla's values, so a game change to the pace isn't picked up.
- **One per-round pick for all modes** instead of a separate stack list for `best` and `worst`. The weight-0 tie keeps `best` and `worst` exact.
