#!/bin/zsh
set -euo pipefail
HERE=${0:A:h}
BASE="$HERE/../.."
NAME="Folio"
ID="com.tsubuzaki.AtelierScreenshots.${NAME}.watchkitapp"
DD=${DERIVED_DATA:-/tmp/${NAME}ScreenshotsDD}
[[ $DD == /* && ${DD:A} != / && ${DD:A} != ${BASE:A} && ${DD:A} != ${BASE:A}/* ]] || exit 2
mkdir -p "$DD"
if [[ ${SKIP_BUILD:-0} != 1 ]]; then
    "$HERE/prepare.sh" build
fi
SOURCE="$DD/Build/Products/Debug-watchsimulator/FolioMini.app"
[[ -f "$SOURCE/Info.plist" ]] || { print -u2 "Missing $SOURCE"; exit 1; }
DEST=$(mktemp -d "$DD/Watch.XXXXXX")
APP="$DEST/$NAME.app"
rsync -a --exclude='/PlugIns' --exclude='/Extensions' "$SOURCE/" "$APP/"
plutil -replace CFBundleIdentifier -string "$ID" "$APP/Info.plist"
plutil -insert AtelierScreenshotBuild -bool YES "$APP/Info.plist"
for key in WKCompanionAppBundleIdentifier WKAppBundleIdentifier WKRunsIndependentlyOfCompanionApp CFBundleURLTypes; do
    if plutil -extract "$key" raw "$APP/Info.plist" >/dev/null 2>&1; then
        plutil -remove "$key" "$APP/Info.plist"
    fi
done
plutil -replace WKWatchOnly -bool YES "$APP/Info.plist"

codesign --force --sign - --deep "$APP"
codesign --verify --deep "$APP"
print -r -- "$APP" >"$DD/isolated-watch-path"
