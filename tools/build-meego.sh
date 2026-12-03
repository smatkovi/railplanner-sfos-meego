#!/bin/sh
# Builds everything for the N9/N950 into build/meego/ and packs the .deb:
#   railplanner          interface (Qt 4.7, QML 1, Harmattan components)
#   railplanner-engine   HAFAS driver (C, MADDE GCC 4.4.1)
#   railplanner-pass     mobile pass (Rust, static musl, armel soft-float)
#
#   tools/build-meego.sh [RailPlanner.xapk]   (xapk: icon artwork only)
set -e
cd "$(dirname "$0")/.."
ROOT=$(pwd)
VERSION=$(sed -n 's/^Version: *//p' sailfish/rpm/railplanner.spec | head -1)
XAPK=${1:-$(ls -t "$HOME"/Downloads/*ail*lanner*.xapk 2>/dev/null | head -1)}
mkdir -p build/meego
[ -n "$XAPK" ] && python3 icons/make-icon.py "$XAPK"

MADDE=${MADDE:-$HOME/QtSDK/Madde}
TC=$MADDE/toolchains/arm-2009q3-67-arm-none-linux-gnueabi-x86_64-unknown-linux-gnu/arm-2009q3-67/bin/arm-none-linux-gnueabi
SYSROOT=${SYSROOT:-$MADDE/sysroots/harmattan_sysroot_10.2011.34-1_slim}
MOC=${MOC:-$HOME/QtSDK/Simulator/Qt/gcc/bin/moc}

make -C engine clean
make -C engine CC="$TC-gcc --sysroot=$SYSROOT" CFLAGS="-O2 -w"
cp engine/railplanner-engine build/meego/
"$TC-strip" build/meego/railplanner-engine
make -C engine clean

sh tools/build-pass.sh meego

QTINC=$SYSROOT/usr/include/qt4
CXXFLAGS="--sysroot=$SYSROOT -O2 -Wall -DQT_NO_DEBUG -I$QTINC"
for m in QtCore QtGui QtDeclarative; do CXXFLAGS="$CXXFLAGS -I$QTINC/$m"; done
OBJ=/tmp/rp-meego-obj
mkdir -p "$OBJ"
"$MOC" meego/src/Dienst.h -o "$OBJ/moc_Dienst.cpp"
OBJS=""
for q in meego/main.cpp meego/src/Dienst.cpp "$OBJ/moc_Dienst.cpp"; do
    o="$OBJ/$(basename "$q" .cpp).o"
    "$TC-g++" $CXXFLAGS -I"$ROOT/meego" -c "$q" -o "$o"
    OBJS="$OBJS $o"
done
"$TC-g++" --sysroot=$SYSROOT -Wl,-O1 -Wl,--as-needed -s -L$SYSROOT/usr/lib -o build/meego/railplanner $OBJS \
    -lQtDeclarative -lQtGui -lQtCore -lpthread
sh meego/build-deb.sh "$VERSION"
