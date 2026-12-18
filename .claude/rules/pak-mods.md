---
paths:
  - "likhos-rebalance/**"
  - "likhos-rearmed/**"
  - "likhos-refill/**"
  - "likhos-tacmed/**"
  - "likhos-hotspot/**"
  - "tools/pak/**"
---

# Pak mods

- A pak mod has `pak=` in `mod.txt` and the JSON edit lists that `tools\pak\pak.ps1` stages the pak's files from. The lists it reads and what each does are in its header.
- Build: `build.ps1` bumps the version and hands the mod to `tools\pak\pak.ps1`. That script stages files from the edit lists into `stage\<mod>`, which stays until that mod's next build wipes it, packs them with repak into `dist\<pak>` and copies the pak into `Content\Paks\~mods`. A mod that stages a tag file (`reclass.json`) or container items (`containers.json`, which also registers a marker tag) also gets a coop pak in `dist\coop\<pak>`, packed without them so it can play public co-op with players who don't run the mod. `build.ps1 -Coop` installs that one instead. It downloads repak and UAssetGUI into `tools\` on first use. It needs a usmap in the UE4SS folder, generated in game with the UE4SS mappings dump key after every game patch.
- Publish: fails if `dist\<pak>`, or `dist\coop\<pak>` for a mod with `coop_file_id`, is older than any file in the mod folder or `tools\pak\`. A mod with `coop_file_id` publishes both files in one run under the same version.
- The Steam build ID, used for `game_build` in `mod.txt`, is `buildid` in `<steam library>\steamapps\appmanifest_2116120.acf`.
