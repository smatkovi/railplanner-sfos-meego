// railplanner-engine: offline journey planning with the HAFAS kernel shipped
// in the Interrail/Eurail Rail Planner Android app (libhafas.so + timetable).
//
// Neither the kernel nor the timetable are part of this program. The
// "import" command extracts both from the user's own copy of the app
// (.xapk or .apk) into the data directory.
//
// Child-process protocol, one line per request/reply (same as the UI's Dienst):
//   in:  <id> TAB <command> TAB <json object>
//   out: <id> TAB <1|0> TAB <json>      (0: json is an error string)
//
// Commands: status, import {path}, init, search {q}, route {...}, later, earlier
#define _GNU_SOURCE
#include <ctype.h>
#include <dirent.h>
#include <errno.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>
#include "soloader.h"
#include "fakejni.h"
#include "unzip.h"

#if defined(__aarch64__)
#define ABI "arm64-v8a"
#else
#define ABI "armeabi-v7a"
#endif

static char datadir[1024];
static so_module *M;
static JNIEnv *E;
static int ready;
typedef long long L;

// ---------------------------------------------------------------- output
static char *ob; static size_t on, oc;
static void out(const char *fmt, ...) {
    va_list ap; va_start(ap, fmt);
    char tmp[2048]; int n = vsnprintf(tmp, sizeof tmp, fmt, ap); va_end(ap);
    if (n >= (int)sizeof tmp) n = sizeof tmp - 1;
    if (on + n + 1 > oc) { oc = (on + n + 1) * 2; ob = realloc(ob, oc); }
    memcpy(ob + on, tmp, n + 1); on += n;
}
static void outs(const char *s) {
    out("\"");
    for (; s && *s; s++) {
        unsigned char c = *s;
        if (c == '"' || c == '\\') out("\\%c", c);
        else if (c < 0x20) out("\\u%04x", c);
        else out("%c", c);
    }
    out("\"");
}
static int fail(const char *msg) { on = 0; out(""); outs(msg); return 0; }

// ---------------------------------------------------------------- json in
// Only flat objects with string, number and boolean values are needed.
static const char *jfind(const char *j, const char *key) {
    size_t kl = strlen(key);
    for (const char *p = j; (p = strchr(p, '"')); ) {
        if (!strncmp(p + 1, key, kl) && p[kl + 1] == '"') {
            p += kl + 2;
            while (*p == ' ' || *p == ':') p++;
            return p;
        }
        // skip this string
        for (p++; *p && *p != '"'; p++) if (*p == '\\' && p[1]) p++;
        if (*p) p++;
    }
    return NULL;
}
static L jnum(const char *j, const char *key, L def) {
    const char *p = jfind(j, key);
    if (!p) return def;
    if (*p == 't') return 1;
    if (*p == 'f' || *p == 'n') return 0;
    if (*p == '"') p++;
    return strtoll(p, NULL, 10);
}
static char *jstr(const char *j, const char *key) {
    const char *p = jfind(j, key);
    if (!p || *p != '"') return strdup("");
    char *r = malloc(strlen(p) + 1), *w = r;
    for (p++; *p && *p != '"'; p++) {
        if (*p == '\\' && p[1]) {
            p++;
            if (*p == 'n') *w++ = '\n';
            else if (*p == 't') *w++ = '\t';
            else if (*p == 'u') { // BMP escape -> UTF-8
                unsigned c = strtoul((char[]){p[1], p[2], p[3], p[4], 0}, NULL, 16); p += 4;
                if (c < 0x80) *w++ = c;
                else if (c < 0x800) { *w++ = 0xc0 | c >> 6; *w++ = 0x80 | (c & 63); }
                else { *w++ = 0xe0 | c >> 12; *w++ = 0x80 | ((c >> 6) & 63); *w++ = 0x80 | (c & 63); }
            } else *w++ = *p;
        } else *w++ = *p;
    }
    *w = 0;
    return r;
}

// ---------------------------------------------------------------- kernel calls
static void *fn(const char *cls, const char *m) {
    char n[256];
    snprintf(n, sizeof n, "Java_de_hafas_jni_%s__1_1%s", cls, m);
    void *p = so_sym(M, n);
    if (!p) { fprintf(stderr, "engine: missing %s\n", n); exit(2); }
    return p;
}
#define CALL(ret, cls, m, ...) ((ret(*)())fn(cls, m))(E, (void *)0, __VA_ARGS__)
#define NEW(cls, m, ...) ((L(*)())fn(cls, m))(E, (void *)0, __VA_ARGS__)

static char *hstr(L h, int idx) {
    if (!h) return strdup("");
    jstring s = CALL(jstring, "HLibString", "m7", h, idx);
    char *r = strdup(fakejni_cstr(s) ? fakejni_cstr(s) : "");
    fakejni_free(s);
    return r;
}
static L hnew(const char *s) { jstring j = fakejni_str(s); L r = NEW("HLibString", "c1", j, 2); fakejni_free(j); return r; }

// Latin-1 from the kernel? It hands out UTF-8 via GetStringUTF*; names are ASCII anyway.
static void loc_json(L loc) {
    char *name = hstr(CALL(L, "HLibLocation", "m14", loc), 0);
    L id = CALL(L, "HLibLocation", "m16", loc);
    L x = CALL(L, "HLibLocation", "m12", loc), y = CALL(L, "HLibLocation", "m13", loc);
    out("{\"id\":%lld,\"name\":", id); outs(name);
    out(",\"lat\":%.6f,\"lon\":%.6f}", y / 1e6, x / 1e6);
    free(name);
}
static void time_json(const char *key, L t) {
    int h = t ? CALL(int, "HLibTime", "m5", t) : -1;
    if (h < 0) { out("\"%s\":null", key); return; }
    out("\"%s\":[%d,%d,%d]", key, h, CALL(int, "HLibTime", "m6", t), CALL(int, "HLibTime", "m4", t));
}
static void stop_json(L st) {
    out("{\"loc\":"); loc_json(CALL(L, "HLibBasicStop", "m6", st));
    out(","); time_json("arr", CALL(L, "HLibBasicStop", "m8", st, 0));
    out(","); time_json("dep", CALL(L, "HLibBasicStop", "m8", st, 1));
    out("}");
}

static void result_json(void) {
    L res = CALL(L, "HLibHafasKernel", "m11", 0LL);
    int n = res ? CALL(int, "HLibConnectionResult", "m5", res) : 0;
    out("{\"connections\":[");
    for (int i = 0; i < n; i++) {
        L con = CALL(L, "HLibConnectionResult", "m4", res, i);
        if (i) out(",");
        L d = CALL(L, "HLibConnection", "m11", con);
        out("{\"date\":[%d,%d,%d],\"sections\":[",
            d ? CALL(int, "HLibDate", "m5", d) : 0, d ? CALL(int, "HLibDate", "m6", d) : 0,
            d ? CALL(int, "HLibDate", "m7", d) : 0);
        int ns = CALL(int, "HLibConnection", "m14", con);
        for (int s = 0; s < ns; s++) {
            L sec = CALL(L, "HLibConnection", "m13", con, s);
            if (s) out(",");
            out("{\"type\":%d,\"dep\":", CALL(int, "HLibConSection", "m6", sec));
            stop_json(CALL(L, "HLibConSection", "m9", sec));
            out(",\"arr\":"); stop_json(CALL(L, "HLibConSection", "m10", sec));
            out(","); time_json("dur", CALL(L, "HLibConSection", "m11", sec));
            L th = CALL(L, "HLibConSection", "m15", sec);
            if (th && (CALL(int, "HLibTrainHandle", "m3", th) & 0xff)) {
                L tr = NEW("HLibTrain", "c2", th);
                char *name = hstr(CALL(L, "HLibTrain", "m9", tr, 0, 0), 0);
                char *adm = hstr(CALL(L, "HLibTrain", "m12", tr, 0), 0);
                out(",\"train\":"); outs(name); out(",\"admin\":"); outs(adm);
                out(",\"product\":%d", CALL(int, "HLibTrain", "m5", tr, -1, -1));
                int na = CALL(int, "HLibTrain", "m20", tr);
                out(",\"attrs\":[");
                for (int a = 0, k = 0; a < na; a++) {
                    char *code = hstr(CALL(L, "HLibTrain", "m21", tr, a), 0);
                    char *txt = hstr(CALL(L, "HLibTrain", "m22", tr, a), 0);
                    if (*txt) { if (k++) out(","); out("["); outs(code); out(","); outs(txt); out("]"); }
                    free(code); free(txt);
                }
                out("]");
                free(name); free(adm);
            }
            int np = CALL(int, "HLibConSection", "m14", sec);
            out(",\"stops\":[");
            for (int p = 0; p < np; p++) {
                if (p) out(",");
                stop_json(CALL(L, "HLibConSection", "m13", sec, p));
            }
            out("]}");
        }
        out("]}");
    }
    out("]}");
}

// ---------------------------------------------------------------- data dir
static void pathf(char *buf, size_t n, const char *fmt, ...) {
    va_list ap; va_start(ap, fmt);
    int k = snprintf(buf, n, "%s/", datadir);
    vsnprintf(buf + k, n - k, fmt, ap); va_end(ap);
}
static int exists(const char *p) { struct stat st; return stat(p, &st) == 0; }
static int have_data(void) {
    char a[1200], b[1200], c[1200];
    pathf(a, sizeof a, "lib/libhafas.so"); pathf(b, sizeof b, "hafas/plan/planini"); pathf(c, sizeof c, "hafas/pooldir");
    return exists(a) && exists(b) && exists(c);
}
// "begin=2025-12-14" / "end=..." from planini
static void plan_period(const char *sub, char *begin, char *end) {
    char p[1200]; pathf(p, sizeof p, "hafas/%s/planini", sub);
    *begin = *end = 0;
    FILE *f = fopen(p, "r"); if (!f) return;
    char line[256]; int inper = 0;
    while (fgets(line, sizeof line, f)) {
        if (line[0] == '[') inper = strstr(line, "timetable.period") != NULL;
        else if (inper && !strncmp(line, "begin=", 6)) sscanf(line + 6, "%15s", begin);
        else if (inper && !strncmp(line, "end=", 4)) sscanf(line + 4, "%15s", end);
    }
    fclose(f);
}

static void find_candidates(void) {
    const char *home = getenv("HOME");
    const char *dirs[] = {"Downloads", "MyDocs/Downloads", "Documents", "MyDocs", NULL};
    int k = 0;
    out("\"candidates\":[");
    for (int i = 0; dirs[i]; i++) {
        char d[1024]; snprintf(d, sizeof d, "%s/%s", home ? home : "", dirs[i]);
        DIR *dh = opendir(d); if (!dh) continue;
        struct dirent *e;
        while ((e = readdir(dh))) {
            const char *n = e->d_name; size_t l = strlen(n);
            if (l < 5) continue;
            if (strcasecmp(n + l - 5, ".xapk") && strcasecmp(n + l - 4, ".apk")) continue;
            char lower[512]; size_t j;
            for (j = 0; j < l && j < sizeof lower - 1; j++) lower[j] = tolower((unsigned char)n[j]);
            lower[j] = 0;
            if (!strstr(lower, "rail") && !strstr(lower, "eurail")) continue;
            if (k++) out(",");
            char full[1600]; snprintf(full, sizeof full, "%s/%s", d, n); outs(full);
        }
        closedir(dh);
    }
    out("]");
}

static void cmd_status(void) {
    char b1[16], e1[16], b2[16], e2[16];
    plan_period("plan", b1, e1); plan_period("plan.next", b2, e2);
    out("{\"data\":%s,\"ready\":%s,\"abi\":\"" ABI "\",\"dir\":", have_data() ? "true" : "false", ready ? "true" : "false");
    outs(datadir);
    out(",\"periods\":[[\"%s\",\"%s\"],[\"%s\",\"%s\"]],", b1, e1, b2, e2);
    find_candidates();
    out("}");
}

static int cmd_import(const char *json) {
    char *path = jstr(json, "path");
    char err[512] = "";
    int files = rp_import(path, ABI, datadir, err, sizeof err);
    free(path);
    if (files < 0) return fail(err);
    out("{\"files\":%d}", files);
    return 1;
}

static int cmd_init(void) {
    if (ready) { out("{\"ready\":true}"); return 1; }
    if (!have_data()) return fail("no timetable imported");
    char lib[1200], dir[1200];
    pathf(lib, sizeof lib, "lib/libhafas.so"); pathf(dir, sizeof dir, "hafas");
    // The kernel writes realtime.log etc. into the working directory.
    if (chdir(datadir)) {}
    // The kernel prints its loading progress on stdout -- keep our channel clean.
    fflush(stdout);
    int saved = dup(1); dup2(2, 1);
    M = so_load(lib);
    if (M) {
        E = fakejni_env();
        jstring d = fakejni_str(dir);
        CALL(int, "HLibHafasKernel", "m7", 0LL, d);
        ready = CALL(int, "HLibHafasKernel", "m8", 0LL, 1, 0) & 0xff;
    }
    fflush(stdout); dup2(saved, 1); close(saved);
    if (!M) return fail("cannot load libhafas.so");
    if (!ready) return fail("the HAFAS kernel did not accept the timetable");
    char *ver = hstr(CALL(L, "HLibHafasKernel", "m1", 0LL), -2);
    out("{\"ready\":true,\"version\":"); outs(ver); out("}");
    free(ver);
    return 1;
}

static int cmd_search(const char *json) {
    char *q = jstr(json, "q");
    L hs = hnew(q);
    free(q);
    CALL(int, "HLibNGramSearch", "m0", 0LL, hs, 0);
    L n = CALL(L, "HLibNGramSearch", "m2", 0LL);
    int max = (int)jnum(json, "max", 25);
    out("{\"stations\":[");
    L seen[64]; int ns = 0;
    for (L i = 0; i < n && ns < max && ns < 64; i++) {
        L loc = CALL(L, "HLibNGramSearch", "m3", 0LL, i);
        L id = CALL(L, "HLibLocation", "m16", loc);
        int dup_ = 0;
        for (int k = 0; k < ns; k++) if (seen[k] == id) dup_ = 1;
        if (dup_) continue;
        if (ns) out(",");
        seen[ns++] = id;
        loc_json(loc);
    }
    out("]}");
    return 1;
}

// route {from,to,via,date:"ddMMyyyy",time:"HHMM",arrive,direct,maxone,night,
//        bike,noresv,pass,change(min),products(bitmask, default all)}
static int cmd_route(const char *json) {
    L from = jnum(json, "from", 0), to = jnum(json, "to", 0), via = jnum(json, "via", 0);
    char *date = jstr(json, "date"), *tm = jstr(json, "time");
    if (!from || !to || strlen(date) != 8) { free(date); free(tm); return fail("from, to and date are required"); }
    L req = CALL(L, "HLibHafasKernel", "m10", 0LL);
    CALL(void, "HLibConnectionRequest", "m4", req);
    CALL(void, "HLibConnectionRequest", "m37", req);
    CALL(void, "HLibConnectionRequest", "m40", req);
    CALL(void, "HLibConnectionRequest", "m19", req, jnum(json, "arrive", 0) ? 1 : 0);
    CALL(void, "HLibConnectionRequest", "m6", req, 0, NEW("HLibLocation", "c1", from));
    CALL(void, "HLibConnectionRequest", "m6", req, 1, NEW("HLibLocation", "c1", to));
    if (via) CALL(void, "HLibConnectionRequest", "m6", req, 2, NEW("HLibLocation", "c1", via));
    CALL(void, "HLibConnectionRequest", "m33", req, (int)jnum(json, "change", 0));
    if (jnum(json, "direct", 0)) CALL(void, "HLibConnectionRequest", "m24", req, 0, 0, 1);
    if (jnum(json, "maxone", 0)) CALL(void, "HLibConnectionRequest", "m27", req, 1);
    if (jnum(json, "night", 0)) {
        CALL(void, "HLibConnectionRequest", "m24", req, 0, 1, 1);
        if (via) CALL(void, "HLibConnectionRequest", "m24", req, 1, 1, 1);
    }
    if (jnum(json, "bike", 0)) {
        CALL(void, "HLibConnectionRequest", "m24", req, 0, 3, 1);
        if (via) CALL(void, "HLibConnectionRequest", "m24", req, 1, 3, 1);
    }
    if (jnum(json, "noresv", 0)) {
        const char *at[] = {"RP", "RQ", "1b", "2d", "r0", "r4"};
        for (int i = 0; i < 6; i++) CALL(void, "HLibConnectionRequest", "m35", req, hnew(at[i]), -1);
    }
    if (jnum(json, "pass", 0)) {
        CALL(void, "HLibConnectionRequest", "m35", req, hnew("NI"), -1);
        CALL(void, "HLibConnectionRequest", "m35", req, hnew("K5"), -1);
    }
    int prod = (int)jnum(json, "products", 0x3ff);
    for (int i = 0; i < 10; i++) {
        int on_ = (prod >> i) & 1;
        CALL(void, "HLibConnectionRequest", "m23", req, 0, i, on_);
        if (via) CALL(void, "HLibConnectionRequest", "m23", req, 1, i, on_);
    }
    int hhmm = atoi(tm);
    CALL(void, "HLibConnectionRequest", "m13", req, NEW("HLibTime", "c2", hhmm / 100, hhmm % 100));
    int ok = CALL(int, "HLibConnectionRequest", "m15", req, NEW("HLibDate", "c2", atoll(date))) & 0xff;
    CALL(void, "HLibConnectionRequest", "m21", req, 5);
    free(date); free(tm);
    if (!ok) return fail("date outside the timetable period");
    CALL(int, "HLibHafasKernel", "m12", 0LL);
    result_json();
    return 1;
}

// Recently used stations: one JSON object per line in recent.txt, newest first.
static int cmd_recent(const char *json, int add) {
    char p[1200]; pathf(p, sizeof p, "recent.txt");
    char *lines[16]; int n = 0;
    FILE *f = fopen(p, "r");
    if (f) {
        char buf[1024];
        while (n < 16 && fgets(buf, sizeof buf, f)) { buf[strcspn(buf, "\n")] = 0; if (*buf) lines[n++] = strdup(buf); }
        fclose(f);
    }
    if (add) {
        L id = jnum(json, "id", 0);
        char *name = jstr(json, "name");
        if (id && *name) {
            on = 0; out("{\"id\":%lld,\"name\":", id); outs(name);
            const char *la = jfind(json, "lat"), *lo = jfind(json, "lon");
            out(",\"lat\":%.6f,\"lon\":%.6f}", la ? strtod(la, NULL) : 0.0, lo ? strtod(lo, NULL) : 0.0);
            char key[64]; snprintf(key, sizeof key, "{\"id\":%lld,", id);
            char *mine = strdup(ob);
            int k = 0;
            for (int i = 0; i < n; i++) if (strncmp(lines[i], key, strlen(key))) lines[k++] = lines[i]; else free(lines[i]);
            n = k;
            if (n == 12) free(lines[--n]);
            memmove(lines + 1, lines, n * sizeof *lines); lines[0] = mine; n++;
            mkdir(datadir, 0755);
            f = fopen(p, "w");
            if (f) { for (int i = 0; i < n; i++) fprintf(f, "%s\n", lines[i]); fclose(f); }
        }
        free(name);
    }
    on = 0; out("{\"stations\":[");
    for (int i = 0; i < n; i++) { out(i ? "," : ""); out("%s", lines[i]); free(lines[i]); }
    out("]}");
    return 1;
}

// Settings (language): settings.json in the data folder, {"lang":"en"|"de"}.
static int cmd_settings(const char *json, int set) {
    char p[1200]; pathf(p, sizeof p, "settings.json");
    char lang[8] = "en";
    FILE *f = fopen(p, "r");
    if (f) {
        char buf[256] = ""; size_t n = fread(buf, 1, sizeof buf - 1, f); buf[n] = 0; fclose(f);
        char *v = jstr(buf, "lang"); if (*v) snprintf(lang, sizeof lang, "%s", v); free(v);
    }
    if (set) {
        char *v = jstr(json, "lang");
        if (!strcmp(v, "de") || !strcmp(v, "en")) snprintf(lang, sizeof lang, "%s", v);
        free(v);
        mkdir(datadir, 0755);
        f = fopen(p, "w");
        if (f) { fprintf(f, "{\"lang\":\"%s\"}\n", lang); fclose(f); }
    }
    out("{\"lang\":\"%s\"}", lang);
    return 1;
}

int main(int argc, char **argv) {
    const char *d = getenv("RP_DATA");
    if (d) snprintf(datadir, sizeof datadir, "%s", d);
    else snprintf(datadir, sizeof datadir, "%s/.local/share/railplanner", getenv("HOME") ? getenv("HOME") : ".");
    if (argc > 1 && !strcmp(argv[1], "--import") && argc > 2) { // command line helper
        char err[512] = "";
        int n = rp_import(argv[2], ABI, datadir, err, sizeof err);
        if (n < 0) fprintf(stderr, "import failed: %s\n", err);
        else fprintf(stderr, "imported %d files\n", n);
        return n < 0;
    }
    char *line = NULL; size_t cap = 0;
    while (getline(&line, &cap, stdin) > 0) {
        line[strcspn(line, "\r\n")] = 0;
        char *id = line, *cmd = strchr(line, '\t');
        if (!cmd) continue;
        *cmd++ = 0;
        char *json = strchr(cmd, '\t');
        if (json) *json++ = 0; else json = "{}";
        on = 0; out("");
        int good = 1;
        int needs_kernel = !strcmp(cmd, "search") || !strcmp(cmd, "route") || !strcmp(cmd, "later") || !strcmp(cmd, "earlier");
        if (needs_kernel && !ready) {
            good = cmd_init();
            if (good) { on = 0; out(""); }
        }
        if (!good) ;
        else if (!strcmp(cmd, "status")) cmd_status();
        else if (!strcmp(cmd, "import")) good = cmd_import(json);
        else if (!strcmp(cmd, "init")) good = cmd_init();
        else if (!strcmp(cmd, "recent")) good = cmd_recent(json, 0);
        else if (!strcmp(cmd, "settings")) good = cmd_settings(json, 0);
        else if (!strcmp(cmd, "set_settings")) good = cmd_settings(json, 1);
        else if (!strcmp(cmd, "remember")) good = cmd_recent(json, 1);
        else if (!strcmp(cmd, "search")) good = cmd_search(json);
        else if (!strcmp(cmd, "route")) good = cmd_route(json);
        else if (!strcmp(cmd, "later") || !strcmp(cmd, "earlier")) {
            CALL(int, "HLibHafasKernel", "m13", 0LL, !strcmp(cmd, "later"));
            result_json();
        } else good = fail("unknown command");
        printf("%s\t%d\t%s\n", id, good, ob);
        fflush(stdout);
    }
    return 0;
}
