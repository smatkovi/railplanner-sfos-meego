#!/bin/sh
# Packs interface, engine, pass service and QML as a Harmattan .deb.
#   meego/build-deb.sh <version>   -> build/railplanner_<version>_armel.deb
set -e
cd "$(dirname "$0")/.."
VERSION=$1
STAGE=build/stage-meego
rm -rf "$STAGE"
for b in railplanner railplanner-engine railplanner-pass; do
    [ -x build/meego/$b ] || { echo "build/meego/$b missing -- run tools/build-meego.sh" >&2; exit 1; }
done
mkdir -p "$STAGE/opt/railplanner/bin" "$STAGE/opt/railplanner/qml" "$STAGE/usr/share/applications" \
         "$STAGE/usr/share/icons/hicolor/80x80/apps" "$STAGE/DEBIAN"
cp build/meego/railplanner build/meego/railplanner-engine build/meego/railplanner-pass "$STAGE/opt/railplanner/bin/"
chmod 755 "$STAGE/opt/railplanner/bin/"*
cp meego/qml/*.qml meego/qml/*.js "$STAGE/opt/railplanner/qml/"
cp meego/railplanner.desktop "$STAGE/usr/share/applications/"
cp meego/postinst meego/prerm "$STAGE/DEBIAN/"
chmod 755 "$STAGE/DEBIAN/postinst" "$STAGE/DEBIAN/prerm"
cp meego/icons/railplanner-80.png "$STAGE/usr/share/icons/hicolor/80x80/apps/railplanner.png"
VERSION="$VERSION" STAGE="$STAGE" python3 - <<'PY'
import base64, io, os, textwrap
icon = base64.b64encode(open("meego/icons/railplanner-64.png", "rb").read()).decode("ascii")
text = io.open("meego/control.in", encoding="utf-8").read()
text = text.replace("@VERSION@", os.environ["VERSION"])
# base64 lines need a leading space, otherwise the package manager shows no icon
text = text.replace("@ICON@", "\n".join(" " + z for z in textwrap.wrap(icon, 76)))
io.open(os.environ["STAGE"] + "/DEBIAN/control", "w", encoding="utf-8").write(text)
PY
python3 meego/mkdeb.py "$STAGE" "build/railplanner_${VERSION}_armel.deb"
