#!/bin/bash
# Packs build/linux/x64/release/bundle as a tar.gz and an AppImage in build/, with the .zsync file that
# lets AppImageUpdate, Gear Lever and others load only what changed. Needs zsync. Run in app/:
#   linux/packaging/package.sh 1.0.6
set -euo pipefail
version=$1
here=$(cd "$(dirname "$0")" && pwd)
bundle=build/linux/x64/release/bundle
id=io.strebel.takto
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# tar.gz: the program with its icon and menu entry in one folder.
dir="$work/Takto-$version"
cp -r "$bundle" "$dir"
cp "$here/$id.png" "$here/$id.desktop" "$dir/"
tar -C "$work" --owner=0 --group=0 -czf "build/Takto-$version-linux-x86_64.tar.gz" "Takto-$version"

# AppImage: one file to make executable and start.
appdir="$work/Takto.AppDir"
mkdir -p "$appdir/usr/share/icons/hicolor/256x256/apps" "$appdir/usr/share/applications"
cp -r "$bundle" "$appdir/usr/bin"
cp "$here/$id.png" "$appdir/"
cp "$here/$id.png" "$appdir/usr/share/icons/hicolor/256x256/apps/"
cp "$here/$id.desktop" "$appdir/"
cp "$here/$id.desktop" "$appdir/usr/share/applications/"
printf '#!/bin/sh\nexec "$(dirname "$(readlink -f "$0")")/usr/bin/takto" "$@"\n' > "$appdir/AppRun"
chmod +x "$appdir/AppRun"
get() { # url sha256 file
  curl -fsSL --retry 3 -o "$3" "$1"
  echo "$2  $3" | sha256sum -c --quiet
}
get https://github.com/AppImage/appimagetool/releases/download/1.9.0/appimagetool-x86_64.AppImage \
  46fdd785094c7f6e545b61afcfb0f3d98d8eab243f644b4b17698c01d06083d1 "$work/appimagetool"
get https://github.com/AppImage/type2-runtime/releases/download/20251108/runtime-x86_64 \
  2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d "$work/runtime"
chmod +x "$work/appimagetool"
# Every AppImage looks for the newest version at one fixed address: the release `appimage`, which holds
# only the .zsync file (desktop.yml). The usual "gh-releases-zsync|...|latest" doesn't work here, as the
# latest release is always the offline timetable.
releases=https://github.com/pick2510/Takto/releases/download
image="Takto-$version-linux-x86_64.AppImage"
build="$PWD/build"
cd "$work" # appimagetool leaves a .zsync file of its own here
ARCH=x86_64 VERSION=$version ./appimagetool --appimage-extract-and-run --no-appstream \
  --runtime-file runtime -u "zsync|$releases/appimage/Takto-linux-x86_64.AppImage.zsync" "$appdir" "$build/$image"
zsyncmake -u "$releases/v$version/$image" -f "$image" -o "$build/$image.zsync" "$build/$image"
