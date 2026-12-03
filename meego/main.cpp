// RailPlanner offline for MeeGo Harmattan (Nokia N9/N950).
//
// QML 1 with the Harmattan components. Two child processes, both reached
// through Dienst (src/Dienst.h): railplanner-engine (the HAFAS kernel from
// the user's own Rail Planner package, offline) and railplanner-pass (the
// Interrail/Eurail mobile pass, Rust with its own TLS -- Qt 4.7 on the
// phone cannot do TLS 1.2).

#include <QApplication>
#include <QDeclarativeContext>
#include <QDeclarativeEngine>
#include <QDeclarativeView>
#include <QDir>
#include <QFileInfo>
#include <QInputContext>
#include <QInputContextFactory>

#include "src/Dienst.h"

int main(int argc, char *argv[])
{
    QApplication app(argc, argv);
    // without it the virtual keyboard stays away once the N950's slider is closed
    if (QInputContext *ic = QInputContextFactory::create(QLatin1String("MInputContext"), &app))
        app.setInputContext(ic);
    app.setApplicationName(QLatin1String("railplanner"));
    app.setOrganizationName(QLatin1String("railplanner"));

    // timetable (~130 MB) and pass data under ~/.local/share/railplanner
    const QString daten = QDir::homePath() + QLatin1String("/.local/share/railplanner");
    QDir().mkpath(daten);
    qputenv("RP_DATA", daten.toUtf8());

    // /opt/railplanner/bin/railplanner -> /opt/railplanner
    const QString wurzel = QDir(QFileInfo(QCoreApplication::applicationFilePath())
                                .absolutePath() + QLatin1String("/..")).absolutePath();
    Dienst dienst(wurzel + QLatin1String("/bin/railplanner-engine"));
    Dienst pass(wurzel + QLatin1String("/bin/railplanner-pass"));

    QDeclarativeView view;
    view.engine()->rootContext()->setContextProperty(QLatin1String("Dienst"), &dienst);
    view.engine()->rootContext()->setContextProperty(QLatin1String("Pass"), &pass);
    view.setResizeMode(QDeclarativeView::SizeRootObjectToView);
    view.setSource(QUrl::fromLocalFile(wurzel + QLatin1String("/qml/main.qml")));
    view.showFullScreen();
    return app.exec();
}
