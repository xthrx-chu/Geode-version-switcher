#!/usr/bin/env bash
set -euo pipefail

FRAMEWORK_SOURCE="${1:?Usage: inject-official-geode.sh <GVSCore.framework> <output-directory>}"
OUTPUT_DIR="${2:?Usage: inject-official-geode.sh <GVSCore.framework> <output-directory>}"
INSERT_DYLIB_BIN="${INSERT_DYLIB_BIN:?INSERT_DYLIB_BIN must point to the insert-dylib executable}"
NEW_BUNDLE_ID="com.xthrx.geode-version-switcher"
RELEASE_API="https://api.github.com/repos/geode-sdk/ios-launcher/releases/latest"

command -v curl >/dev/null
command -v jq >/dev/null
command -v unzip >/dev/null
command -v zip >/dev/null
command -v xcrun >/dev/null
test -x "$INSERT_DYLIB_BIN"
test -s "$FRAMEWORK_SOURCE/GVSCore"
test -s "$FRAMEWORK_SOURCE/Info.plist"

mkdir -p "$OUTPUT_DIR"
WORK_DIR="$(mktemp -d "${RUNNER_TEMP:-/tmp}/gvs-ipa.XXXXXX")"
trap 'rm -rf "$WORK_DIR"' EXIT

RELEASE_JSON="$WORK_DIR/release.json"
curl --fail --silent --show-error --location -H "Accept: application/vnd.github+json" -H "X-GitHub-Api-Version: 2022-11-28" \
  ${GITHUB_TOKEN:+-H "Authorization: Bearer $GITHUB_TOKEN"} "$RELEASE_API" -o "$RELEASE_JSON"
RELEASE_TAG="$(jq -er '.tag_name' "$RELEASE_JSON")"
IPA_URL="$(jq -r '[.assets[] | select(.name | endswith(".ipa"))][0].browser_download_url // empty' "$RELEASE_JSON")"
if [[ -z "$IPA_URL" || "$IPA_URL" == "null" ]]; then
  echo "The latest stable official Geode release ($RELEASE_TAG) has no IPA asset." >&2
  exit 1
fi

SOURCE_IPA="$WORK_DIR/official-geode.ipa"
curl --fail --silent --show-error --location "$IPA_URL" -o "$SOURCE_IPA"
mkdir "$WORK_DIR/unpacked"
unzip -q "$SOURCE_IPA" -d "$WORK_DIR/unpacked"

shopt -s nullglob
APPS=("$WORK_DIR"/unpacked/Payload/*.app)
if [[ ${#APPS[@]} -ne 1 ]]; then
  echo "Expected exactly one app in the official Geode IPA; found ${#APPS[@]}." >&2
  exit 1
fi
APP="${APPS[0]}"
INFO_PLIST="$APP/Info.plist"
EXECUTABLE_NAME="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$INFO_PLIST")"
EXECUTABLE="$APP/$EXECUTABLE_NAME"
test -s "$EXECUTABLE"
xcrun lipo "$EXECUTABLE" -verify_arch arm64

ORIGINAL_BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$INFO_PLIST")"
if [[ "$ORIGINAL_BUNDLE_ID" != "com.geode.launcher" ]]; then
  echo "Unexpected official Geode bundle identifier: $ORIGINAL_BUNDLE_ID" >&2
  exit 1
fi

FRAMEWORKS_DIR="$APP/Frameworks"
mkdir -p "$FRAMEWORKS_DIR"
ditto "$FRAMEWORK_SOURCE" "$FRAMEWORKS_DIR/GVSCore.framework"
xcrun lipo "$FRAMEWORKS_DIR/GVSCore.framework/GVSCore" -verify_arch arm64

LOAD_PATH="@executable_path/Frameworks/GVSCore.framework/GVSCore"
PATCHED_EXECUTABLE="$WORK_DIR/$EXECUTABLE_NAME.patched"
"$INSERT_DYLIB_BIN" --strip-codesig --overwrite --all-yes "$LOAD_PATH" "$EXECUTABLE" "$PATCHED_EXECUTABLE"
test -s "$PATCHED_EXECUTABLE"
mv "$PATCHED_EXECUTABLE" "$EXECUTABLE"
otool -L "$EXECUTABLE" | grep -F "$LOAD_PATH"

/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $NEW_BUNDLE_ID" "$INFO_PLIST"
rm -rf "$APP/_CodeSignature"

ACTUAL_BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$INFO_PLIST")"
test "$ACTUAL_BUNDLE_ID" = "$NEW_BUNDLE_ID"
test -d "$FRAMEWORKS_DIR/GVSCore.framework"
test -s "$FRAMEWORKS_DIR/GVSCore.framework/GVSCore"

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$INFO_PLIST")"
OUTPUT_IPA="$OUTPUT_DIR/GVS-Geode-$RELEASE_TAG-$VERSION.ipa"
rm -f "$OUTPUT_IPA"
(
  cd "$WORK_DIR/unpacked"
  zip -qry "$OUTPUT_IPA" .
)
unzip -tq "$OUTPUT_IPA"
shasum -a 256 "$OUTPUT_IPA" > "$OUTPUT_IPA.sha256"
echo "Created $OUTPUT_IPA"
echo "Source release: $RELEASE_TAG ($IPA_URL)"
echo "Bundle identifier: $ACTUAL_BUNDLE_ID"
