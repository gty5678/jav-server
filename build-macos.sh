#!/usr/bin/env bash
set -euo pipefail

if [[ $# -gt 2 ]]; then
    echo "Usage: bash build-macos.sh [arm64|x64] [debug|release]" >&2
    exit 2
fi
if [[ "$(uname -s)" != Darwin ]]; then
    echo "This script requires macOS." >&2
    exit 1
fi

case "${1:-$(uname -m)}" in
    arm64) preset=macos-arm64 ;;
    x86_64|x64) preset=macos-x64 ;;
    *) echo "Usage: bash build-macos.sh [arm64|x64] [debug|release]" >&2; exit 2 ;;
esac

case "${2:-}" in
    "") ;;
    debug|release) preset="$preset-$2" ;;
    *) echo "Usage: bash build-macos.sh [arm64|x64] [debug|release]" >&2; exit 2 ;;
esac

if ! xcode-select -p >/dev/null 2>&1; then
    echo "Install the Xcode Command Line Tools with xcode-select --install." >&2
    exit 1
fi
project_dir="$(cd -- "$(dirname -- "$0")" && pwd)"
# GUI-launched VS Code may inherit only the system paths.
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
for tool in cmake ninja; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "$tool is required. With Homebrew, run brew install cmake ninja." >&2
        exit 1
    fi
done
VCPKG_ROOT="${VCPKG_ROOT:-$project_dir/.cache/vcpkg}"
if [[ ! -x "$VCPKG_ROOT/vcpkg" ||
      ! -f "$VCPKG_ROOT/scripts/buildsystems/vcpkg.cmake" ]]; then
    echo "Set VCPKG_ROOT or prepare a vcpkg checkout at $project_dir/.cache/vcpkg." >&2
    exit 1
fi
# Resolve a relative VCPKG_ROOT before switching to the project directory.
VCPKG_ROOT="$(cd -- "$VCPKG_ROOT" && pwd)"
export VCPKG_ROOT

cd -- "$project_dir"
cmake --preset "$preset"
cmake --build "build/$preset"
cmake --install "build/$preset" --prefix "out/$preset"
printf 'Built %s/out/%s/mosaic-bridge\n' "$PWD" "$preset"
