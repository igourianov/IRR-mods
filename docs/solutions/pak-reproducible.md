# Reproducible pak packing

## Intent

The same staged files always produce the same pak bytes, so a rebuild of an unchanged mod gives a pak identical to the last one. Before this, packing an unchanged stage twice gave different paks with the same size and the same unpacked contents.

## Constraints and assumptions

- Cause, read in repak v0.2.3's `repak_cli` `pack` and observed: the CLI collects the stage's files and sorts their paths, then reads and builds the entries on rayon's thread pool (`par_bridge`) and writes each entry's data as its thread finishes. The data order in the pak follows thread timing. The index lists entries by sorted path, so `repak list` order is stable, but it records each entry's offset, so the index bytes vary with the data order.
- Observed on 2026-12-06, 8 packs of each staged mod with the default thread pool: likhos-rearmed (22 files), likhos-rebalance (431) and likhos-refill (6) gave 8 distinct paks each, likhos-tacmed (2) gave 2. Two entries are enough to vary.
- Rayon's global pool takes its size from the `RAYON_NUM_THREADS` environment variable. With it set to 1, 8 packs of each staged mod gave 1 distinct pak each. The pak reports version V11, its `repak hash-list` matches a default pack's and its entry data sits in sorted path order.
- Cost of one thread: packing likhos-rebalance's stage 8 times took 432 ms against 339 ms. The paks are uncompressed, so the pool only parallelizes file reads.
- v0.2.3 (2026-01-02) is repak's latest release. The commits after it fix deleted entries and empty compressed files, nothing about ordering. `pack` has no option for entry order or thread count.
- The fix depends on repak building entries on rayon's global pool. A future repak pin must be checked for reproducible packs again.
- Reproducibility of the staged files themselves (UAssetGUI output, the cache) is outside this work. The pak is reproducible given identical staged files.
- Ruled out: building repak from a fork or from source with a sequential pack. It adds a Rust toolchain to the build for a result the environment variable already gives.
- Ruled out: rewriting the pak after packing to reorder its entries. It reimplements the pak format next to repak.

## Scope

Owned: the pack section of `tools\pak\pak.ps1`.

Context only: the `$tools` pin table and `$pakVersion` in the same script, which stay on repak v0.2.3 and V11.

## Solution

`pak.ps1` packs the staged tree with the pinned repak as before (`pack -q --version V11 --mount-point '../../../'`), with rayon limited to one thread for that repak run only. The variable doesn't outlive the pack, so it reaches neither the caller's shell nor other tools. repak then writes the entries' data in sorted path order, and the same staged tree always gives the same `dist\<pak>` bytes.

A code comment at the pack call says why the thread limit is there: repak writes entries in the order its threads finish.

Result the user sees: two builds of an unchanged pak mod give byte-identical paks in `dist\` and `~mods`, e.g. equal `Get-FileHash`.

## Tradeoffs

- One thread over the default pool: about 12 ms slower per pack on the largest pak mod, in exchange for reproducible output without leaving the pinned release.
- An environment variable over a repak option: it depends on repak's internals rather than its interface, so a repak upgrade needs the reproducibility check again.
