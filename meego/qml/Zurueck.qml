import QtQuick 1.1
import com.nokia.meego 1.1

// Tool bar with a back arrow (and optional menu icon).
ToolBarLayout {
    property bool menue: false
    signal menueGeklickt
    ToolIcon { iconId: "toolbar-back"; onClicked: pageStack.pop() }
    ToolIcon { iconId: "toolbar-view-menu"; visible: menue; onClicked: menueGeklickt() }
}
