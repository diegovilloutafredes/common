#!/bin/bash
#
# Usage: scripts/verify_xcframework.sh <path/to/Common.xcframework> [version]
#
# Verifies that a built Common.xcframework is what a consumer can import:
#   1. Info.plist lists exactly one device library and one simulator library,
#      each present on disk, and each binary holds exactly the architectures
#      the manifest declares for it. The slices are read from the manifest
#      (AvailableLibraries), not from fixed folder names
#   2. with [version], each slice's CFBundleShortVersionString equals it
#   3. an `import Common` probe type-checks against every interface triple in
#      the framework, with the active compiler and a fresh module cache — the
#      binary ships only textual interfaces, so this is exactly the compilation
#      a consumer's compiler performs (a cache from an earlier run could mask a
#      broken interface, hence fresh)
#
# Runs in `make ci` (on its temporary xcframework), in release.sh (before the
# binary is committed) and in release.yml (on the tag-committed binary).
set -euo pipefail

XCFRAMEWORK=${1:?usage: scripts/verify_xcframework.sh <xcframework> [version]}
VERSION=${2:-}
MANIFEST="$XCFRAMEWORK/Info.plist"

fail() { echo "❌ verify_xcframework: $*" >&2; exit 1; }
manifest() { /usr/libexec/PlistBuddy -c "Print :AvailableLibraries:$1" "$MANIFEST" 2>/dev/null; }
sorted() { tr ' ' '\n' | sed '/^$/d' | sort | tr '\n' ' '; }

[[ -f "$MANIFEST" ]] || fail "missing $MANIFEST"

# A library without a platform variant is the device slice; the variant "simulator" marks the other one.
SLICES=()
DEVICE_LIBRARIES=0
SIMULATOR_LIBRARIES=0
INDEX=0
while SLICE=$(manifest "$INDEX:LibraryIdentifier"); do
  VARIANT=$(manifest "$INDEX:SupportedPlatformVariant" || true)
  case "$VARIANT" in
    "") DEVICE_LIBRARIES=$((DEVICE_LIBRARIES + 1)) ;;
    simulator) SIMULATOR_LIBRARIES=$((SIMULATOR_LIBRARIES + 1)) ;;
    *) fail "$SLICE has the unexpected platform variant $VARIANT" ;;
  esac
  [[ -d "$XCFRAMEWORK/$SLICE/Common.framework" ]] || fail "missing slice $SLICE"

  DECLARED=""
  ARCHITECTURE_INDEX=0
  while ARCHITECTURE=$(manifest "$INDEX:SupportedArchitectures:$ARCHITECTURE_INDEX"); do
    DECLARED="$DECLARED $ARCHITECTURE"
    ARCHITECTURE_INDEX=$((ARCHITECTURE_INDEX + 1))
  done
  DECLARED=$(echo "$DECLARED" | sorted)
  ACTUAL=$(xcrun lipo -archs "$XCFRAMEWORK/$SLICE/Common.framework/Common" | sorted)
  [[ "$ACTUAL" == "$DECLARED" ]] || fail "$SLICE contains [ $ACTUAL] but the manifest declares [ $DECLARED]"

  SLICES+=("$SLICE")
  INDEX=$((INDEX + 1))
done
[[ $DEVICE_LIBRARIES -eq 1 ]] || fail "the manifest lists $DEVICE_LIBRARIES device libraries, expected 1"
[[ $SIMULATOR_LIBRARIES -eq 1 ]] || fail "the manifest lists $SIMULATOR_LIBRARIES simulator libraries, expected 1"

if [[ -n "$VERSION" ]]; then
  for SLICE in "${SLICES[@]}"; do
    ACTUAL=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$XCFRAMEWORK/$SLICE/Common.framework/Info.plist")
    [[ "$ACTUAL" == "$VERSION" ]] || fail "$SLICE reports bundle version $ACTUAL, expected $VERSION"
  done
fi

WORK_DIR=$(mktemp -d)
trap 'rm -rf "$WORK_DIR"' EXIT
# BaseCoordinator: a long-standing public type, so the probe resolves a symbol, not just the module.
printf 'import Common\n_ = BaseCoordinator.self\n' > "$WORK_DIR/probe.swift"

for SLICE in "${SLICES[@]}"; do
  INTERFACES=()
  for INTERFACE in "$XCFRAMEWORK/$SLICE"/Common.framework/Modules/Common.swiftmodule/*.swiftinterface; do
    if [[ -f "$INTERFACE" && "$INTERFACE" != *.private.swiftinterface ]]; then INTERFACES+=("$INTERFACE"); fi
  done
  [[ ${#INTERFACES[@]} -gt 0 ]] || fail "$SLICE ships no .swiftinterface (was it built with BUILD_LIBRARY_FOR_DISTRIBUTION=YES?)"

  for INTERFACE in "${INTERFACES[@]}"; do
    TRIPLE=$(basename "$INTERFACE" .swiftinterface)
    # The interface records the target it was built for (e.g. arm64-apple-ios17.0-simulator).
    TARGET=$(sed -n 's/^\/\/ swift-module-flags:.* -target \([^ ]*\).*/\1/p' "$INTERFACE")
    [[ -n "$TARGET" ]] || fail "$TRIPLE: no -target in the interface's swift-module-flags"
    if [[ "$TRIPLE" == *-simulator ]]; then SDK=iphonesimulator; else SDK=iphoneos; fi

    echo "  import Common → $TRIPLE"
    xcrun --sdk "$SDK" swiftc -typecheck \
      -sdk "$(xcrun --sdk "$SDK" --show-sdk-path)" \
      -target "$TARGET" \
      -F "$XCFRAMEWORK/$SLICE" \
      -module-cache-path "$WORK_DIR/ModuleCache" \
      "$WORK_DIR/probe.swift" \
      || fail "import Common does not type-check for $TRIPLE"
  done
done

echo "✅ $XCFRAMEWORK imports on every slice${VERSION:+ and reports version $VERSION}"
