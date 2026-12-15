# Refill Magazine ammo mix

## Intent

When the magazine's caliber has several ammo types available as loose rounds, Refill Magazine can mix them into the magazine instead of loading one type after another. Two new `mag_refill_ammo` modes:

- `"mix_even"`: the types go in at equal shares: 1:1 for two types, 1:1:1 for three, as 7.62x39 has.
- `"mix_ratio"`: the types go in at shares proportional to how many loose rounds of each the sources hold, e.g. 60 FMJ and 30 M855 go in 2:1.

The existing `"best"` and `"worst"` modes keep their behavior.

## Constraints and assumptions

### Game internals

From `docs/modding-findings.md` (Magazines and ammo, 1.4.0.5):

- `RequestInternalReload` loads one round, merging it into the same type's stack in the magazine's storage.
- A magazine's storage can hold several stacks of the same type apart, e.g. 5.45 PS 3, BP 18, PS 9.
- An ammo type is the round's tag, `Inventory.Items.Ammunition.Rounds.<caliber>.<type>`. Penetration is the definition's `U_Penetration_C` stat.

Seen in game on 2026-12-15, in the hideout: a round merges only into the magazine's last stack, and only when that stack is the same type. Otherwise it starts a new stack at the end. An AK-12 magazine loaded by hand with 5.45 BP 3, PS 3, BP 3, then refilled with 3 PS, held `BP 3, PS 3, BP 3, PS 3` in storage order. The refill's PS rounds didn't join the earlier PS stack. Loading types in turn therefore leaves them interleaved in the storage as separate stacks.

Not checked: whether firing order follows the storage's stack order. The mix aims at the storage contents. Which end of the magazine fires first is the game's.

### Ruled out

- Shares cover the rounds a refill loads, not the rounds already in the magazine. A magazine already half full of one type isn't topped up to balance it.
- A refill stopped and started again starts its shares over. The second refill's shares are worked out from the sources as they stand then.
- No setting for which type leads a mix or wins a tie. Either is left to the build.
- Mixing stays within one caliber. A magazine that takes two calibers, e.g. the AR-15's 5.56 and 300 BLK, still fills with the caliber already in it, or the first source's when empty.

## Scope

Owned:

- `likhos-point-and-shoot/Scripts/actions/mag_refill.lua`
- The `mag_refill_ammo` entry in `likhos-point-and-shoot/Scripts/config.lua`
- `likhos-point-and-shoot/CHANGELOG.md` (an entry under `# Unreleased`) and the minor version in `likhos-point-and-shoot/mod.txt`

Context only: `inventory.inventory` (`rig_and_pockets`, `items`, `config_stat`, `item_id`), `core.player`, `core.registry`, `lib.guid`, `lib.util`. How a refill starts, stops, picks its magazine, locks tiles, checks each round and plays the load sound stays as the current module has it.

## Solution

### Config

`mag_refill_ammo` takes `"best"`, `"worst"`, `"mix_even"` or `"mix_ratio"`, default `"mix_even"`. The value stays a plain string the player types, so `config_local.lua` overrides it without referencing anything defined in `config.lua`. Its comment in `config.lua` lists all four in the style of the existing entries, and a LuaLS annotation on the field types it as the union of the four string literals, so an editor completes the values and flags a typo. The annotation has no runtime effect.

### Mode table

`mag_refill.lua` holds a table of modes keyed by those strings. Each entry carries what its mode decides: the penetration order of the types for `"best"` and `"worst"`, and the target weight rule for `"mix_even"` and `"mix_ratio"`. A refill resolves its mode from `config.mag_refill_ammo` once, when it starts, and falls back to the `"best"` entry for any other value. No other code in the module compares the config string.

### Sources grouped by type

The magazine's sources are a list of ammo types in order, each holding its own stacks in use order. For `"best"` and `"worst"`, types are ordered by penetration, highest or lowest first, then by tag. Mix modes don't depend on the order. Within a type, stacks go smallest first, as now. Which stacks qualify is unchanged: loose, of the magazine's caliber, taken by its storage, within the rig and pockets when `restrict_ammo_source` is set.

Each type in the session carries:

- its stacks, the index of its current stack and that stack's holder and slot when taken, so a move ends the refill as for a single source now
- its target weight: 1 in `"mix_even"`, its loose rounds summed over its stacks at start in `"mix_ratio"`
- the rounds this refill has loaded from it

A type whose stacks are all used up drops out. Advancing past an emptied stack skips stacks no longer valid, per type, as the single list does now.

### Which type a round takes

- `"best"` and `"worst"`: the first type in order with stacks left. This is the current behavior.
- Mix modes: the type furthest below its target share of the rounds loaded so far, among types with stacks left. Shares renormalise over the remaining types when one drops out, so the magazine keeps filling until it is full or every type is used up.

### Tile locks

The magazine and the current stack of every type the refill draws from are locked while it runs and released when it stops. In `"best"` and `"worst"` that is the one type in use, as before. In the mix modes it is every type with stacks left. A type's emptied stack is released and its next one locked, as now.

### Result

With 60 FMJ and 30 M855 loose in the rig and an empty 30 round PMAG, `"mix_even"` loads M855 and FMJ in turn, 15 each. `"mix_ratio"` loads them interleaved 1:2, ending at 10 M855 and 20 FMJ. With three types of 7.62x39 in the rig, `"mix_even"` loads them in rotation, a third each. A caliber with only one type, or only one type present in the sources, loads the same way in every mode.

## Tradeoffs

- One session shape for all four modes. `"best"` and `"worst"` run through the per-type list too, so the old flat stack list goes. The single-type modes pay a little bookkeeping they don't need, in return for one advance, lock and stop path.
- Locking every type's current stack for the whole refill keeps the locks still while rounds alternate. The cost is that the player can't move any of those stacks during a mixed refill, where a single-type refill locks one.
- The config value is a string rather than a constant from an enum table. Constants would read worse for players and would need a module shared by `config.lua` and `config_local.lua`. The LuaLS annotation gives editor checking only, so a typo in game still falls back to `"best"` silently.
- Shares from loose rounds at start rather than recomputed each round keep `"mix_ratio"` at the ratio the player saw when pressing the key. A stack the player adds mid refill doesn't shift it.
