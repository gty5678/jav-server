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
    arm64) preset=macos-arm64; architecture=arm64 ;;
    x86_64|x64) preset=macos-x64; architecture=x86_64 ;;
    *) echo "Usage: bash build-macos.sh [arm64|x64] [debug|release]" >&2; exit 2 ;;
esac

case "${2:-}" in
    "") ;;
    debug|release) preset="$preset-$2" ;;
    *) echo "Usage: bash build-macos.sh [arm64|x64] [debug|release]" >&2; exit 2 ;;
esac

if ! macos_sdk="$(xcrun --sdk macosx --show-sdk-path)" || [[ ! -d "$macos_sdk" ]]; then
    echo "The active Xcode tools must provide a macOS SDK. Check xcode-select or run xcode-select --install." >&2
    exit 1
fi
project_dir="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)"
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
VCPKG_ROOT="$(CDPATH= cd -- "$VCPKG_ROOT" && pwd -P)"
export VCPKG_ROOT

# The pinned Libevent still declares CMake 3.1 compatibility. CMake 4
# needs a policy floor when an older vcpkg checkout builds this dependency.
export CMAKE_POLICY_VERSION_MINIMUM="${CMAKE_POLICY_VERSION_MINIMUM:-3.5}"
export VCPKG_KEEP_ENV_VARS="${VCPKG_KEEP_ENV_VARS:+$VCPKG_KEEP_ENV_VARS;}CMAKE_POLICY_VERSION_MINIMUM"

cd -- "$project_dir"
build_dir="$project_dir/build/$preset"
output_dir="$project_dir/out/$preset"
cmake --preset "$preset" -DCMAKE_OSX_SYSROOT="$macos_sdk"
cmake --build "$build_dir"
cmake --install "$build_dir" --prefix "$output_dir"

executable="$output_dir/mosaic-bridge"
if [[ ! -f "$executable" || ! -x "$executable" ||
      ! -s "$output_dir/chrome.zip" || ! -s "$output_dir/firefox.zip" ]]; then
    echo "Incomplete package in $output_dir. Expected mosaic-bridge, chrome.zip and firefox.zip." >&2
    exit 1
fi
installed_architecture="$(xcrun --sdk macosx lipo -archs "$executable")"
if [[ "$installed_architecture" != "$architecture" ]]; then
    echo "Expected $architecture in $executable, found $installed_architecture." >&2
    exit 1
fi
printf 'Built %s\n' "$executable"
