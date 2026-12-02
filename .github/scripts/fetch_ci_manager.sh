#!/usr/bin/env bash
# Attach the manager APK(s) a root's own CI built from the exact commit the
# kernels were built from.
#
#   REPO      owner/name, e.g. KernelSU-Next/KernelSU-Next
#   WORKFLOW  the manager CI workflow file, e.g. build-manager-ci.yml
#   SHA       the commit the kernels were built from
#   RUN_ID    optional: the CI run the workflow resolved hash=ci to; otherwise
#             the newest successful run of WORKFLOW at SHA is used
#   LABEL     file-name prefix of the attached APKs, e.g. KernelSU_Next
#   VAR       prefix of the variables written to GITHUB_ENV, e.g. KSUN_MGR
#   OUT_DIR   where the APKs go
#
# Writes <VAR>_BUILD/_RUN/_SHA/_NORMAL/_SPOOFED/_NOTE to GITHUB_ENV. No APK is
# better than one from another commit (the uapi can differ under one version
# number), so a run at a different head is refused and the release notes say so.
set -euo pipefail

for v in REPO WORKFLOW SHA LABEL VAR OUT_DIR GH_TOKEN GITHUB_ENV; do
  [ -n "${!v:-}" ] || { echo "::error::fetch_ci_manager: $v is not set"; exit 1; }
done
mkdir -p "$OUT_DIR"

none() {
  echo "::warning title=$LABEL manager::$1; not attaching a manager"
  echo "${VAR}_NOTE=$1" >> "$GITHUB_ENV"
  exit 0
}

if [ -z "${RUN_ID:-}" ]; then
  RUN_ID="$(gh api "repos/$REPO/actions/workflows/$WORKFLOW/runs?head_sha=$SHA&status=success&per_page=1" \
    --jq '.workflow_runs[0].id // empty' 2>/dev/null || true)"
  [ -n "$RUN_ID" ] || none "no successful $WORKFLOW run at ${SHA:0:8}"
fi
run="$(gh api "repos/$REPO/actions/runs/$RUN_ID" 2>/dev/null || true)"
head="$(jq -r '.head_sha // empty' <<<"$run")"
[ "$head" = "$SHA" ] || none "CI run $RUN_ID is at ${head:0:8}, kernels use ${SHA:0:8}"
run_no="$(jq -r '.run_number // empty' <<<"$run")"

arts="$(gh api "repos/$REPO/actions/runs/$RUN_ID/artifacts?per_page=100" --jq '[.artifacts[] | select(.expired | not) | .name]' 2>/dev/null || echo '[]')"
normal=""; spoofed=""
for art in manager manager-spoofed; do
  jq -e --arg a "$art" 'index($a) != null' <<<"$arts" >/dev/null || continue
  dl="$(mktemp -d)"
  if ! gh run download "$RUN_ID" -R "$REPO" -n "$art" -D "$dl" >/dev/null 2>&1; then
    echo "::warning title=$LABEL manager::could not download artifact $art of run $RUN_ID"
    continue
  fi
  apk="$(find "$dl" -name '*.apk' | sort | head -n1)"
  [ -n "$apk" ] || continue
  if [ "$art" = manager ]; then
    out="${LABEL}_ci${run_no}_${SHA:0:8}.apk"; normal="$out"
  else
    out="${LABEL}_ci${run_no}_${SHA:0:8}_spoofed.apk"; spoofed="$out"
  fi
  cp "$apk" "$OUT_DIR/$out"
  echo "attached $out (artifact $art of run $RUN_ID)"
done
[ -n "$normal$spoofed" ] || none "CI run $RUN_ID has no downloadable manager artifact"

{
  echo "${VAR}_BUILD=ci${run_no}"
  echo "${VAR}_RUN=$RUN_ID"
  echo "${VAR}_SHA=$SHA"
  echo "${VAR}_NORMAL=$normal"
  echo "${VAR}_SPOOFED=$spoofed"
  echo "${VAR}_NOTE="
} >> "$GITHUB_ENV"
ls -la "$OUT_DIR"
