# OnePlus 15 · FinaSU / KernelSU Next kernel builder

Based on WildKernels/OnePlus_KernelSU_SUSFS, with the OP15 configs, manifests and
build scripts taken from Bouteillepleine/OnePlus-BakaSu_NMS. Root is **FinaSU**
(LyraVoid/FinaSU) or **KernelSU Next** (KernelSU-Next/KernelSU-Next), or both;
device is **OnePlus 15** only (6.12.23 / .58 / .69 / .81).

## Run
Actions → "Build and Release OnePlus Kernels" → Run workflow.
`ksu_options` default `[{"type":"FINASU","hash":"release"}]`:
- `release` = latest FinaSU release tag; the release's APK is attached as manager
  (kernel and manager are the same commit).
- any branch / tag / sha also works, but then no manager APK is attached unless it
  equals the latest release commit.

Choose the root with `type`; list both to build every device twice (one zip each,
`..._FINASU_<ver>.zip` and `..._KSUN_<ver>.zip`):

| ksu_options | builds |
|---|---|
| `[{"type":"FINASU","hash":"release"}]` | FinaSU only (default) |
| `[{"type":"KSUN"}]` | KernelSU Next only, `hash` defaults to `ci` |
| `[{"type":"FINASU","hash":"release"},{"type":"KSUN","hash":"ci"}]` | both |

`hash` values: `release` (latest release tag), `ci` (head commit of the newest
successful manager CI run on the default branch: KernelSU-Next `Build Manager CI`
on `dev`, FinaSU `Build Manager` on `master`), or any branch / tag / sha.
With `ci` the release attaches that CI run's manager APK(s), so kernel and
manager are the same commit.

### KernelSU Next + SUSFS
KernelSU-Next `dev` no longer carries the in-kernel `CONFIG_KSU_SUSFS` glue
(upstream moved to a SUSFS LKM), so the build adds it automatically
(`.github/scripts/ksun_susfs.sh`): the latest simonpunk/susfs4ksu
`10_enable_susfs_for_ksu.patch` is applied, and every file it rejects is repaired
by the matching `fix_<file>.patch` from Bouteillepleine/kernel_patches
`next/susfs_fix_patches/<set>` (the set is picked by the enable patch's sha256).
A reject without a fix patch fails the build instead of shipping half-applied
hiding. The kernel side is the same `apply_susfs.sh` FinaSU uses.

KernelSU Next has no SUSFS management of its own, so install the SUSFS module
(sidex15/susfs4ksu-module, attached to KSUN releases) after the manager.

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
- KernelSU Next path: `Add KernelSU Next`, the CFI SELinux-call fix, then
  `KernelSU Next SUSFS (KSU side)` before the shared `Apply SUSFS`. No NoMount
  stack and no secondary manager key (the official KernelSU Next key only).
- Cron workflows (nms-canary, kernel monitor) removed.

## Not build-tested
This was assembled without running CI. First run may need small fixes.
