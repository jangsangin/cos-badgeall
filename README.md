# OnePlus 15 · FinaSU kernel builder

Based on WildKernels/OnePlus_KernelSU_SUSFS, with the OP15 configs, manifests and
build scripts taken from Bouteillepleine/OnePlus-BakaSu_NMS. Root is **FinaSU**
(LyraVoid/FinaSU) only; device is **OnePlus 15** only (6.12.23 / .58 / .69 / .81).

## Run
Actions → "Build and Release OnePlus Kernels" → Run workflow.
`ksu_options` default `[{"type":"FINASU","hash":"release"}]`:
- `release` = latest FinaSU release tag; the release's APK is attached as manager
  (kernel and manager are the same commit).
- any branch / tag / sha also works, but then no manager APK is attached unless it
  equals the latest release commit.

## Features (per `configs/a16/OP15-*.json`)
SUSFS (FinaSU native glue + simonpunk patch),
BBR/BBRv3, TTL, IP set, Unicode fix, NTSync, Droidspaces, Performance/opt OFF.
Baseband Guard: `"bbg": false` by default (suspected boot-failure cause on some
builds); set `"bbg": true` in the json to enable.

## Differences from the BakaSU builder
- `Add FinaSU` step replaces `Add BakaSU` (clones LyraVoid/FinaSU, version =
  30000 + commits, symlinks `common/drivers/kernelsu`, dereferences `uapi`).
- NoMount-Suite (Bouteillepleine/NoMount-Suite, the `hookless`/`pathhide`/`ghost`
  kernel-source patch stack) is not built at all; FinaSU ships its own built-in
  NoMount engine as a userspace driver instead (see LyraVoid/FinaSU).
- `FinaSU SUSFS verify and post fixes` runs after SUSFS (ported from finagki), and
  selects `CONFIG_KSU_HOOK_SUSFS_INLINE` when FinaSU's checker passes.
- Cron workflows (nms-canary, kernel monitor) removed.

## Not build-tested
This was assembled without running CI. First run may need small fixes.
