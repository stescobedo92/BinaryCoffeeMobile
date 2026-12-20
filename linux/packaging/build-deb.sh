#!/usr/bin/env bash
# Packages the result of `flutter build linux --release` as dist/*.deb.
# Usage: linux/packaging/build-deb.sh [version]
set -euo pipefail

cd "$(dirname "$0")/../.."

APP=binary-coffee
VERSION=${1:-$(sed -n 's/^version:[[:space:]]*//p' pubspec.yaml | head -n 1 | cut -d+ -f1)}
VERSION=${VERSION:-1.0.0}
ARCH=$(dpkg --print-architecture)
case "$ARCH" in
  amd64) BUNDLE=build/linux/x64/release/bundle ;;
  arm64) BUNDLE=build/linux/arm64/release/bundle ;;
  *) echo "Unsupported architecture: $ARCH" >&2; exit 1 ;;
esac

# Built outside the project: file systems of other systems lose the modes
# that dpkg-deb requires.
ROOT=$(mktemp -d)
trap 'rm -rf "$ROOT"' EXIT
chmod 755 "$ROOT"

install -d "$ROOT/DEBIAN" "$ROOT/usr/lib/$APP" "$ROOT/usr/bin" \
  "$ROOT/usr/share/applications" "$ROOT/usr/share/icons/hicolor/512x512/apps"
cp -R "$BUNDLE"/. "$ROOT/usr/lib/$APP/"
find "$ROOT/usr/lib/$APP" -type d -exec chmod 755 {} +
find "$ROOT/usr/lib/$APP" -type f -exec chmod 644 {} +
chmod 755 "$ROOT/usr/lib/$APP/binary_coffee_mobile"
ln -s "../lib/$APP/binary_coffee_mobile" "$ROOT/usr/bin/$APP"
install -m 644 web/icons/Icon-512.png \
  "$ROOT/usr/share/icons/hicolor/512x512/apps/$APP.png"

cat > "$ROOT/usr/share/applications/$APP.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Binary Coffee
Comment=Read, search and listen to the articles of Binary Coffee
Comment[es]=Lee, busca y escucha los artículos de Binary Coffee
Exec=/usr/lib/$APP/binary_coffee_mobile
Icon=$APP
Categories=Network;News;
DESKTOP

cat > "$ROOT/DEBIAN/control" <<CONTROL
Package: $APP
Version: $VERSION
Section: net
Priority: optional
Architecture: $ARCH
Depends: libgtk-3-0t64 | libgtk-3-0, libsecret-1-0, libmpv2 | libmpv1
Recommends: gnome-keyring | kwalletmanager, speech-dispatcher, xdg-utils
Maintainer: Binary Coffee <website@binary-coffee.dev>
Homepage: https://binarycoffee.dev
Description: Binary Coffee blog reader
 Reads, searches and listens to the articles of binarycoffee.dev, also
 without connection, and plays the Espacio Binario podcast.
CONTROL

mkdir -p dist
dpkg-deb --root-owner-group --build "$ROOT" "dist/${APP}_${VERSION}_${ARCH}.deb"
