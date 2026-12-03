.pragma library
// Helpers shared by the Sailfish (Qt 5) and Harmattan (Qt 4.7) interfaces.
// Plain ES5, no Qt imports.

function zwei(n) { return (n < 10 ? "0" : "") + n }

// The kernel's station names are upper case with the country in brackets:
// "WIEN HBF (Austria)". Split and soften the case; abbreviations without a
// vowel (SBB, CDG, TGV ...) stay upper case.
function teile(name) {
    var s = String(name || ""), land = ""
    var m = s.match(/^(.*?)\s*\(([^()]*)\)\s*$/)
    if (m) { s = m[1]; land = m[2] }
    return { name: weich(s), land: land }
}
function weich(s) {
    return s.replace(/[A-Za-zÀ-ÿ]+/g, function (w) {
        if (w.length <= 4 && !/[AEIOUYÄÖÜ]/i.test(w))
            return w.toUpperCase()
        return w.charAt(0).toUpperCase() + w.substr(1).toLowerCase()
    })
}
function ortName(loc) { return loc ? teile(loc.name).name : "" }
function ortLand(loc) { return loc ? teile(loc.name).land : "" }

// [h, m, tagesversatz] -> "9:28" (+1 shown separately)
function zeit(t) {
    if (!t) return ""
    return t[0] + ":" + zwei(t[1])
}
function plusTag(t) { return t && t[2] > 0 ? "+" + t[2] : "" }
function minuten(t) { return t ? t[2] * 1440 + t[0] * 60 + t[1] : 0 }
function dauer(min) {
    if (min < 60) return min + " min"
    return Math.floor(min / 60) + " h " + zwei(min % 60)
}

// Abfahrt und Ankunft einer ganzen Verbindung
function abfahrt(c) { var s = c.sections[0]; return s.dep.dep || s.dep.arr }
function ankunft(c) { var s = c.sections[c.sections.length - 1]; return s.arr.arr || s.arr.dep }
function gesamt(c) { return minuten(ankunft(c)) - minuten(abfahrt(c)) }
function fahrten(c) {
    var l = []
    for (var i = 0; i < c.sections.length; ++i)
        if (c.sections[i].train !== undefined) l.push(c.sections[i])
    return l
}
function umstiege(c) { return Math.max(0, fahrten(c).length - 1) }
function zuege(c) {
    var f = fahrten(c), l = []
    for (var i = 0; i < f.length; ++i) l.push(zugName(f[i].train))
    return l.join(" · ")
}
// "RJX 162" / "SUB90697" -> spaces normalised
function zugName(t) {
    var s = String(t || "").replace(/\s+/g, " ").replace(/^\s+|\s+$/g, "")
    var m = s.match(/^([A-Za-z]+)\s*(\d+)$/)
    return m ? m[1] + " " + m[2] : s
}
function datumText(d) { // [Tag, Monat, Jahr]
    if (!d) return ""
    var tage = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"]
    var x = new Date(d[2], d[1] - 1, d[0])
    return tage[x.getDay()] + ", " + d[0] + "." + d[1] + "." + d[2]
}
function datumKern(dt) { // JS Date -> "ddMMyyyy"
    return zwei(dt.getDate()) + zwei(dt.getMonth() + 1) + dt.getFullYear()
}
function zeitKern(dt) { return zwei(dt.getHours()) + zwei(dt.getMinutes()) }
function datumKurz(dt) {
    var tage = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"]
    return tage[dt.getDay()] + " " + dt.getDate() + "." + (dt.getMonth() + 1) + "." + dt.getFullYear()
}
function isoNachDatum(s) { // "2026-12-12" -> "12.12.2026"
    var m = String(s || "").match(/^(\d+)-(\d+)-(\d+)$/)
    return m ? parseInt(m[3], 10) + "." + parseInt(m[2], 10) + "." + m[1] : s
}

function fehlerText(t) {
    var s = String(t || "")
    var tab = {
        "date outside the timetable period": "Das Datum liegt außerhalb des Fahrplans.",
        "no timetable imported": "Noch kein Fahrplan importiert.",
        "cannot load libhafas.so": "Die HAFAS-Engine lässt sich nicht laden.",
        "the HAFAS kernel did not accept the timetable": "Die HAFAS-Engine hat den Fahrplan abgelehnt.",
        "from, to and date are required": "Von, Nach und Datum fehlen."
    }
    if (tab[s]) return tab[s]
    var m = s.match(/^this package is the (\S+) variant; this phone needs (\S+)$/)
    if (m) return "Das ist die " + m[1] + "-Fassung der App; dieses Telefon braucht " + m[2] + "."
    return s === "" ? "Unbekannter Fehler" : s
}
