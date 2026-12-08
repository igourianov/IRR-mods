# Coop variant of a pak mod

## Intent

Make Likho's Rebalance usable in public co-op games. The game matches a client against the host by its version number with a hash of the gameplay tag list attached, so a player whose tag list differs from the host's can't join. Rebalance registers new weapon tags for its classification changes, so today it only works when every player runs it.

The mod ships as two parallel Nexus files on its existing page: the standard one and a coop one that leaves out the classification changes, so its tag list is vanilla. Both carry the same version, are built from one build and published in one run, and stay live side by side.

## Constraints and assumptions

- The version match hashes the gameplay tag list. Source: a game developer's statement, taken as given. Verifying in game that the coop pak joins and hosts public games with vanilla players is out of scope.
- A pak mod adds gameplay tags only through its own tag file, `Config/Tags/<mod folder>.ini`, which the reclass stage of `tools\pak\pak.ps1` stages from `reclass.json`. That file holds the new tags and the redirects from the old ones, and it is the only file reclass produces: every cooked asset keeps naming the old tags and the engine redirects them at load. So the coop pak is the standard pak without that file.
- Only `likhos-rebalance` has `reclass.json`. `likhos-rearmed` (`loadouts.json`), `likhos-refill` (`loot.json`) and `likhos-tacmed` (`clone.json`, `containers.json`, `retarget.json`, `stats.json`) register no tags: their edits only reference tags the game already has. The Lua mods don't touch the tag list. No other mod needs a coop file today.
- No other rebalance edit list depends on the reclassed tags. `stats.json`, `retarget.json`, `supported.json` and `defaults.json` name assets, not weapon class tags.
- Out of scope: how the coop pak's other changes (stats, the Rattler's 300 BLK chamber, the F-1 explosive) behave in a session whose other players run vanilla or the standard pak, e.g. which player's item stats apply.
- Both paks keep the pak name from `mod.txt`. Installing one file's zip over the other's replaces the pak, so the two can't be installed at once. Two paks with different names would both load, and the standard one's tag file would break the version match again.
- Nexus takes several files with the `main` category on one mod page. Assumption: only one file per page can be the primary mod manager download.
- Ruled out: a coop file on its own Nexus page. The user wants both files on the existing page.
- Ruled out: building the variants in separate build runs. Every build of a changed mod bumps the patch, so two runs would give the two paks different versions.

## Scope

Owned:
- `tools\pak\pak.ps1`: the pack step and its header.
- `tools\build\build.ps1`: the pak mod path and the switch that picks which pak it installs.
- `tools\publish\publish.ps1`: packing, the version checks and the upload flow for a mod with a coop file.
- `tools\publish\publish.config.json`: the coop file's id for `likhos-rebalance`.
- `likhos-rebalance\README.md`: installation and known issues.
- `tools\CLAUDE.md`: the build, pak and publish sections, including the steps for wiring in a Nexus file.
- `.claude\rules\pak-mods.md`: the build and publish lines.

Context only: the stages of `pak.ps1` before the pack step, `reclass.json`, the other pak mods, `tools\gunsmith\` (which reads `reclass.json` for weapon classes and is unaffected).

## Solution

### Pak build

`pak.ps1` stages the mod's files as it does today, then packs the standard pak into `dist\<pak>`. When the staged tree holds the mod's tag file, it also packs the coop pak into `dist\coop\<pak>` from the same staged files without the tag file. A mod whose build stages no tag file gets no coop pak. Both packs are deterministic, as the standard one is today.

`pak.ps1` installs one of the two into `Content\Paks\~mods` and returns its path. It installs the standard pak unless told to install the coop one. A mod without a coop pak installs its standard pak either way.

### Build

`build.ps1` builds a pak mod once per run, after one version bump, so both paks carry the version in `mod.txt`. A `-Coop` switch makes every pak mod with a coop pak install that one instead of the standard pak, so the coop variant can be tested in a public game. Lua mods ignore it.

### Publish config

A mod entry in `publish.config.json` may carry `coop_file_id`, the Nexus file id of its coop file on the same mod page. `likhos-rebalance` has one. The coop file is created on Nexus by hand as a placeholder first file, as the standard one was, and its id is looked up as `tools\CLAUDE.md` describes for a new mod.

### Publish

`publish.ps1 <mod>` publishes every file the mod's entry names: the standard file to `file_id`, then the coop file to `coop_file_id`.

- Each file has its own zip: `dist\<mod>.zip` holding `~mods\<pak>` from `dist\<pak>`, and `dist\<mod>-coop.zip` holding `~mods\<pak>` from `dist\coop\<pak>`. Each uploads under its zip's name.
- The freshness check covers every pak the publish packs. A missing or stale coop pak for a mod with `coop_file_id` fails the publish before anything is uploaded.
- Each file's live version is read and checked before any upload. A file whose live version equals the pushed one is skipped with a note, so a rerun after a partial failure publishes only the file still behind. The publish fails when every file is skipped, as today with one file, and when any file's live version is newer than the pushed one, unless `-Force`.
- Both file versions use the same category and archive and mod version settings. Only the standard file is the primary mod manager download.
- The changelog range is taken from the standard file's live version. The changelog is posted once, after the standard file's version is created. A run that skips the standard file posts none.
- `-DryRun` packs both zips and prints every request the run would send.

### Tool docs

`tools\CLAUDE.md` and `.claude\rules\pak-mods.md` describe the coop pak, where each pak lands in `dist`, the `-Coop` build switch, `coop_file_id` and the publish of several files. The Nexus wiring steps in `tools\CLAUDE.md` cover adding a coop file to a mod already in `publish.config.json`.

### README

`likhos-rebalance\README.md` says the mod comes as two files: the standard one and the public co-op one, which leaves out the classification changes so its players can join and host public co-op games with players who don't run the mod. Installation covers both and says to install only one. The co-op known issue says the standard file needs every player to run the same version, and points to the co-op file for public games.

## Tradeoffs

- The coop pak is cut from the standard pak's staged tree rather than built by its own staging pass. It costs one extra pack and no extra asset work, and it holds only while the tag file is the sole product of reclass. An edit list that changes assets based on reclass would need the coop variant staged on its own.
- A coop pak exists for any pak mod that stages a tag file, rather than being declared per mod. No mod needs a declaration today. The cost is a coop pak in `dist` for any future mod with `reclass.json`, built whether or not it is published.
- One publish run sends both files. They stay on one version without the user running two commands, and a failure partway is retried by running the same command again. The cost is a run that uploads twice as much and a publish flow that handles several files.
- The same pak name in both zips prevents installing both, at the cost of not telling which one is installed from the file name in `~mods`.
