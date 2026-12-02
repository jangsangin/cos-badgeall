#!/usr/bin/env bash
# KernelSU-Next: add the KSU side of SUSFS.
#
# KernelSU-Next (dev) no longer carries the in-kernel CONFIG_KSU_SUSFS glue --
# upstream moved to a SUSFS LKM -- so the latest simonpunk/susfs4ksu
# kernel_patches/KernelSU/10_enable_susfs_for_ksu.patch, written against
# tiann/KernelSU, is applied here and every file it rejects is repaired by the
# matching fix_<file>.patch from Bouteillepleine/kernel_patches
# next/susfs_fix_patches/<set>/ (the set the OnePlus-KsuNext_NMS builder keeps
# current against KernelSU-Next dev + the latest susfs).
#
# The fix set is chosen by the sha256 of the enable patch it was written for
# (enable_patch.sha256); only when no set declares it does this fall back to
# the newest set at or below SUSFS_VERSION. Any reject without a fix patch, or
# left over afterwards, fails the build: a half-applied hiding stack boots and
# lies about what it hides.
#
# Env: KSU_FOLDER (KernelSU-Next checkout), SUSFS_FOLDER (susfs4ksu checkout),
#      BOUTEILLE_KERNEL_PATCHES_FOLDER (Bouteillepleine/kernel_patches),
#      optional KSU_COMMIT_SHA (for messages).
set -euo pipefail

for v in KSU_FOLDER SUSFS_FOLDER BOUTEILLE_KERNEL_PATCHES_FOLDER; do
  [ -n "${!v:-}" ] || { echo "::error::ksun_susfs: $v is not set"; exit 1; }
done

SUSFS_KP="$SUSFS_FOLDER/kernel_patches"
ENABLE_PATCH="$SUSFS_KP/KernelSU/10_enable_susfs_for_ksu.patch"
FIX_BASE="$BOUTEILLE_KERNEL_PATCHES_FOLDER/next/susfs_fix_patches"
[ -f "$ENABLE_PATCH" ] || { echo "::error::ksun_susfs: $ENABLE_PATCH is missing"; exit 1; }
[ -d "$FIX_BASE" ] || { echo "::error::ksun_susfs: $FIX_BASE is missing"; exit 1; }

SUSVER="$(sed -n 's/^#define[[:space:]]\+SUSFS_VERSION[[:space:]]\+"\([^"]*\)".*/\1/p' "$SUSFS_KP/include/linux/susfs.h" | head -n1)"
[ -n "$SUSVER" ] || { echo "::error::ksun_susfs: cannot read SUSFS_VERSION"; exit 1; }

# ---- pick the fix set -------------------------------------------------------
ENABLE_SHA="$(sha256sum "$ENABLE_PATCH" | awk '{print $1}')"
echo "SUSFS $SUSVER, enable patch sha256 $ENABLE_SHA"
FIXSET=""
for cand in $(ls -1 "$FIX_BASE" | sort -Vr); do
  [ -f "$FIX_BASE/$cand/enable_patch.sha256" ] || continue
  if awk '!/^#/{print $1}' "$FIX_BASE/$cand/enable_patch.sha256" | grep -qxF "$ENABLE_SHA"; then
    FIXSET="$cand"
    echo "fix set $cand declares this enable patch"
    break
  fi
done
if [ -z "$FIXSET" ]; then
  for cand in $(ls -1 "$FIX_BASE" | grep -xE 'v[0-9]+(\.[0-9]+)*' | sort -Vr); do
    if [ "$(printf '%s\n%s\n' "$cand" "$SUSVER" | sort -V | awk 'NR==1')" = "$cand" ]; then
      FIXSET="$cand"
      break
    fi
  done
  [ -n "$FIXSET" ] || { echo "::error::ksun_susfs: no KernelSU-Next fix set at or below SUSFS $SUSVER (present: $(ls "$FIX_BASE" | tr '\n' ' '))"; exit 1; }
  echo "::warning title=KSUN SUSFS::no fix set declares enable patch $ENABLE_SHA; falling back to $FIXSET by version. If a fix patch fails below, susfs regenerated the enable patch and Bouteillepleine/kernel_patches has not caught up yet - pin susfs_ref to the commit the newest set names."
fi
FIXDIR="$FIX_BASE/$FIXSET"
echo "fix set: next/susfs_fix_patches/$FIXSET"

cd "$KSU_FOLDER"

# Name KernelSU-Next-side drift up front; it is only quoted back if a fix fails.
DRIFT=""
if [ -f "$FIXDIR/ksun_files.sha256" ]; then
  while read -r want path; do
    case "$want" in ''|\#*) continue ;; esac
    [ -n "${path:-}" ] || continue
    if [ ! -f "$path" ] || [ "$(sha256sum "$path" | awk '{print $1}')" != "$want" ]; then
      DRIFT="$DRIFT $path"
    fi
  done < "$FIXDIR/ksun_files.sha256"
  [ -z "$DRIFT" ] || echo "note: KernelSU-Next differs from the fix set's baseline in:$DRIFT (harmless unless a fix patch fails)"
fi

# ---- enable patch + per-reject fixes ---------------------------------------
find ./kernel -name '*.rej' -delete
patch -p1 --forward < "$ENABLE_PATCH" || true

rejects="$(find ./kernel -name '*.rej' | sort)"
if [ -z "$rejects" ]; then
  echo "-- enable patch applied cleanly"
else
  echo "-- rejected by the enable patch:"
  echo "$rejects" | sed 's/^/     /'
fi
for rej in $rejects; do
  base="$(basename "$rej" .rej)"
  fix="$FIXDIR/fix_$base.patch"
  if [ ! -f "$fix" ]; then
    echo "::error::ksun_susfs: $base was rejected and fix_$base.patch is not in fix set $FIXSET; KernelSU-Next moved (KSU ${KSU_COMMIT_SHA:-?}). Pin ksu_options to an older KSUN sha or wait for kernel_patches to refresh the set."
    cat "$rej"
    exit 1
  fi
  echo "-- fix_$base.patch"
  if ! out="$(patch -p1 --forward -F0 < "$fix" 2>&1)"; then
    echo "$out"
    case " $DRIFT " in *"/$base "*|*" $base "*)
      echo "::error::ksun_susfs: $base differs from the KernelSU-Next content fix set $FIXSET was built for - this is KSUN-side drift (KSU ${KSU_COMMIT_SHA:-?}), not susfs." ;;
    esac
    printf '%s' "$out" | grep -q 'Reversed (or previously applied)' \
      && echo "::error::ksun_susfs: fix_$base.patch is already applied - the enable patch changed and set $FIXSET no longer fits."
    exit 1
  fi
  echo "$out"
  rm -f "$rej"
done

# Report "Inline (SuSFS)" as the hook mode, and add the toolkit supercalls the
# SUSFS module expects.
for extra in overwrite_hook_mode.patch ksu_toolkit.patch; do
  [ -f "$FIXDIR/$extra" ] || continue
  echo "-- $extra"
  patch -p1 --forward < "$FIXDIR/$extra"
done

# The enable patch turns ksu_close_fd() into the raw close_fd(), which only
# exists from 5.11 on; preinit.c does not reject, so repair it unconditionally.
if grep -qE '^[[:space:]]+close_fd\(' kernel/preinit/preinit.c 2>/dev/null && [ -f "$FIXDIR/preinit_close_fd.patch" ]; then
  echo "-- preinit_close_fd.patch"
  patch -p1 --forward -F0 < "$FIXDIR/preinit_close_fd.patch"
fi
if grep -qE '^[[:space:]]+close_fd\(' kernel/preinit/preinit.c 2>/dev/null; then
  echo "::error::ksun_susfs: preinit.c still calls the raw close_fd(), which does not exist before 5.11"
  exit 1
fi

# ---- assertions -------------------------------------------------------------
left="$(find ./kernel -name '*.rej' | sort)"
if [ -n "$left" ]; then
  echo "::error::ksun_susfs: KernelSU-Next rejects left after fix set $FIXSET:"
  echo "$left" | sed 's/^/     /'
  exit 1
fi
find ./kernel -name '*.orig' -delete

# SUSFS supplies inline hooks; KernelSU-Next's own syscall hook manager must be
# out of the build or every entry would be hooked twice.
if grep -q 'hook/syscall_hook_manager\.o' kernel/Kbuild; then
  echo "::error::ksun_susfs: kernel/Kbuild still builds KernelSU-Next's syscall hook manager after the fix set"
  exit 1
fi
grep -q '^config KSU_SUSFS$' kernel/Kconfig \
  || { echo "::error::ksun_susfs: kernel/Kconfig has no KSU_SUSFS after the enable patch"; exit 1; }
for sym in ksu_handle_faccessat ksu_handle_stat ksu_handle_execveat_sucompat ksu_handle_setresuid; do
  grep -rqE "^[a-z].*\b${sym}\(" kernel --include=*.c \
    || { echo "::error::ksun_susfs: KernelSU-Next defines no $sym(), which the SUSFS kernel patch calls"; exit 1; }
done

echo "KSUN_SUSFS_FIXSET=$FIXSET" >> "${GITHUB_ENV:-/dev/null}"
echo "✅ KernelSU-Next SUSFS ($SUSVER) KSU side applied with fix set $FIXSET"
