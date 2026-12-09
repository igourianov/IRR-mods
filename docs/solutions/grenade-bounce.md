# Grenade bounce

## Intent

Thrown grenades bounce like tennis balls off walls, hard floors and even dirt. A grenade is a small, dense metal object: it should hit, drop and barely bounce. Once down it may skid or roll on further than vanilla, with a steady slowdown rather than a long frictionless glide.

## Constraints and assumptions

Recon against game 1.4.0.5: assets unpacked from `pakchunk0-Windows.pak` and `pakchunk6-Windows.pak` and read with UAssetGUI (`VER_UE5_6`, usmap), class layout from the UE4SS header dump (2026-11-11), property names confirmed in the 1.4.0.5 `UE4SS_ObjectDump.txt`, and runtime values logged in game on 2026-12-08 by a temporary UE4SS hook on `GrenadeActor:OnProjectileBounce`.

- A thrown grenade is a native `/Script/Test_C.GrenadeActor` subclass. Its flight is a `ProjectileMovementComponent` (`ProjectileMovement`), not a physics body. Projectile movement bounces with its own `Bounciness` and `Friction` and ignores the surface's physical material, so a bounce is the same on dirt as on concrete.
- `GrenadeActor` carries the flight values as its own float properties (`BaseBounciness`, `BaseFriction`, `RestSpeedThreshold`, `MassKg`, `ReferenceMassKg`, `ThrowSpeedMassInfluence`, `GravityMassInfluence`) and applies them to `ProjectileMovement` through `GetFlightBounciness`, `GetFlightFriction` and `GetFlightRestSpeed`. Every grenade has `MassKg` equal to `ReferenceMassKg` (0.4), so `GetMassScale` is 1 and the base values reach `ProjectileMovement` unscaled: `Bounciness` 0.4, `Friction` 0.35, `BounceVelocityStopSimulatingThreshold` 25 cm/s.
- `MassKg` also drives throw speed and gravity, so it is not the lever for bounce and stays vanilla.
- The vanilla feel has two causes, both visible in the bounce log:
	- Bounce height: with `Bounciness` 0.4, an M67 hitting at 2032 cm/s leaves at 878 cm/s and takes about seven visible bounces to settle.
	- Skid: once it settles, the M67 slides on for about 1.2 s with each contact losing almost no speed. While sliding, projectile movement scales `Friction` by how steeply the contact meets the surface, with `MinFrictionFraction` as the floor. That floor is 0 on every grenade (`bBounceAngleAffectsFriction` is false), so a flat slide gets next to no friction whatever `Friction` is.
- The six thrown grenade classes derive from three Blueprint masters under `/Game/Blueprints/InventorySystem/Templates/Master/Grenade/`:
	- `BP_MasterExplosive_InstantDamage` (native parent `GrenadeActor_Explosive`): `BP_M67_Explosive`, `BP_RGO_Grenade_Explosive`, `BP_F-1_Hand_Grenade_Explosive`.
	- `BP_MasterExplosive_AreaEffect` (`GrenadeActor_AreaEffect`): `BP_RGR_Gas_Grenade_Explosive`, `BP_RGD_Smoke_Grenade_Explosive` (in `pakchunk6`).
	- `BP_MasterExplosive_Flash_Bang` (`GrenadeActor_Flashbang`): `Zarya_Flash_Grenade_Explosive`.
- No Blueprint in that chain sets any of the flight properties, and each one's `ProjectileMovement` export sets only the bounce and stop delegates. All values above are native constructor defaults that no asset stores.
- A Blueprint child's class default object and its default subobjects start from the parent's, so a value set on a master's class default object or on its `ProjectileMovement` reaches every grenade under it that doesn't set its own.
- The game doesn't overwrite `MinFrictionFraction` at throw the way it applies `Bounciness` and `Friction`: a value on the `ProjectileMovement` template survives into flight, confirmed in game.
- Assumption, unverified: `MakePredictionConfig` reads the same flight values, so the AI's grenade danger prediction follows the new bounce without its own edit.
- Ruled out: surface-dependent bounce (soft ground absorbing more than concrete). It would need a UE4SS hook on every bounce to rescale velocity by the hit's physical material, which makes a pak-only mod depend on UE4SS and runs only on the host in co-op.
- Ruled out: stopping the skid by raising `RestSpeedThreshold`. The grenade would glide unslowed and then halt at once.

## Scope

Owned:

- `likhos-rebalance/defaults.json`: the bounce and friction entries for the three grenade masters.
- The defaults stage of `tools/pak/pak.ps1` and its header lines on `defaults.json`.
- `likhos-rebalance/README.md` (Grenades section and the replaced files list) and `likhos-rebalance/CHANGELOG.md`.

Context only: the grenade Blueprints and native classes above, the other stages of `pak.ps1`, `build.ps1`.

## Solution

### Rebalance edit list

`likhos-rebalance/defaults.json` gives the three grenade masters the same three values:

- `BaseBounciness` on the class default object, lowered so a bounce keeps a small fraction of the impact speed.
- `BaseFriction` on the class default object, lowered below vanilla so an impact keeps more of the speed along the surface and the grenade skids or rolls on instead of stopping dead.
- `MinFrictionFraction` on the `ProjectileMovement` subobject, above 0 so a sliding grenade loses speed steadily instead of gliding.

`RestSpeedThreshold` and the mass fields stay vanilla.

The values are tuned in game. The target: a grenade thrown against a wall or onto any floor rebounds no more than a few centimetres, then skids or rolls on, slowing steadily until it comes to rest. Every grenade type behaves the same.

### Defaults stage

The defaults stage sets listed float properties on a Blueprint's class default object or on one of its default subobject exports. A key of `<export>.<property>` in `defaults.json`, e.g. `ProjectileMovement.MinFrictionFraction`, addresses the export of that name under the class default object. A plain property name addresses the class default object itself, as before.

A property the target doesn't carry is copied in from the same target in the nearest Blueprint parent that sets it. When no Blueprint parent sets it, because only native code does, the stage creates it as a new float property. UAssetGUI writes unversioned properties by the usmap's schema, not the name map, so a new property needs no name map entry, and the schema is what confirms its name: for a name the schema lacks UAssetGUI writes nothing, and the stage fails on the missing asset.

### Rebalance docs

The README's Grenades section states that grenades bounce much less and slide a bit further. The replaced files list names the three grenade masters, so mods that edit them show up as conflicts. The changelog entry goes under `# Unreleased`. This is a new feature of the mod, so `mod.txt` minor goes up by one.

### Result

With likhos-rebalance installed, every grenade, thrown by the player or by NPCs, hits and drops with barely a bounce, then slides or rolls on and slows to a stop. The coop pak carries the same change, since it leaves out only the tag file. In co-op the host's grenades move under the host's values and clients see the replicated result.

## Tradeoffs

- Editing the three masters instead of the six leaf grenades: three assets replaced instead of six, and a new grenade added under a master picks the change up. The cost is a conflict with any mod that edits a master, which the README lists.
- One bounce for every surface over a surface-aware hook: no UE4SS dependency and nothing running per bounce, at the cost of concrete and dirt behaving alike, as they do in vanilla.
- `MinFrictionFraction` on the component over a higher rest threshold: a natural slowdown instead of a sudden halt, at the cost of the defaults stage learning to address subobject exports.
- Extending the defaults stage to native-only properties over a one-off asset edit: each edit stays a line in `defaults.json` and survives game patches through the normal rebuild, at the cost of trusting the usmap schema for the property's existence and type instead of a Blueprint value already in the game data.
