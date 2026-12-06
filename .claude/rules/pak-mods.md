---
paths:
  - "likhos-rebalance/**"
  - "likhos-rearmed/**"
  - "likhos-refill/**"
  - "likhos-tacmed/**"
  - "tools/pak/**"
---

# Pak mods

- A pak mod has `pak=` in `mod.txt` and the JSON edit lists (`reclass`, `clone`, `retarget`, `stats`, `supported`, `loadouts`, `loot`) that `tools\pak\pak.ps1` stages the pak's files from. `build.ps1` packs it with repak into `dist\` and installs it into `Content\Paks\~mods`.
- Build: runs `tools\pak\pak.ps1` on the mod's edit lists to stage files into `stage\<mod>`, which stays until that mod's next build wipes it, packs with repak into `dist\<pak>`, copies it into `Content\Paks\~mods`. Downloads repak and UAssetGUI into `tools\` on first use. Needs a usmap in the UE4SS folder, generated in game with the UE4SS mappings dump key after every game patch.
- Publish: fails if `dist\<pak>` is older than any file in the mod folder or `tools\pak\`.
- The Steam build ID, used for `game_build` in `mod.txt`, is `buildid` in `<steam library>\steamapps\appmanifest_2116120.acf`.
