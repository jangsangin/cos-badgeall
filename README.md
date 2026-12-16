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

Droidspaces: the `droidspaces` input of the workflow picks it per run. `config`
(default) follows the json `ds` key, `on` / `off` overrides it for every device built.

### Ported from KRILIKD-KERNEL
Each key in the json switches one layer on (`true`) or off. A layer that does not
fit the tree is skipped with a warning before anything is changed; the build
step summary lists what was actually applied. Sources and licenses:
`.github/scripts/krilikd/NOTICE.md`.

| json key | What it adds | Notes |
|---|---|---|
| `vpnhide` | okhsunrog/vpnhide built in (`CONFIG_VPNHIDE`) | Latest release tag (pin with `vpnhide_commit`). Falls back to network-only if SUSFS holds the fs/ call sites. Configure with the vpnhide app; don't install vpnhide-kmod too. |
| `net_extra` | CONNMARK, CIFS, BIC/Westwood/HTCP congestion control | CIFS builds netfs in (stock ships it as a module). TPROXY, REJECT, IPv4 NAT, WireGuard, BTF/eBPF/FUSE-BPF are already on in stock GKI, so they are not added again. |
| `usb_arsenal` | ravindu644/USB-Arsenal gadget patches (ISO/DVD mass storage) | Pin with `usb_arsenal_commit`. |
| `rekernel` | Sakion-Team/Re-Kernel as a built-in driver | Pinned to `ac08296` (KRILIKD known-good); override with `rekernel_commit`. |
| `awl` | ASB exact-name wakeup-source blocker (`/sys/kernel/asb_wakeup/blocklist`) | Reviewed patch exists for 6.12.69 only; empty policy by default. |
| `sdp900` | USB data-port input limit 500 → 900 mA | Check `cat /proc/sdp900ma`; boot arg `oplus_sdp_900ma=0` turns it off. |
| `exec_gate` | KriZygisk exec gate (`/dev/krilikd_exec_gate`) | Idle until a root monitor arms it; no exported symbols. |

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
