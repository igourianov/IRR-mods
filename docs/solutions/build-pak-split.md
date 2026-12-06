# Build and pak script split

## Intent

`tools/build/build.ps1` mixes Lua mod deployment with most of the pak build: pinned tool downloads, usmap copies for UAssetGUI, the game data cache stamp, the stage folder, repak packing and the install into `~mods`. `tools/pak/pak.ps1` only stages files. The user wants pak-specific logic to live in `pak.ps1`, with `build.ps1` focused on Lua mods and staying the single entry point for building every mod.

## Constraints

- `build.ps1` is the only entry point. `pak.ps1` is called by it and is not run on its own. Ruled out: separate entry points per mod kind, which need either about 55 duplicated lines (config, discovery, version bump) or a shared helper file.
- The version bump stays in `build.ps1` and runs before the pak is packed. `publish.ps1` treats a pak older than any file in the mod folder or `tools\pak\` as stale, so the bumped `mod.txt` must be written before the pak.
- `tools\build\build.config.json` stays where it is and keeps its shape. `gunsmith.ps1` and `clear-keybinds.ps1` read it from there.
- repak and UAssetGUI stay in `tools\repak\` and `tools\UAssetGUI\`, which `gunsmith.ps1` and `clear-keybinds.ps1` read directly. Their hint to run `build.ps1` on a pak mod to fetch the tools stays true.
- The cache, stage and dist locations and their lifetimes are unchanged: `cache\` stamped with the Steam build ID, usmap hash and UAssetGUI hash, `stage\<mod>` kept until that mod's next build, `dist\<pak>`.
- Assumption, unverified: running the pak setup once per pak mod instead of once per run costs nothing noticeable. It is a few file checks, one manifest read and two hashes (the usmap and the 13 MB UAssetGUI.exe), next to the `repak list` of every game pak that staging already runs per mod.

## Scope

Owned:
- `tools/build/build.ps1`
- `tools/pak/pak.ps1`, including its comment header
- the build process as described in `tools/CLAUDE.md`, `.claude/rules/pak-mods.md` and the `tools/` line of the root `CLAUDE.md`

Context only: `tools/publish/publish.ps1`, `tools/gunsmith/gunsmith.ps1`, `tools/clear-keybinds/clear-keybinds.ps1`.

## Solution

### build.ps1

Builds the named mods, or every folder with `mod.txt`. Responsible for:
- reading and checking `build.config.json`: game dir, UE4SS Mods folder,
- discovering and validating mods, including trimming tab-completed paths,
- the version bump. A mod counts as changed when git reports uncommitted changes in its own folder, plus `lib\` for a Lua mod,
- deploying a Lua mod: copying the mod folder to `ue4ss\Mods\<mod>` and `lib\*.lua` into its `Scripts\lib\`, refusing a mod with its own `Scripts\lib\`, removing an older symlinked deploy as a link,
- handing each pak mod to `pak.ps1`.

Its only knowledge of pak mods is reading `pak="<file>"` from `mod.txt`, which decides the bump's sources and the hand-off. It holds no repak, UAssetGUI, usmap, cache or stage logic, and its header describes the Lua deploy and the hand-off only.

It reports one line per mod with its version and where it went, `copied` for a Lua mod and `packed` for a pak mod with the installed pak path, as today.

### pak.ps1

Builds one pak mod from its edit lists and installs it. Called by `build.ps1` with:
- the mod folder,
- the pak file name from `mod.txt`,
- the game dir, the game module and the UE4SS folder that `build.ps1` resolved from `build.config.json`.

It returns the installed pak path.

Responsible for, in order:
1. **Tools.** The pinned repak and UAssetGUI releases (URL and SHA256) and the pak version repak packs with. A tool missing from `tools\<name>` is downloaded, checked against its hash and unpacked there.
2. **Usmap.** The newest usmap in the UE4SS folder, with one copy per processor in UAssetGUI's mappings folder, rewritten only when the usmap changed.
3. **Cache.** The `cache\` stamp from the Steam build ID (from `appmanifest_2116120.acf` two levels above the game dir), the usmap hash and the UAssetGUI hash. A different stamp empties the cache. A new build ID with a usmap older than the update stops the build and keeps the cache.
4. **Stage.** Wipes `stage\<mod>` and stages the edit lists into it: reclass, clone, retarget, stats, supported, loadouts, loot and materials, with the asset cache, as today.
5. **Pack and install.** Packs the stage into `dist\<pak>` with repak and copies it into `Content\Paks\~mods`.

Its header describes the whole pak build, the cache and its stamp, and that `build.ps1` calls it after bumping the version.

### Docs

- `tools/CLAUDE.md` has a `build/build.ps1` section on what the entry point does for both mod kinds, and a `pak/pak.ps1` section on the pak build: called only by `build.ps1`, the tools it downloads, the usmap it needs, the cache and its stamp, and the stage, dist and `~mods` outputs.
- `.claude/rules/pak-mods.md` describes a pak mod's build as `build.ps1` bumping the version and handing the mod to `pak.ps1`, which stages, packs and installs it. It names no individual edit lists and points to `pak.ps1`'s header for them, so a new stage needs no rules change.
- The root `CLAUDE.md` names `pak.ps1` as the downloader of `repak/` and `UAssetGUI/`.

### Flow

`build.ps1` loads the config and picks the mods. For each mod it bumps the version if the mod changed. A Lua mod is then copied into the UE4SS Mods folder. A pak mod goes to `pak.ps1`, which prepares the tools, usmap and cache, stages, packs and installs, then returns the pak path for `build.ps1` to report. What the user sees in the console, in the game folder and in `dist\`, `stage\` and `cache\` is unchanged.

## Tradeoffs

- **Single entry point over separate entry points per kind.** One command builds everything and the bump policy lives in one place. The cost is that `pak.ps1` can't be run on its own and `build.ps1` keeps a few lines that know about pak mods.
- **Per-mod pak setup over once per run.** `pak.ps1` stays one self-contained script per mod, with no state carried between calls. The cost is repeating the tool, usmap and stamp checks for each pak mod in a run.
- **One pak.ps1 file over splitting staging into its own script.** The orchestration is about 90 lines on top of about 720 lines of staging. Keeping it in one file avoids another parameter contract, but the file is longer.
