# Repo tools

## build/build.ps1

- Needs `tools\build\build.config.json` (gitignored, copy of `tools\build\build.config.example.json`) holding the game dir.
- Bumps the patch number in `mod.txt` when the mod folder has uncommitted changes. For a Lua mod, a change in `lib\` also counts. A pak mod counts only its own folder, so a `tools\pak\` change bumps no mod. The bumped `mod.txt` keeps the folder dirty, so every build bumps again until committed.
- Lua mod: copies the mod folder to `ue4ss\Mods\<mod>` and `lib\*.lua` into its `Scripts\lib\`. Fails if the mod has its own `Scripts\lib\`.
- Pak mod (`pak=` in `mod.txt`): hands the mod to `pak\pak.ps1` after the version bump.
- `-Coop` installs a pak mod's coop pak instead of its standard pak, for a mod that has one.

## pak/pak.ps1

Called only by `build.ps1`, once per pak mod. It builds and installs that mod.

- Downloads the pinned repak and UAssetGUI into `tools\repak\` and `tools\UAssetGUI\` on first use.
- Needs the usmap in the UE4SS folder, generated in game with the UE4SS mappings dump key after every game patch. Copies it into UAssetGUI's mappings folder, one copy per processor.
- Caches the game data it reads in `cache\`, stamped with the Steam build ID, the usmap and UAssetGUI. A different stamp empties the cache. After a game update the build stops until the usmap is regenerated.
- Stages the files from the mod's edit lists into `stage\<mod>`, kept until that mod's next build. Packs them into `dist\<pak>` and copies that into `Content\Paks\~mods`.
- A mod whose build stages a tag file (`reclass.json`) or container items (`containers.json`) also gets a coop pak in `dist\coop\<pak>`, packed from the same stage without them. The game matches players in public co-op by a hash of the gameplay tag list, so only a pak that registers no tags can join or host public games with players who don't run the mod. A mod with container items registers a marker tag, `Mod.<mod folder>`, so the game refuses players who don't have them. Installed instead of the standard pak with `build.ps1 -Coop`.

## publish/publish.ps1

- Leaves `config_local.lua` out of the zip.
- Mod name is required unless `tools\publish\publish.config.json` lists only one mod.
- Needs `tools\publish\publish.config.json` (`mod_id`, `file_id` per mod) and the API key in `tools\publish\nexus-api.key` (gitignored) or `-ApiKey`.
- A pak mod's entry may hold `coop_file_id`, a second file on the same mod page. The publish then also uploads the coop pak from `dist\coop\` as `dist\<mod>-coop.zip` to that file under the same version, after the standard file. The primary mod manager download is chosen once on the mod page. The script doesn't send it, so each new version keeps the setting of the one it replaces.
- Sends each new file version a description: `description` or `coop_description` from the mod's entry, else the live version's. Nexus keeps a description per version and has no endpoint to edit one after upload.
- Skips a file whose live Nexus version equals the published one, so a rerun after a failed upload publishes only the file still behind. Refuses when every file is skipped or any live version is newer, unless `-Force`.
- Posts the `CHANGELOG.md` sections newer than the standard file's live version, up to the published one, as the Nexus changelog, once, with the standard file. Every heading must be a bare version (`# 1.2.38`).
- Other switches: `-Category main|optional|miscellaneous`, `-NoArchive` (keep the previous file version unarchived), `-NoBumpModVersion` (do not update the mod page version).

### Wiring in a new Nexus mod

When the user gives a Nexus mod page URL for a mod that is not in `publish.config.json`, do the steps below without asking the user to look anything up. The user's only part is creating the page and its placeholder first file, which `publish.ps1` needs because it publishes only as a new version of an existing mod file. If the page has no file yet, say so and stop.

1. Read the API key from `nexus-api.key` and send it as an `apikey` header. Use the v3 API, because v1 returns 403 while the page is `not_published` and its ids are not the ones the config holds.
2. `GET https://api.nexusmods.com/v3/games/incursionredriver/mods/<mod_id>` returns the v3 mod `id`.
3. `GET https://api.nexusmods.com/v3/mods/<v3 mod id>/files` returns `mod_files[].id`. That is `file_id`.
4. Add `"<mod folder>": { "mod_id": <page id>, "file_id": <id from step 3> }` to `tools\publish\publish.config.json`.
5. Publish only when asked to. Run `build.ps1 <mod>`, then `publish.ps1 <mod> -DryRun`, then `publish.ps1 <mod>`. The `CHANGELOG.md` heading must equal the `mod.txt` version.
6. After the first upload, check `status` in the v3 mod response. Report it to the user instead of assuming the page went public.

A coop file for a mod already in `publish.config.json` is wired the same way: the user uploads a placeholder file on the mod's page, steps 2 and 3 list the page's files, and the new file's id goes into the entry as `coop_file_id`.

## gunsmith/gunsmith.ps1

Layout and recon: `docs/solutions/gunsmith.md`.

```powershell
.\tools\gunsmith\gunsmith.ps1                        # every weapon with likhos-rebalance's edits
.\tools\gunsmith\gunsmith.ps1 -Class Rifle, Smg      # by weapon class, after reclass.json
.\tools\gunsmith\gunsmith.ps1 '*AK*' -Detail         # the parts of each build
.\tools\gunsmith\gunsmith.ps1 -Unique ''             # lift gunsmith.json's one-per-build caps
.\tools\gunsmith\gunsmith.ps1 'AK-74M' -Trace '*Foregrip*'   # every slot path to matching parts
.\tools\gunsmith\gunsmith.ps1 -Vanilla               # the game's own values
```

- Extracts the item definitions and slot classes from the game paks into `tools\gunsmith\cache` (gitignored) on first run, and again when a game pak or the usmap changes or with `-Refresh`. That takes about 2 minutes; later runs take seconds.
- Needs repak and UAssetGUI in `tools\` (fetched by the first pak build) and the usmap in the UE4SS folder.
- `gunsmith.json` lists categories left out of the search, required slots, categories capped at one per build and game bugs to ignore.
- Recoil is the stat sum. For full auto weapons it also shows recoil per second, stat × RPM / 700. `!` marks a build whose parts list each other as conflicting.

## clear-keybinds/clear-keybinds.ps1

Layout and recon: `docs/solutions/clear-keybinds.md`.

```powershell
.\tools\clear-keybinds\clear-keybinds.ps1                        # list saved mappings, mark unused Likhos* ones, then the game defaults not overridden
.\tools\clear-keybinds\clear-keybinds.ps1 -Unused                # remove Likhos* mappings no .lua under likhos-*\Scripts mentions
.\tools\clear-keybinds\clear-keybinds.ps1 -Reset LikhosQuickUse  # delete saved mappings by name, restoring defaults, wildcards allowed
.\tools\clear-keybinds\clear-keybinds.ps1 -Unbind IA_ToggleAttachmentMenu   # save the key None for a saved or default mapping
```

- Default keys come from the game paks (`IM_PlayerEnhancedInputMapping`), cached in `tools\clear-keybinds\cache` (gitignored) and re-read when a game pak or the usmap changes. Needs repak, UAssetGUI and the usmap, else only saved mappings are listed.
