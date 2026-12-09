#!/usr/bin/env bash
# release-verify-pin.sh DIR VERSION PINNED: refuse a staged release folder whose `blaze` cannot
# open its own toolchain. `blaze-VERSION` embeds `blaze_toolchain::PINNED` as 32 raw bytes
# (crates/blaze-toolchain/src/lib.rs) and opens that manifest from the shelf the installer copies
# out of DIR/toolchain; both must be PINNED. v0.20261203.1's macOS archive shipped a binary
# embedding an older pin beside the tag's shelf, so every macOS install failed on its first build
# ("the toolchain manifest ... not there"), and only the native Linux smoke could have seen it.
# This checks bytes, so it covers cross-compiled targets that cannot run here.
set -euo pipefail
die() { echo "::error::$*" >&2; exit 1; }

(( $# == 3 )) || die "usage: release-verify-pin.sh DIR VERSION PINNED"
dir=$1 version=$2 pinned=$3
[[ "$pinned" =~ ^[0-9a-f]{64}$ ]] || die "PINNED '$pinned' is not 64 lowercase hex digits"
bin="$dir/blaze-$version"
[[ -f "$bin" ]] || die "$bin is missing"
[[ -f "$dir/toolchain/$pinned" ]] || die "$dir/toolchain holds no manifest $pinned (PINNED)"

# Stream the binary in 8 MiB chunks, keeping the last 31 bytes so a match across chunks is seen.
# perl-base is essential on Debian/Ubuntu and ships with macOS; grep -P is not on macOS.
perl -e '
  my ($hex, $path) = @ARGV;
  my $needle = pack("H*", $hex);
  open(my $fh, "<:raw", $path) or die "open $path: $!\n";
  my ($tail, $buf) = ("", "");
  while (read($fh, $buf, 8 << 20)) {
    my $hay = $tail . $buf;
    exit 0 if index($hay, $needle) >= 0;
    $tail = substr($hay, -31);
  }
  exit 1;
' "$pinned" "$bin" ||
  die "$bin does not embed PINNED $pinned: it was built from another crates/blaze-toolchain/PINNED than the shelf bundled beside it, and would fail every build with \"the toolchain manifest ... not there\""
echo "release-verify-pin: $bin embeds PINNED $pinned and $dir/toolchain holds it"