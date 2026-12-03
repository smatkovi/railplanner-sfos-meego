#!/bin/sh
# Builds the Sailfish RPM (aarch64) into build/.
#
#   tools/build-sailfish.sh [path/to/RailPlanner.xapk]
#
# The .xapk only provides the launcher icon artwork (see icons/make-icon.py).
set -e
cd "$(dirname "$0")/.."
ROOT=$(pwd)
SDK=${SFOS_SDK:-/srv/sailfishos/sdks/sfossdk/sdk-chroot}
TARGET=${SFOS_TARGET:-SailfishOS-5.1.0.11}
XAPK=${1:-$(ls -t "$HOME"/Downloads/*ail*lanner*.xapk 2>/dev/null | head -1)}
VERSION=$(sed -n 's/^Version: *//p' sailfish/rpm/railplanner.spec | head -1)
mkdir -p build
[ -n "$XAPK" ] && python3 icons/make-icon.py "$XAPK"
sh tools/build-pass.sh aarch64
make -C engine clean
( cd sailfish && rm -rf Makefile* .qmake.stash *.o moc_* railplanner installroot RPMS )
echo "== mb2 $TARGET-aarch64"
"$SDK" bash -c "cd '$ROOT/sailfish' && mb2 --no-fix-version -t '$TARGET-aarch64' build" > build/mb2-aarch64.log 2>&1 || {
    tail -30 build/mb2-aarch64.log >&2; exit 1; }
cp "sailfish/RPMS/railplanner-$VERSION-1.aarch64.rpm" build/
( cd sailfish && rm -rf Makefile* .qmake.stash *.o moc_* railplanner installroot RPMS )
make -C engine clean
echo "== build/railplanner-$VERSION-1.aarch64.rpm"
