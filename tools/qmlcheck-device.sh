#!/bin/sh
# Compiles all MeeGo QML pages with the phone's own QML 1 engine (PySide on
# the N9/N950) and prints errors only -- catches Qt 5-only syntax that the
# PC tools accept (e.g. "anchors { ... };" or an object key named "on").
#   tools/qmlcheck-device.sh user@192.168.1.28
set -e
cd "$(dirname "$0")/.."
H=${1:?user@host}
O="-i $HOME/.ssh/qtc_id_rsa -oHostKeyAlgorithms=+ssh-rsa -oPubkeyAcceptedAlgorithms=+ssh-rsa -o LogLevel=ERROR"
ssh $O "$H" 'rm -rf qmlcheck && mkdir -p qmlcheck/qml'
tar cf - -C meego/qml . | ssh $O "$H" 'tar xf - -C qmlcheck/qml'
tar cf - -C tools qmlcheck.py | ssh $O "$H" 'tar xf - -C qmlcheck'
ssh $O "$H" 'cd qmlcheck && DISPLAY=:0 python qmlcheck.py $HOME/qmlcheck/qml 2>&1 | grep -vE "MeegoGraphics|Found |Successfully"; cd && rm -rf qmlcheck'
