# Food and drink arm stamina buff

## Intent

Food and drink items give an arm stamina buff instead of their vanilla leg (body) stamina buff. While the buff lasts, arm stamina recovers 25% faster and drains 25% slower.

## Constraints and assumptions

Recon against game build 27091646 (Steam build ID), from the cooked assets.

* Every food and drink item definition lives under `/Game/Blueprints/InventorySystem/Items/Provisions/` in `pakchunk6`: 6 under `Drinks/` and 11 under `Food/`.
* 16 of them carry a `U_StaminaBoost_C` stat whose `StatEffect` is an `SGE_Stamina_Influence_C` exported by the item itself. `ID_Canned_PorkPatey` has no stamina stat.
* `SGE_Stamina_Influence_C` holds `Stamina Identifier` (a gameplay tag struct, vanilla `Character.Attributes.Stamina.Body` on every food item) and `Influence` (an `IRRStaminaInfluence`: `Tag` `Character.Attributes.Stamina.Influences.Digesting`, `DrainMultiplier`, `RecoverMultiplier`). Its graph calls `GetFirstPersonStamina` with `Stamina Identifier`, then `AddStaminaInfluence` with `Influence`. `DurationMagnitude` (90 to 180 s per item) and `DigestTime` (10 s) are per item too.
* Vanilla food values range from drain 0.90 / recover 1.10 (soup, misprinted condensed milk) to slight debuffs: beef stew and sardines 1.01 / 0.99, squid 1.02 / 0.98.
* The game's own arm stamina effects use the same path. `SGE_LowReady` and `SGE_Aiming` call `GetFirstPersonStamina` with `Character.Attributes.Stamina.Arm` and `AddStaminaInfluence` with an `IRRStaminaInfluence`. `Character.Attributes.Stamina.Arm` is in the game's `DefaultGameplayTags.ini`.
* An `IRRStaminaInfluence` tagged `Digesting` on the arm stamina component scales arm drain and recovery the way it scales body stamina, and stacks with the arm's own influences (aiming, low ready, holding breath) instead of replacing them. Verified in game: arm stamina lasts noticeably longer while aiming after eating.
* `SGE_Stamina_Influence_C`'s default `StackingBehaviour` is `Replace`. A second effect of the same class doesn't run on its own: its `K2_Replace` merges it into the active one, taking the max of `Value` and `RecoverMultiplier` and the min of `DrainMultiplier`, while the active effect keeps its `Stamina Identifier` and icon. Observed in game: with a food buff active, an adrenaline injection adds nothing to body stamina. So a buff that has to coexist with adrenaline needs its own effect class.
* The stat row in the item description takes its icon from `StatIcon` on `Default__U_StaminaBoost_C` (`StaminaBoost-Icon`), shared with the adrenaline injector. The food items' stat objects don't override it. The row's value comes from `U_StaminaBoost_C`'s `GetStatValueText`, which casts the stat's `StatEffect` to `SGE_Stamina_Influence_C` imported from the vanilla package and formats its recover bonus and duration. An effect of another class leaves the number blank.
* UAssetGUI writes a parsed asset only with the usmap's schema for each export's class, looked up by class name. A food item whose effect class is renamed (e.g. `SGE_Food_Stamina_Influence_C`) isn't written at all, exit code 0. Moving the effect's package and keeping its class name writes fine. Checked on `ID_Water_Bottle`.
* A cloned Blueprint class keeping its name under another package path is a separate class to the engine. The effect system and the item description treat the cloned `SGE_Stamina_Influence_C` and `U_StaminaBoost_C` as separate from the vanilla ones and otherwise like them. Verified in game: food and adrenaline buffs run side by side, and each item's description shows its own stat icon and recover bonus.
* Ruled out: `SGE_Arm_Influence`. It drives `AddArmStaminaEffect` with an `IRRArmStaminaEffect` (`Identifier`, `Multiplier`, `Speed`, `Add`, `Duration`), a different mechanism, and using it would mean swapping each food item's effect object class.
* Ruled out: giving `ID_Canned_PorkPatey` a stamina stat. `Add-Stat` in `pak.ps1` can add only Ergonomics.
* Ruled out: per-item scaling. Every buffing item gets the same +25%, including those that are a slight debuff in vanilla.
* The description's stat name (`StatDisplayName`) is shared with the adrenaline injector and doesn't name arm or leg stamina. Left as is.
* The food effect's `Icon` points at an import of the `StaminaBoost-Icon` texture from package `/Game/Blueprints/InventorySystem/Textures/Stats/Medical_Item/StaminaBoost-Icon`. `/Game/Blueprints/InventorySystem/Textures/Stamina/Strenght-Icon` serves as the arm buff icon in the HUD and the item description, verified in game.
* The mod is TacMed: it already owns the adrenaline stamina edit. A separate pak mod was ruled out.

## Scope

Owned:

* `likhos-tacmed/stats.json`: the food and drink entries.
* `likhos-tacmed/clone.json`: the food effect and stat classes.
* `likhos-tacmed/retarget.json`: the food and drink retargets.
* `tools/pak/pak.ps1`: the stats stage, and its header's description of it. The clone stage's `names` mapping.
* `likhos-tacmed/README.md`, `likhos-tacmed/CHANGELOG.md`, `likhos-tacmed/mod.txt` (minor bump).

Context only: the adrenaline injector's entry in `likhos-tacmed/stats.json` and its `StaminaBoost` edit path, which this work leaves as they are.

## Solution

### Edit list

`likhos-tacmed/stats.json` lists each of the 16 food and drink item definitions that carry `U_StaminaBoost`, each with:

* `StaminaIdentifier`: `Character.Attributes.Stamina.Arm`
* `RecoverMultiplier`: 1.25
* `DrainMultiplier`: 0.75

Duration and digest time stay vanilla per item.

`likhos-tacmed/clone.json` holds two food-only classes, each a copy of the vanilla class under a `Food/` folder beside it, keeping its class name:

* `/Game/Blueprints/SimpleGameplayAbilitySystem/Effects/Food/SGE_Stamina_Influence`, from `SGE_Stamina_Influence`, unchanged. Food buffs merge with each other as in vanilla and run beside adrenaline.
* `/Game/Blueprints/InventorySystem/Objects/Stats/Food/U_StaminaBoost`, from `U_StaminaBoost`, with the `StaminaBoost-Icon` package and texture names replaced by `Strenght-Icon`'s, so its `StatIcon` is the arm icon, and the `SGE_Stamina_Influence` package name replaced by the food effect's, so `GetStatValueText` casts to the food effect class and the description shows the recover bonus.

`likhos-tacmed/retarget.json` lists the same 16 items, each retargeting:

* `SGE_Stamina_Influence` and `U_StaminaBoost` to their food clones.
* `/Game/Blueprints/InventorySystem/Textures/Stats/Medical_Item/StaminaBoost-Icon` to `/Game/Blueprints/InventorySystem/Textures/Stamina/Strenght-Icon`, for the effect's own `Icon`, which overrides the class's.

The clone stage applies a `names` mapping to every name in the copy's name map and import table, import class packages and classes included, so a copy can point its imports at another package. Otherwise the existing clone and retarget support covers both lists: clones are staged before the retargets that point at them, and since every item is also in `stats.json`, the stats stage applies its retargets to the same staged file.

### Stats stage

`pak.ps1`'s stats stage accepts `StaminaIdentifier` beside the float keys. Its value is a gameplay tag, which the stage checks against the game's tag list (`Find-Tag`), writes into the tag name of the `StaminaBoost` effect's `Stamina Identifier`, and adds to the asset's name map. It reaches the effect the same way the stamina multipliers do: `Find-StatEffect 'StaminaBoost'`, with `Get-EffectProperty` copying in the template's property when the effect has none of its own. The float keys keep their float-only check. The log line per edit shows the old and new tag.

### Result

Eating or drinking any of the 16 items applies the vanilla-length Digesting influence to arm stamina at 1.25 recover / 0.75 drain, shown in the HUD with the strength icon, and leaves body stamina alone. Their descriptions show the strength icon on the stamina stat row. The adrenaline injector stays a body stamina buff with its own icons, and applies in full whether or not a food buff is active, and the other way round.

### Docs

The TacMed README's description covers medical items and food and drink. A food and drink section states the arm stamina buff and its values. Its compatibility section lists the replaced food and drink item definitions. The changelog entry goes under `# Unreleased`.

## Tradeoffs

* Retagging the existing effect over switching to `SGE_Arm_Influence`: no new exports or imports per item, and it reuses the influence model arm stamina already runs on. The cost is resting on the assumption above until checked in game.
* A uniform +25% over scaled vanilla values: simple and clearly felt, at the cost of the vanilla differences between items (except duration).
* TacMed now replaces 16 more item definitions, so it conflicts with any other mod that edits food or drink, and its scope widens past medical items.
* The icons go through `retarget.json` and a cloned stat class rather than new property edits in `pak.ps1`. No new code, at the cost of also moving any other use of `StaminaBoost-Icon` in the same item, of which the recon found none.
* Cloned classes that keep their vanilla names over renamed ones: renamed classes can't be written with the usmap. The cost is two classes of the same name in different packages, which anything looking classes up by short name would confuse. The recon found no such lookup.
* The clones copy the vanilla classes as of the build's game version, so a game patch that changes either class needs a rebuild, as with every other asset the pak carries.
