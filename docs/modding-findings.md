# Modding findings

General findings about modding Incursion Red River that apply beyond one piece of work. Checked on game version 1.4.0.4 (Steam build 26761568), 2026-11-29, unless an entry says otherwise. Verify again after a game patch.

## Pak pipeline

`tools\build\build.ps1` and `tools\pak\pak.ps1` apply all of this. It matters when a new kind of edit is written.

### Paks

- The game loads legacy paks only, with no IoStore. A pak in `Content\Paks\~mods` whose name ends in `_P` overrides whole files from the game's paks. A cooked asset is its `.uasset` plus `.uexp`, so a mod ships both.
- A mod pak matches the game's own paks: repak v0.2.3, format `V11` (`repak info` on a game pak shows it), mount point `../../../`.
- `repak unpack` with a repeated `-i` extracts only the files listed, and without `-i` it extracts everything. One call that lists hundreds of files overruns the Windows command line limit, which PowerShell reports as a `StandardOutputEncoding` error, so calls are batched.
- Source files come from the game's paks only. A deployed mod pak in `~mods` holds files that are already edited.

### UAssetGUI

- Assets are edited as JSON with UAssetGUI v1.1.0: `tojson` and `fromjson` with `VER_UE5_6`. An unedited round trip reproduces the game's bytes, even through PowerShell's `ConvertFrom-Json` and `ConvertTo-Json`. `pak.ps1` checks the round trip for every asset it edits, because a failed one means UAssetGUI can't be trusted with that asset.
- Without a usmap, exports stay raw bytes, and only the name map, import table and export table can be edited. Raw export data refers to names by their name map index, so renaming a name map entry renames every use of it.
- With a usmap, exports parse into properties. The usmap comes from UE4SS's mappings dump and must be regenerated after every game patch. UAssetGUI reads a usmap only from its own mappings folder (`%LOCALAPPDATA%\UAssetGUI\Mappings`), by name. Parsed values hold names as strings, so renaming a name map entry leaves them behind, and each value has to be renamed as well.
- Parallel UAssetGUI instances given the same usmap name often skip it silently. They exit 0 with every export left as `RawExport`, so each instance gets its own copy.
- `fromjson` doesn't add names to the name map. When the JSON uses a name that isn't in the map, it exits 0 and writes no file, so every new name has to be added to the map by hand.
- UAssetGUI is a GUI executable. The call operator doesn't wait for it, so it runs through `Start-Process -PassThru`, and its `ExitCode` reads null unless a handle was taken while it ran.

### Asset structure

- A package holds an object named after itself. A Blueprint package also holds its class `<name>_C` and class default object `Default__<name>_C`. A copy under a new name renames all three, plus the package path.
- Object references are package indexes: `n > 0` is export `n - 1`, `n < 0` is import `-n - 1` and `0` is null.
- A name ending in `_<number>`, where the number has no leading zero, is stored as the base name plus a number, so the name map holds the base: `UISI_Keys_C_0` needs `UISI_Keys_C` in the map. A number with a leading zero stays part of the name, so `SM_gr_keych_02` is stored whole.
- Parsed exports use unversioned properties:
	- Property names are serialized by schema position, while FName values are serialized by name map index.
	- A property flagged `IsZero` is left out of the export, so a value that becomes zero, or stops being zero, flips the flag.
	- A property at its class default is absent from the asset, so editing it means writing it in. UAssetAPI writes properties in schema order, so appending one to an export's data is safe.
	- A struct override replaces the whole inherited struct. Editing one field of an inherited struct copies the template's struct in first.
	- Array elements are named by their index.

### Gameplay tag ini

- `DefaultGameplayTags.ini` lists tags as `+GameplayTagList=(Tag="...",DevComment="")` and redirects as `+GameplayTagRedirects=(OldTagName="...",NewTagName="...")`.
- The engine applies redirects when it loads cooked assets and saves, so every asset and save that names the old tag follows the redirect. The engine rejects a tag that is also a redirect source.

## New assets in a mod pak

- The engine loads a class or asset that exists only in a mod pak, though the game's `AssetRegistry.bin` doesn't list it.
- A new item definition (`IRRItemDefinition`) at a new path in a mod pak loads with every property intact: tag, texts, vendor row, item class and container grids. Loading it isn't enough for the game to use it as an item. See Gameplay tags.

## Gameplay tags

- The game finds an item's definition by its tag, `ItemIdentifier`, through `/Script/Test_C.InventoryFunctionLibrary:GetItemDefinitionFromTag`. It returns nothing for a tag the gameplay tag manager doesn't know, so an item with an unregistered tag isn't usable even though its definition loads.
- How an unregistered item tag shows in the hideout vendor:
	- The item is listed as "Item Name" with no model.
	- Buying it fails with "not enough inventory space", whatever space the player has.
	- The vendor search still finds it by its real name.
	- The `ResetVendor` console command doesn't change any of this.
- A tag ini under `Test_C/Config/Tags/` in a mod pak registers nothing in the packaged game.
- `Test_C/Config/DefaultGameplayTags.ini` in a mod pak replaces the game's whole file. Two paks that each carry it conflict, and the one that loads last decides which tags exist. `likhos-rebalance` ships it.

## Items

- An item definition with no `ItemProperties.DefaultDimensions` override takes 1 × 1. Keys have none. `ID_Key_Intel_Case` overrides it with `X` (-1, 1) and `Y` (-1, 1), which is 2 × 2.
- A container's accepted items are the `SupportedItems` instances of each `ItemContainers` entry (`InventorySpatialContainerSettings`). Each instance is a `UISI_*` class that carries a default tag list, and an instance can override that list.
- Keys sit under `Inventory.Items.Keys`, including the three HAS keycards. Quest items, including `Key Card A` and the `USB Drive`, sit under `Inventory.Items.Quest`, and the USB hacking devices sit under `Inventory.Items.Barter.Electronics`.

## Hideout vendor

- The vendor reads `DT_Vendor_Old` (`/Game/Blueprints/InventorySystem/Vendor/`, `pakchunk6`) through `DA_VendorSettings`. `DefaultGame.ini` names a `DT_Vendor1` that no pak holds.
- A row (`IRRVendorDefaultItem`) is keyed by the name in the item's culture invariant `ItemAppearance.VendorRow` text (`VendorComponent:GetVendorRowFromItemDefinition`). It holds `ItemData.ItemDefinition`, `ItemRarityTag`, stock counts and restock rate, `FactionAvailability` (faction tag, `RequiredLoyaltyLevel`) and `MarketAvailability` (`DefaultMarketPrice`, black market price, sell flags).
- The table has rows that log an `invalid row 'None'` DataTable warning in the vanilla game too.
- A pak mod that adds a vendor item replaces the whole table. It then conflicts with any other mod that replaces it, and it needs a rebuild after every game patch.

## Icons

- The game can render an item's icon at runtime: `/Script/Test_C.ItemSnapActor` captures the item into a render target, sized by `ItemAppearance.SnapSettings.ItemRealWorldSize` and turned by `ItemRotationOffset`. Weapons use it. An item with `bUseDefaultItemIcon` true shows the static `ItemIcon` texture instead.

## Game assets worth reusing

- `/Game/ThirdParty/Keys_And_Keychains/` (`pakchunk17`) holds key meshes `SM_gr_key_01` to `_11`, keychain meshes `SM_gr_keych_01` to `_03` and leather and plastic keychain materials. `BP_Bunker_General_key` uses `SM_gr_keych_01`. Nothing uses `_02` or `_03`.

## IRR Mod Merger

- Nexus mod 160, used by 41 mods on 2026-11-29. It is the community route for mods that add items.
- A mod ships `Test_C/Config/DefaultGameplayTags.json` and `Test_C/Content/Blueprints/InventorySystem/Vendor/DT_Vendor.json` in its pak. The player runs `irr-mod-merger.exe`, which needs .NET 8. It merges every installed mod's files into `pakchunk999-irrmm_P` in the paks folder.
- After a mod is removed and the merger runs again, that mod's items are deleted from the save. A client without the mod can crash on them.
- Not recorded yet: the JSON format, which comes from the files of a mod that uses it, and how the merged pak interacts with a mod that ships the whole `DefaultGameplayTags.ini`.

## UE4SS probes

- A static UFunction is called on its class default object: `StaticFindObject("/Script/Test_C.Default__InventoryFunctionLibrary"):GetItemDefinitionFromTag(tag)`.
- `StaticFindObject("/Script/GameplayTags.Default__BlueprintGameplayTagLibrary"):MatchesTag(tag, tag, false)` is true only for a registered tag. That makes it a check for whether a tag is registered.
- `LoadAsset(path)` loads an asset that isn't loaded yet, a mod pak asset included. `StaticFindObject(path)` only finds one that is already loaded.
