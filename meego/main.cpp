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
#include <QFile>
#include <QStringList>

#include "src/Dienst.h"

// Harmattan writes the session bus address here. A process started over ssh
// does not inherit it -- without it the input context cannot reach the
// keyboard (meego-im-uiserver), so the virtual keyboard never appears.
// (Taken from wegfinder-sfos-meego.)
static void sitzungsBusSetzen()
{
    if (!qgetenv("DBUS_SESSION_BUS_ADDRESS").isEmpty())
        return;
    QFile f(QLatin1String("/tmp/session_bus_address.user"));
    if (!f.open(QIODevice::ReadOnly))
        return;
    const QStringList zeilen = QString::fromLatin1(f.readAll()).split(QLatin1Char('\n'));
    for (int i = 0; i < zeilen.size(); ++i) {
        const QString z = zeilen.at(i);
        const int p = z.indexOf(QLatin1String("DBUS_SESSION_BUS_ADDRESS="));
        if (p < 0)
            continue;
        QString wert = z.mid(p + 25).trimmed();
        if (wert.endsWith(QLatin1Char(';')))
            wert.chop(1);
        if (wert.length() > 1 && (wert.at(0) == QLatin1Char('"') || wert.at(0) == QLatin1Char('\''))
                && wert.at(wert.length() - 1) == wert.at(0))
            wert = wert.mid(1, wert.length() - 2);
        if (!wert.isEmpty())
            qputenv("DBUS_SESSION_BUS_ADDRESS", wert.toLatin1());
        return;
    }
}

int main(int argc, char *argv[])
{
    sitzungsBusSetzen();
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
