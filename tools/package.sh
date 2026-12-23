#!/usr/bin/env bash
# Pack build/ into dist/ with the file names used on the Releases page.
# Names have no version in them, so ".../releases/latest/download/<name>" links always work.
set -euo pipefail
cd "$(dirname "$0")/.."
rm -rf dist
mkdir dist
pack() { (cd "build/$1" && zip -qry "../../dist/gamedeplayground-$2.zip" .); }
for platform in build/*/; do
  case "$(basename "$platform")" in
    windows) pack windows windows ;;
    linux) tar -C build/linux -czf dist/gamedeplayground-linux.tar.gz gamedeplayground.x86_64 ;;
    macos) cp build/macos/gamedeplayground.zip dist/gamedeplayground-macos.zip ;;
    web) pack web web ;;
    android) cp build/android/gamedeplayground.apk dist/gamedeplayground-android.apk ;;
    ios) pack ios ios-xcode ;;
  esac
done
ls -lh dist
