Name:       railplanner

Summary:    Offline train connections for Europe with the Rail Planner timetable (unofficial)
Version:    0.3.11
Release:    1
License:    GPLv3
URL:        https://github.com/smatkovi/railplanner-sfos-meego
Source0:    %{name}-%{version}.tar.bz2
# The HAFAS kernel taken from the Android app exists for arm64 (and for
# soft-float armv7, which only fits Harmattan) -- so aarch64 only.
ExclusiveArch: aarch64
Requires:   sailfishsilica-qt5 >= 0.10.9
Requires:   zlib
BuildRequires:  pkgconfig(sailfishapp) >= 1.0.2
BuildRequires:  pkgconfig(Qt5Core)
BuildRequires:  pkgconfig(Qt5Qml)
BuildRequires:  pkgconfig(Qt5Quick)
BuildRequires:  pkgconfig(zlib)
BuildRequires:  desktop-file-utils

%description
Unofficial offline journey planner for European trains. It runs the HAFAS
kernel and timetable of the Interrail/Eurail Rail Planner Android app,
which are imported once from the user's own copy of the app (.xapk); this
package contains neither. Not affiliated with Eurail B.V. or HaCon.

%prep
%setup -q -n %{name}-%{version}

%build
make -C ../engine CC=gcc CFLAGS="%{optflags}"
%qmake5 railplanner.pro VERSION=%{version}
%make_build

%install
%qmake5_install
install -D -m 755 ../engine/railplanner-engine %{buildroot}/usr/libexec/railplanner/railplanner-engine
# the pass service is a static Rust binary built by tools/build-pass.sh
install -D -m 755 prebuilt/%{_target_cpu}/railplanner-pass %{buildroot}/usr/libexec/railplanner/railplanner-pass
desktop-file-install --delete-original \
  --dir %{buildroot}%{_datadir}/applications \
  %{buildroot}%{_datadir}/applications/*.desktop

%files
%defattr(-,root,root,-)
%{_bindir}/%{name}
%{_datadir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/*/apps/%{name}.png
/usr/libexec/railplanner

%changelog
* Thu Dec 17 2026 Sebastian Matkovich <sebastian.matkovich@gmail.com> - 0.3.11-1
- MeeGo: no more "does this day include a home country trip?" question.
  As in the official app, the outbound/inbound journey is used only when a
  train in the country of residence is checked in; a day activated on the
  pass page never takes one.
- MeeGo: press and hold a future travel day or home country trip on the
  pass page to give it back.
* Tue Dec 15 2026 Sebastian Matkovich <sebastian.matkovich@gmail.com> - 0.3.10-1
- On start, the ticket opens right away when a travel day is active today
  (from the saved pass, also offline); Back leads to the journey planner.
* Tue Dec 15 2026 Sebastian Matkovich <sebastian.matkovich@gmail.com> - 0.3.9-1
- "5 of 5 travel days used" right after the first one: an active pass lists
  all its travel days as slots, only those with a date are used. Undated
  slots are no longer counted or listed.
* Tue Dec 15 2026 Sebastian Matkovich <sebastian.matkovich@gmail.com> - 0.3.8-1
- Ticket showed a blank square: right after an activation the server
  answers the barcode request with a success status and a JSON body
  ("FILE_HAS_NOT_BEEN_GENERATED_YET"), which was cached as the image. Only
  real images are cached now; a bad cached file is fetched again.
* Tue Dec 15 2026 Sebastian Matkovich <sebastian.matkovich@gmail.com> - 0.3.7-1
- Harmattan: confirmation dialogs sent their action as soon as they opened,
  so "Cancel" did nothing and yes/no questions ran both answers. QML 1 does
  not store a function assigned to a variant property, it calls it right
  away (this was also the real cause of the 0.3.5 passport bug). Callbacks
  now live in a per-component JS file (Rueckruf.js, Spaeter.qml).
* Tue Dec 15 2026 Sebastian Matkovich <sebastian.matkovich@gmail.com> - 0.3.6-1
- Harmattan: the passport number never reached the pass service (QML 1
  drops the arguments of a function called from a variant property). The
  number is now stored on the pass in its own step (new "passport"
  command), entered from a signal-based sheet; pass page shows whether it
  is on file.
- Pass service reads the language from settings.json at start, so a
  restarted service answers in German right away.
* Tue Dec 15 2026 Sebastian Matkovich <sebastian.matkovich@gmail.com> - 0.3.5-1
- Pass activation sends the traveller's passport/ID number first
  (PATCH travellers/{id}, as Rail Planner 54.9.1 does); without it the
  server answers HTTP 400 "no passport number provided".
- Activating a travel day on a pass that is not active yet activates the
  pass from that day first.
* Thu Dec 03 2026 Sebastian Matkovich <sebastian.matkovich@gmail.com> - 0.3.4-1
- Travel day activation sends changePass=true like the official app
  (checked against Rail Planner 54.9.1: dates ISO, image headers, separate
  pass activation).

* Thu Dec 03 2026 Sebastian Matkovich <sebastian.matkovich@gmail.com> - 0.3.3-1
- 2G: no automatic pass refresh when the saved state is younger than 6 h,
  ticket images fetched right after an activation, longer timeouts, one
  retry of reads on a dropped connection.

* Thu Dec 03 2026 Sebastian Matkovich <sebastian.matkovich@gmail.com> - 0.3.2-1
- Outbound/inbound journeys as in the official app: asked when activating a
  travel day, and on check-in for trains in the country of residence;
  their number comes from Eurail (no fixed "two").

* Thu Dec 03 2026 Sebastian Matkovich <sebastian.matkovich@gmail.com> - 0.3.1-1
- N9: connection details and My trips did not open (QML 1 syntax), virtual
  keyboard missing when started without the session bus address.

* Thu Dec 03 2026 Sebastian Matkovich <sebastian.matkovich@gmail.com> - 0.3.0-1
- English interface by default, German selectable in the settings (also
  for the messages of the pass service and dates).

* Thu Dec 03 2026 Sebastian Matkovich <sebastian.matkovich@gmail.com> - 0.2.1-1
- Own launcher icon and display name "Offline Rail" (no Eurail artwork in
  the packages; RP_ICON=<xapk> builds the original icon for private use).

* Thu Dec 03 2026 Sebastian Matkovich <sebastian.matkovich@gmail.com> - 0.2.0-1
- My Trip: add connections to the pass, check in per train (offers to
  activate the travel day), checked-in trains shown on the ticket.
- MeeGo Harmattan version (N9/N950) with search, import and mobile pass.

* Thu Dec 03 2026 Sebastian Matkovich <sebastian.matkovich@gmail.com> - 0.1.0-1
- First version: offline station search and connections (earlier/later,
  via, filters as in Rail Planner), import from the user's .xapk.
- Mobile pass: add a pass (guest login, e-mail code), activate it, travel
  days and home country trips, barcode and security image offline.
