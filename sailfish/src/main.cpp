// RailPlanner offline for Sailfish OS.
//
// Silica interface; journey planning runs in railplanner-engine, a child
// process that loads the HAFAS kernel from the user's own Rail Planner
// package. QML talks to it through "Dienst" (meego/src/Dienst.h, the same
// class as on the N9).

#include <QDir>
#include <QGuiApplication>
#include <QQmlContext>
#include <QQuickView>
#include <QScopedPointer>
#include <QStandardPaths>

#include <sailfishapp.h>

#include "Dienst.h"

int main(int argc, char *argv[])
{
    QScopedPointer<QGuiApplication> app(SailfishApp::application(argc, argv));
    // Same as [X-Sailjail] in the .desktop file: inside the sandbox the app
    // may only write below ~/.local/share/org.smatkovi/railplanner.
    app->setOrganizationName(QStringLiteral("org.smatkovi"));
    app->setApplicationName(QStringLiteral("railplanner"));
    app->setApplicationVersion(QStringLiteral(APP_VERSION));
    const QString daten = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    QDir().mkpath(daten);
    qputenv("RP_DATA", daten.toUtf8());

    Dienst dienst(QStringLiteral(ENGINE));
    // the mobile pass (network) runs in its own process
    Dienst pass(QStringLiteral(PASSDIENST));

    QScopedPointer<QQuickView> view(SailfishApp::createView());
    view->rootContext()->setContextProperty(QStringLiteral("Dienst"), &dienst);
    view->rootContext()->setContextProperty(QStringLiteral("Pass"), &pass);
    view->setSource(SailfishApp::pathTo(QStringLiteral("qml/railplanner.qml")));
    view->show();
    return app->exec();
}
