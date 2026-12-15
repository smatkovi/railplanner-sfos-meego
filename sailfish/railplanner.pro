# RailPlanner offline for Sailfish OS: the interface. The engine (C) is built
# by the spec from ../engine.
TARGET = railplanner

CONFIG += sailfishapp c++11

isEmpty(VERSION) {
    VERSION = 0.3.10
}
DEFINES += APP_VERSION=\\\"$$VERSION\\\"
DEFINES += ENGINE=\\\"/usr/libexec/railplanner/railplanner-engine\\\"
DEFINES += PASSDIENST=\\\"/usr/libexec/railplanner/railplanner-pass\\\"

INCLUDEPATH += ../meego/src
SOURCES += src/main.cpp ../meego/src/Dienst.cpp
HEADERS += ../meego/src/Dienst.h

rpjs.files = ../meego/qml/rp.js
rpjs.path = /usr/share/railplanner/qml
INSTALLS += rpjs

SAILFISHAPP_ICONS = 86x86 108x108 128x128 172x172

OTHER_FILES += rpm/railplanner.spec railplanner.desktop
