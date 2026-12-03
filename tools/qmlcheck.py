# Compile every QML file with the phone's QML 1 engine; print errors only.
import sys, os, glob
from PySide.QtGui import QApplication
from PySide.QtDeclarative import QDeclarativeEngine, QDeclarativeComponent
from PySide.QtCore import QUrl
app = QApplication(sys.argv)
eng = QDeclarativeEngine()
bad = 0
for f in sorted(glob.glob(sys.argv[1] + "/*.qml")):
    c = QDeclarativeComponent(eng, QUrl.fromLocalFile(f))
    while c.isLoading():
        app.processEvents()
    if c.isError():
        bad += 1
        for e in c.errors():
            print("%s:%d %s" % (os.path.basename(f), e.line(), e.description()))
print("checked, files with errors: %d" % bad)
