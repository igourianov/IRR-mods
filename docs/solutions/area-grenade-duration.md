# Smoke and gas grenade duration

## Intent

The RGD smoke and RGR gas grenades' effect is over too soon. Both should last 60 seconds instead of 20, about as long as a real RGD-2 burns. The cloud should still reach full size within seconds of going off, as a real smoke screen does, instead of taking 40% of the longer duration to grow.

## Constraints and assumptions

Recon against game 1.4.0.5: assets read with UAssetGUI (`VER_UE5_6`, usmap), class layout from the UE4SS header dump (2026-11-11), runtime values logged in game on 2026-12-08 by a temporary UE4SS poll of each area effect grenade.

- Both grenades are native `GrenadeActor_AreaEffect` subclasses through `/Game/Blueprints/InventorySystem/Templates/Master/Grenade/BP_MasterExplosive_AreaEffect`: `/Game/Blueprints/InventorySystem/Items/Grenades/RGD_Smoke_Grenade/BP_RGD_Smoke_Grenade_Explosive` (in `pakchunk6`) and `/Game/Blueprints/InventorySystem/Items/Grenades/RGR_Gas_Grenade/BP_RGR_Gas_Grenade_Explosive`. No other grenade derives from that master.
- The effect lasts `AreaEffectDuration` seconds from detonation. `GetItemEffectTime` reads an item stat neither grenade's item definition carries and returns 0, and `GetPostExplodeLifetime` then returns `AreaEffectDuration`. No Blueprint in the chain sets it, so both grenades run on the native default of 20 s. Measured for the smoke grenade, inferred for gas from its assets.
- The cloud's size follows `LifetimeScaleCurve` (`RuntimeFloatCurve`), evaluated at the normalized lifetime, elapsed time over `AreaEffectDuration`. The log showed the normalized lifetime rising 0.05 a second at 20 s. With `bScaleEffectVolumeRadius` the effect volume's radius follows the curve too, up to the 12 m explosion radius.
- Each grenade sets its own curve, overriding the master's. Both have two cubic keys: `(0, 0)` with auto tangents and `(0.4, peak)` with user tangents of about 4.6, which starts slowly and speeds up into the peak. The peak is 1.0 for smoke and 0.6 for gas. Past the last key the value holds until the effect ends at once at 1.0.
- So the build-up time is the peak key's time multiplied by the duration: 8 s in vanilla, 24 s at 60 s with the vanilla curve.
- `DelayedDestroyTime` (5 s) removes the actor after the effect ends.
- A real smoke grenade's screen forms within about 5 to 15 s of ignition (from memory, unsourced).
- The visible particle effect (`ns_SmokeGrenade_New`, `ns_TearGasGrenade`) follows the actor's lifetime rather than a fixed length of its own: in game the smoke stays visible for the whole 60 s.
- Ruled out for now: a fade at the end of the cloud. The cloud ends at once, as in vanilla.

## Scope

Owned:

- `likhos-rebalance/defaults.json`: the duration and curve entries for the smoke and gas grenade Blueprints.
- The defaults stage of `tools/pak/pak.ps1` and its header lines on `defaults.json`.
- The duration lines in `likhos-rebalance/README.md` (Grenades section and the replaced files list) and its `likhos-rebalance/CHANGELOG.md` entry.

Context only: the grenade Blueprints and native classes above.

## Solution

### Rebalance edit list

`likhos-rebalance/defaults.json` sets `AreaEffectDuration` to 60 on the class default objects of `BP_RGD_Smoke_Grenade_Explosive` and `BP_RGR_Gas_Grenade_Explosive`, beside the curve that depends on it. The master's duration stays vanilla.

On `BP_RGD_Smoke_Grenade_Explosive` and `BP_RGR_Gas_Grenade_Explosive`, it compresses `LifetimeScaleCurve` in time so the cloud reaches full size 5 s after it goes off. The peak key moves to the build-up time over the duration, 0.08 of the lifetime (4.8 s), and its tangents scale by the same factor as its time, so the curve keeps its vanilla shape, slow at first and speeding up into the peak. The first key and the peak values stay vanilla, so gas still peaks at 0.6. Any later change to the duration moves the peak key and its tangents with it.

### Defaults stage

A key in `defaults.json` is a dotted path to a number: a float property, or a numeric field of a native struct such as a curve key. If its first segment names a default subobject of the class default object, the path continues on that subobject, otherwise on the class default object itself. The rest of the path walks into struct properties by member name and into arrays by index, so `LifetimeScaleCurve.EditorCurveData.Keys.1.Time` names the peak key's time. A missing top-level property is copied in from the nearest Blueprint parent or created from the usmap, as described in `docs/solutions/grenade-bounce.md`. A path that doesn't resolve inside the property fails the build with the segment it stopped at.

### Rebalance docs

The README's Grenades section states that smoke and gas grenades last 60 seconds instead of 20 and reach full size within about 5 seconds. The replaced files list names the smoke and gas grenade Blueprints. The changelog entry goes under `# Unreleased`.

### Result

A smoke or gas grenade's cloud grows the way it does in vanilla but reaches full size about 5 s after it goes off, holds until 60 s after detonation and ends, for every thrower, the player or NPCs.

## Tradeoffs

- Duration and curve on each grenade over the master: the grenades already override the master's curve, so the curve edit must go on them, adding two replaced assets. The duration sits beside the curve whose key times depend on it, and each grenade can take its own duration. The cost is setting it twice.
- Compressing the vanilla curve over reshaping it: the cloud keeps vanilla's slow-then-fast growth rather than the fast-then-slow growth of a real screen, at the cost of realism in the first seconds. Reshaping would mean new tangents on both keys.
- The curve keys depend on the duration: the build-up time isn't stored anywhere, so changing the duration without the keys changes the build-up.
- A general dotted path in the defaults stage over a curve-specific edit: one rule covers nested structs and arrays anywhere, at the cost of the subobject and property namespaces sharing the first segment. A property named like a subobject can't be reached.

