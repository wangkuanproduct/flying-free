#!/bin/sh
# Verify an installed copy after ejecting the source volume. Do not touch /Applications.
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
DMG="${1:-$ROOT/dist/FlyingFree.dmg}"
work="$(mktemp -d /private/tmp/flying-free.XXXXXXXX)"
mount="$work/volume"
app="$work/Flying Free.app"
out="$(mktemp -d "$ROOT/build/dmg/copy.XXXXXXXX")"
mkdir "$mount" "$work/home"
hdiutil attach -quiet -nobrowse -readonly -noautoopen -mountpoint "$mount" "$DMG"
trap 'hdiutil detach -quiet "$mount"' EXIT
ditto "$mount/Flying Free.app" "$app"
hdiutil detach -quiet "$mount"
trap - EXIT
codesign --verify --strict --deep "$app"
cd "$work"
for run in 1 2; do
    env -i HOME="$work/home" USER="${USER:-}" LOGNAME="${LOGNAME:-}" PATH=/bin:/sbin \
      "$app/Contents/MacOS/FlyingFree" --self-test "$out/$run" >"$out/$run.log" 2>&1
    field() { plutil -extract "$1" raw -o - "$out/$run/result.json"; }
    test "$(field ok)" = true
    test "$(field provider_spec)" = fake:demo
    test "$(field disclosure_gate_held)" = true
    test "$(field brain_bundled)" = true
    test "$(field brain_executable)" = "$app/Contents/Resources/brain/python/bin/python3"
    test "$(field demo)" = done
    test "$(field planned_steps)" = 5
    echo "PASS run=$run port=$(field port) bundled=true steps=5"
done
echo "Evidence: $out"
# Only this script's temporary test copy, never the mounted volume.
cd "$ROOT"
rm -rf "$work"
