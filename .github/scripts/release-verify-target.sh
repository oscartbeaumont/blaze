#!/usr/bin/env bash
# Check one target's release assets in dist/ against their checksums, install its sysroot, and
# run release-smoke.sh on it. Needs TAG, TARGET, BLAZE_RELEASE and RUNNER_TEMP.
set -euo pipefail
stage="$RUNNER_TEMP/smoke-bin"
mkdir -p "$stage"
for bin in blaze blaze-launcher blaze-fact-shim; do
  base="${bin}-${TAG}-${TARGET}"
  (cd dist && sha256sum -c "${base}.gz.sha256")
  gzip -dc "dist/${base}.gz" > "$stage/${bin}"
  want=$(awk '{print $1}' "dist/${base}.sha256")
  got=$(sha256sum "$stage/${bin}" | awk '{print $1}')
  [[ "$got" == "$want" ]] || { echo "::error::SHA-256 mismatch for ${bin}" >&2; exit 1; }
  chmod 755 "$stage/${bin}"
done
sysroot="sysroot-${TAG}-${TARGET}.bzsb01"
(cd dist && sha256sum -c "${sysroot}.sha256")
timeout -k 10 120 "$stage/blaze" sysroot fetch --file "dist/${sysroot}" --target "$TARGET"
bash .github/scripts/release-smoke.sh "$stage/blaze"
