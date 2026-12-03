# RailPlanner offline for Sailfish OS (and MeeGo Harmattan)

Unofficial port of the **offline journey planner** and the **Interrail/Eurail
mobile pass** of the Android app *Interrail/Eurail Rail Planner* to Sailfish
OS (aarch64). A MeeGo Harmattan (Nokia N9/N950) interface is in progress.
Not affiliated with Eurail B.V. or HaCon.

## What it does

* **Offline connections across Europe**: station search, connections with
  earlier/later, via, filters as in Rail Planner (direct, max. one change,
  night trains, bikes, no reservation required, pass network only, minimum
  change time), intermediate stops and train facilities. No network needed.
* **Mobile pass** (Sailfish): add your pass with pass number, last name and
  the code Eurail e-mails you; activate the pass, travel days and home
  country trips (each after a confirmation); show barcode and security
  image, also offline.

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

* Sailfish: `tools/build-sailfish.sh [RailPlanner.xapk]` (Sailfish SDK with
  mb2; the `.xapk` only provides the launcher icon artwork, cut to the
  Harmattan icon shape by `icons/make-icon.py`). Rust toolchain:
  `tools/toolchain.sh`.
* Engine alone, e.g. for the N9: `make -C engine CC=...` against the
  Harmattan sysroot (MADDE GCC 4.4.1).

Only aarch64 on Sailfish: the 32-bit kernel in Rail Planner is soft-float
armeabi-v7a, which fits Harmattan but not armv7hl.

## License

GPLv3 for the code in this repository (see COPYING). `engine/jni.h` and
`jni_md.h` are from OpenJDK (GPLv2 with Classpath exception).
