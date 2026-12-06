---
paths:
  - "likhos-rebalance/**"
  - "likhos-rearmed/**"
  - "likhos-refill/**"
  - "likhos-tacmed/**"
  - "tools/pak/**"
---

# Pak mods

- A pak mod has `pak=` in `mod.txt` and the JSON edit lists that `tools\pak\pak.ps1` stages the pak's files from. The lists it reads and what each does are in its header.
- Build: `build.ps1` bumps the version and hands the mod to `tools\pak\pak.ps1`. That script stages files from the edit lists into `stage\<mod>`, which stays until that mod's next build wipes it, packs them with repak into `dist\<pak>` and copies the pak into `Content\Paks\~mods`. It downloads repak and UAssetGUI into `tools\` on first use. It needs a usmap in the UE4SS folder, generated in game with the UE4SS mappings dump key after every game patch.
- Publish: fails if `dist\<pak>` is older than any file in the mod folder or `tools\pak\`.
- The Steam build ID, used for `game_build` in `mod.txt`, is `buildid` in `<steam library>\steamapps\appmanifest_2116120.acf`.
