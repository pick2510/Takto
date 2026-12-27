#!/bin/bash
# Adds files to the GitHub release of the app version in app/pubspec.yaml, or creates it.
# Several workflows call it, at the same time too; each brings its own files.
#   GH_TOKEN=... .github/release.sh file...
#
# Never marked "latest": the app finds its offline timetable at
# releases/latest/download/manifest.json, so "latest" must stay the timetable release.
set -euo pipefail
cd "$(dirname "$0")/../app"
version=$(sed -n 's/^version: \([0-9.]*\).*/\1/p' pubspec.yaml)
tag="v$version"
notes=$(mktemp)
# All of "What's New", up to the next heading.
sed -n "/^# What's New/,\$p" store/metadata/en.md | sed '1d;/^# /,$d' > "$notes"
cat >> "$notes" <<EOF

### Downloads

| | File | |
|---|---|---|
| Android | \`Takto-$version.apk\` | |
| Windows | \`Takto-$version-windows-x64-setup.exe\` | Windows warns about an unknown publisher: *More info → Run anyway*. |
| Mac | \`Takto-$version-macos.dmg\` | If the Mac refuses to open it: *System Settings → Privacy & Security → Open Anyway*. |
| Linux | \`Takto-$version-linux-x86_64.AppImage\` | Make it executable, then start it. Updates itself with AppImageUpdate or Gear Lever. |
| Linux | \`Takto-$version-linux-x86_64.tar.gz\` | Unpack it and start \`takto\` in the folder. Needs GTK 3. |
EOF
if ! gh release view "$tag" >/dev/null 2>&1; then
  if gh release create "$tag" "$@" --target "$GITHUB_SHA" --latest=false \
    --title "Takto $version" --notes-file "$notes"; then
    exit 0
  fi
  sleep 20 # another workflow was faster
fi
gh release upload "$tag" "$@" --clobber
gh release edit "$tag" --latest=false --notes-file "$notes"
# The tag follows the code the files were built from.
gh api -X PATCH "repos/$GITHUB_REPOSITORY/git/refs/tags/$tag" -f sha="$GITHUB_SHA" -F force=true >/dev/null
