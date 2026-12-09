# Hide Sell from the context menu

## Intent

In the hideout, an item's context menu offers Sell right beside Repair, and a slip picks Sell by accident. Point and Shoot already sells on Shift+Click, so the menu entry adds little. A config option takes Sell out of the context menu, on its own regardless of quick sell. With quick sell on, Shift+Click keeps selling.

## Constraints and assumptions

- `U_Sell_C` (`/Game/Blueprints/InventorySystem/Objects/ItemContexts/U_Sell.U_Sell_C`) overrides `ShouldAddToContextList(Owner, ItemRef, Item)` in its Blueprint. Source: `CXXHeaderDump/U_Sell.hpp`, dump of 2026-11-12.
- Quick sell (`inventory/quick_sell.lua`) decides whether Shift+Click sells by calling that same `ShouldAddToContextList` and `IsValidContext` on vanilla's Sell instance. The in-raid fall-through to vanilla's drop rests on that check, so quick sell keeps calling it rather than skipping it.
- A hook on a Blueprint function runs after its body. A callback's return value overrides the function's return value, per `ue4ss/Docs/lua-api/global-functions/registerhook.md`.
- The override takes effect on this Blueprint function: with the hook returning `false`, Sell is gone from the hideout menu (seen in game 2026-12-08).
- **Unverified:** the hook also fires when quick sell calls `ShouldAddToContextList` from Lua. The design holds either way: quick sell's own check is let through explicitly.
- `lib/hook.lua`'s `group.guard` drops a callback's return value on purpose, so a hook that overrides a return value needs a path that passes it through.
- Ruled out: removing `U_Sell_C_0` from `DA_InventoryUISettings.ItemDefaultContexts`. Quick sell finds that instance with `FindFirstOf`, and once out of the data asset's array nothing guarantees it stays alive.
- The option does not depend on quick sell (user, 2026-12-08). With quick sell off and the option on, the inventory offers no way to sell, and that is the player's choice.

## Scope

Owned:
- `likhos-point-and-shoot/Scripts/inventory/quick_sell.lua`
- `likhos-point-and-shoot/Scripts/config.lua`, the new option
- `likhos-point-and-shoot/Scripts/config_local.lua`, renamed to the option's name where it sets it
- `likhos-point-and-shoot/Scripts/main.lua`, only where it installs quick sell and the hide
- `lib/hook.lua`, the return value path
- `likhos-point-and-shoot/README.md`, the Inventory section
- `likhos-point-and-shoot/CHANGELOG.md` and `mod.txt`, as a new feature

Context only: vanilla's `U_Sell_C`, the context menu widget that calls it.

## Solution

### Config

`hide_sell_menu`, a true/false flag placed right after `quick_sell` in `config.lua`: Sell leaves the item context menu. It acts whether `quick_sell` is on or off. Shipped default `false`, so the menu stays vanilla until a player opts in.

### `lib/hook.lua`

A hook group can install a hook whose callback's return value reaches UE4SS and overrides the hooked function's return value. The callback stays guarded: a failure logs once per group and returns nothing, which leaves vanilla's value in place. Plain `install` keeps discarding return values.

### `inventory/quick_sell.lua`

Owns both Shift+Click selling and hiding Sell, since the hide has to know when the call is quick sell's own.

- Two independent entry points: one installs Shift+Click selling, the other hides Sell. Either runs without the other.
- The hide hooks `U_Sell_C:ShouldAddToContextList` through the return value path, waiting for the class to load as other Blueprint hooks do.
- The hook returns `false`, unless quick sell's own check is in progress, in which case it returns nothing and vanilla's answer stands. Quick sell marks its own `ShouldAddToContextList` call for the length of that call only.
- Shift+Click behaves as before: it sells exactly the items vanilla's Sell context accepts, in raid it falls through to vanilla's drop.

### `main.lua`

Installs Shift+Click selling when `config.quick_sell` is on, and the hide when `config.hide_sell_menu` is on.

### Result

With `hide_sell_menu` on, an item's context menu in the hideout has no Sell entry. With quick sell also on, Shift+Click on the item still sells it. With `hide_sell_menu = false` the menu is vanilla. A failing hook logs once and leaves Sell in the menu.

### README and changelog

The Inventory section of `README.md` has its own line for hiding Sell from the context menu, naming the option. `CHANGELOG.md` gets the entry under `# Unreleased`, and `mod.txt`'s minor version goes up by one.

## Tradeoffs

- **Override `ShouldAddToContextList` over editing the menu after it is built.** One hook on a known function, no dependency on the menu widget's internals. Costs a flag inside quick sell so its own check is not hidden from itself.
- **The hide lives in quick sell's module, not its own.** Quick sell's check has to get past the hide, so one module keeps that flag private. Costs a module named for quick sell that also runs with quick sell off.
