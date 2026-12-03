# Offline Rail – Interrail/Eurail RailPlanner offline for Sailfish OS and MeeGo Harmattan

Unofficial port of the **offline journey planner** and the **Interrail/Eurail
mobile pass** of the Android app *Interrail/Eurail Rail Planner* to Sailfish
OS (aarch64) and MeeGo Harmattan (Nokia N9/N950).
**Unofficial**: not affiliated with, endorsed or supported by Eurail B.V. or
HaCon. "Interrail", "Eurail" and "Rail Planner" are their trademarks; the
launcher icon is this project's own artwork (`icons/artwork.py`).

## What it does

* **Offline connections across Europe**: station search, connections with
  earlier/later, via, filters as in Rail Planner (direct, max. one change,
  night trains, bikes, no reservation required, pass network only, minimum
  change time), intermediate stops and train facilities. No network needed.
* **Mobile pass**: add your pass with pass number, last name and
  the code Eurail e-mails you; activate the pass, travel days and home
  country trips (each after a confirmation); show barcode and security
  image, also offline.
* **My Trip**: add connections to the pass and check in per train; the
  checked-in trains of the day are shown on the ticket (kept on the phone).

English by default; German can be chosen in the settings (also for dates
and the messages of the pass service). Texts are translated through one
table in `meego/qml/rp.js`, shared by both interfaces.

## How the offline search works

Rail Planner plans offline with HaCon's HAFAS kernel (`libhafas.so`, an
Android/bionic JNI library) and a binary timetable shipped in the APK. This
project contains **neither**. Instead:

* `engine/` loads the unmodified Android library on glibc Linux: a small ELF
  loader (`soloader.c`), bionic→glibc shims (`shims.c`: stdio, ctype,
  pthread object sizes, `sysconf` numbering, ARM EHABI unwinding, `setjmp`)
  and a fake `JNIEnv` (`jni.c`). `main.c` drives the kernel over a line
  protocol (`id TAB command TAB json`) and answers in JSON.
* On first start the app **imports kernel and timetable from your own copy**
  of Rail Planner (`.xapk` or `.apk` in Downloads, about 130 MB unpacked).
  The arm64 package is needed on Sailfish, the armeabi-v7a one on the N9.

The timetable in the app covers the current and the next timetable year;
for a newer one, import a newer Rail Planner.

## Mobile pass

`pass/` (Rust, static musl, own OpenSSL) talks to the mobile pass API the
way the app does without an Eurail account: a guest user in AWS Cognito
(USER_SRP_AUTH, checked against pycognito's reference math), a registered
device, then the REST calls. A pass added here is bound to this phone, like
in the official app.

## Building

* Sailfish: `tools/build-sailfish.sh` (Sailfish SDK with mb2).
* N9/N950: `tools/build-meego.sh` (MADDE GCC 4.4.1 + Harmattan sysroot for
  engine and interface, Rust musl for the pass service) → `.deb`.
* Rust toolchain: `tools/toolchain.sh`. Icons in the Harmattan icon shape:
  `icons/make-icon.py`; `RP_ICON=<your .xapk>` uses Rail Planner's own icon
  for private builds — do not publish those.

Install: Sailfish `pkcon install-local railplanner-*.aarch64.rpm`; N9
`dpkg -i railplanner_*_armel.deb` (developer mode). Then put the Rail
Planner `.xapk` (arm64 for Sailfish, armeabi-v7a for the N9) into Downloads
and import it from the app; the file can be deleted afterwards.

Only aarch64 on Sailfish: the 32-bit kernel in Rail Planner is soft-float
armeabi-v7a, which fits Harmattan but not armv7hl.

## License

GPLv3 for the code in this repository (see COPYING). `engine/jni.h` and
`jni_md.h` are from OpenJDK (GPLv2 with Classpath exception).
