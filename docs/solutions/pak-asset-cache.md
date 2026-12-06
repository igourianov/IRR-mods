# Pak asset cache

## Intent

A pak build is faster and does less disk work. The game data a pak build reads changes only when the game updates, so it is prepared once per game build and reused by every pak build after it, instead of being extracted and converted on every build.

## Constraints and assumptions

- The game build is the Steam build ID: `buildid` in `appmanifest_2116120.acf`, which sits in the Steam library's `steamapps` folder two levels above the game dir from `build.config.json`. The same file's `LastUpdated` is the Unix time of the last update.
- The usmap must be regenerated in game after every game update. UE4SS names it after the engine build (`Test_C-5.6.1-0+UE5-4fb9b615.usmap`), not the game build, so its name doesn't change when it is regenerated. Only its content does.
- What UAssetGUI produces depends on the game assets, the usmap and the UAssetGUI exe. All three are in the cache stamp. A change to how `pak.ps1` calls `tojson` (the engine version argument) is not: clear the cache by hand after one.
- The game is never switched back to an older build (no Steam branch switching), so the cache holds one game build's data only.
- Steam writes the new build ID to the appmanifest when an update finishes. A build run during an update reads the old ID next to partly replaced paks and is not detected. Don't build during a game update.
- Only the game's own paks in `Content\Paks` are read. A pak changed there without a Steam update is not detected.
- `%TEMP%` and the repo can be on different drives. Nothing is copied between them: the pak build's scratch files live in the repo.
- Parallel UAssetGUI instances reading one usmap file often leave exports unparsed, so each instance needs its own copy. Measured with 48 parallel `tojson` runs: about half unparsed with a shared file, none with a copy each, on v1.1.0 and on v1.1.1-experimental alike, by mappings name or by full path.
- UAssetGUI v1.1.0 is the latest stable release and reads a usmap only by name from its Mappings folder in `%LOCALAPPDATA%`. A full path needs v1.1.1, which exists only as an experimental build behind a moving tag that a hash pin can't hold, so the per-instance copies stay in `%LOCALAPPDATA%`.
- Assets are cached on demand only. There is no warm-up step that fills the cache ahead of a build.
- The pak index (`repak list` of every game pak, about 100,000 files) is rebuilt on every build. It takes under a second, measured at 657 ms.
- Each UAssetGUI launch costs about 1 s of .NET startup and usmap loading, whatever the asset. Measured on a warm rebalance build: 215 `fromjson` writes, 16 in parallel, took 15.5 of its 20.2 s.
- The tag ini is extracted straight into the cache. An interrupted extraction can leave a truncated ini that later builds read as valid. Accepted for simplicity: delete it by hand.
- Ruled out: a folder per build ID. With no branch switching an old build never returns, so the folder name would only repeat what the stamp holds.
- Ruled out: keying the cache by usmap file name. It stays the same across game updates.
- Ruled out: caching the raw `.uasset`/`.uexp`. Only the round-trip check reads them, and that runs once, when the asset enters the cache.
- Ruled out: sharing the cache with gunsmith and clear-keybinds. Their caches stay as they are.

## Scope

Owned: `tools\build\build.ps1` (the pak branch of the deploy loop), `tools\pak\pak.ps1` (reading game files and assets), the repo root `cache\` folder, `.gitignore`.

Context only: the edit stages in `pak.ps1`, which consume the asset data and are unchanged by this work. `tools\publish\publish.ps1`, whose staleness check reads the mod folder and `tools\pak\` and so never sees `cache\`.

## Solution

### Prep gate (build.ps1)

`cache\` at the repo root holds the pak cache and a stamp of three values: the Steam build ID, the usmap's content hash and the UAssetGUI exe's hash. Before the first pak mod in a run, `build.ps1` checks it:

1. It reads `buildid` and `LastUpdated` from the appmanifest. A missing appmanifest or field stops the build with an error.
2. All three values matching the stamp: the cache is used as it is.
3. A build ID different from the stamp's, or no stamp: the game has updated. The usmap must be newer than `LastUpdated`. If it isn't, the build stops before staging anything, with a message to regenerate the usmap in game, and the cache is left untouched.
4. Any value different, past step 3: the cache is emptied and the new stamp written.

So the cache is emptied only once the new game build has a usmap generated after it. A usmap regenerated with identical content keeps the cache. An update that changes the build ID but no pak empties it needlessly, which costs one slow build.

In the same once-per-run setup, `build.ps1` keeps one usmap copy per parallel UAssetGUI instance in UAssetGUI's Mappings folder. A copy already matching the usmap's size and modified time is left as it is, so the copies are rewritten only after the usmap changes.

`build.ps1` passes `cache\` to `pak.ps1` as `-CacheDir`. The rest of the pak build is unchanged: stage into `stage\<mod>`, pack, install.

### Cache (pak.ps1)

Besides the stamp, `cache\` holds:

- The game's `DefaultGameplayTags.ini`, which the reclass and loadouts stages read.
- One UAssetGUI JSON per asset read, under the asset's path, separately for a parsed read (with the usmap) and an unparsed one. The JSON is UAssetGUI's `tojson` output as it came, so a hit gives the edit stages the same data a miss does. It is stored only once an unedited round trip of it through `fromjson` reproduced the game's `.uasset` and `.uexp` byte for byte.
- One built `.uasset`/`.uexp` pair per distinct edited asset, in `cache\built\`, named by the SHA-256 of the edited JSON together with the parse flag. The same JSON through the same UAssetGUI and usmap gives the same bytes, so the hash alone identifies the output, whichever mod or edit list produced it.

Every read of game data goes through the cache:

- **Hit:** the ini or the JSON is read from the cache. No repak, `tojson` or round-trip `fromjson` runs.
- **Miss:** the files are extracted into the work folder, converted with `tojson`, checked as today (parsed exports present, unedited round trip reproduces the bytes) and only then stored in the cache. An asset whose check fails never enters the cache, and the build fails as it does today. Entries stored before a failure stay valid.

Every write of an edited asset goes through the cache too:

- **Hit:** the built pair is copied into `stage\<mod>`. The edited JSON is hashed in memory and never written to disk, and UAssetGUI doesn't run.
- **Miss:** the JSON goes to the work folder, `fromjson` writes the asset into `stage\<mod>` as today, and once it has written the asset is copied into `cache\built\`. The `.uexp` enters last, so an entry with its `.uexp` is whole.

The edit stages receive the same data as before, so their output in `stage\<mod>` is unchanged. A build whose edits produce JSON already built runs no UAssetGUI at all. Changing one value in an edit list runs `fromjson` for the assets that value reaches only.

The work folder, `cache\work\<mod>`, holds the JSON of a built miss on its way to `fromjson` and the extracted files and `tojson` output of a read miss. It sits inside the cache so a filled read enters the cache by a rename on the same drive, never a copy, and an interrupted build leaves no partial entry. It is deleted when the build succeeds and kept for inspection when it fails, until that mod's next build wipes it.

`cache\` is gitignored.

### Result

After a game update, the first pak build refuses to run until the usmap is regenerated. The first build after that fills the cache with the assets its edit lists read. Later builds of any pak mod read the cache and copy their edited assets from it, running UAssetGUI only for an asset whose edit changed. Assets read for the first time, such as a new entry in an edit list, are filled on that build.

## Tradeoffs

- One stamped folder keyed by build ID, usmap hash and exe hash, over a stamp of every game pak's size and time as gunsmith uses: a Steam update is the only way the game paks change, and the build ID names it. The cost is that a pak changed without a Steam update goes undetected.
- Lazy fill over a warm-up phase: one code path for filling, and only assets some edit list names are ever converted. The cost is that the first build after an update is as slow as today's builds.
- Validated JSON only, over raw files plus JSON: the smallest cache. The cost is that a cached asset can't be checked again without emptying the cache.
- Built assets keyed by the hash of their edited JSON, over skipping a whole mod whose inputs are unchanged: no fingerprint of the edit lists and `pak.ps1` to get wrong, and a partial edit rebuilds only what it touches. The cost is that every build still reads, edits and serializes every asset's JSON in PowerShell, about 4 s for rebalance.
- Built entries are never pruned: an edit that is later changed again leaves its old output in `cache\built\` until the stamp empties the cache. The pairs are small, about 1.6 MB for all of rebalance.
- Cache at the repo root, over `tools\pak\cache\` next to gunsmith's and clear-keybinds' caches: it sits outside the paths `publish.ps1` checks for a stale pak, so publish needs no exception for it.
