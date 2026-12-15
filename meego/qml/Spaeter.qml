import QtQuick 1.1
import "Rueckruf.js" as Rk

// Runs a function a moment later (a QueryDialog cannot reopen while it is
// still closing).  spaeter.nach(function () { ... })
Timer {
    id: t
    interval: 350
    function nach(f) {
        Rk.ja = f
        t.restart()
    }
    onTriggered: {
        var f = Rk.ja
        Rk.ja = null
        if (f) f()
    }
}
