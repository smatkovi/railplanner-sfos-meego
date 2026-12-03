// Extracts the HAFAS kernel and timetable from the user's Rail Planner
// package. Handles a plain .apk and an .xapk (a zip holding several .apk
// files, stored uncompressed, so inner archives are read in place).
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>
#include <ftw.h>
#include <zlib.h>
#include "unzip.h"

typedef unsigned char u8;
static unsigned r16(const u8 *p) { return p[0] | p[1] << 8; }
static unsigned r32(const u8 *p) { return p[0] | p[1] << 8 | p[2] << 16 | (unsigned)p[3] << 24; }

struct ctx {
    int fd; const char *abi; const char *tmp;
    int files, have_lib, have_plan; char other_abi[32];
    char *err; size_t errlen;
};

static int mkdirs(const char *path) { // mkdir -p for the parent of path
    char b[2048]; snprintf(b, sizeof b, "%s", path);
    for (char *p = b + 1; *p; p++)
        if (*p == '/') { *p = 0; if (mkdir(b, 0755) && errno != EEXIST) return -1; *p = '/'; }
    return 0;
}

static int extract(struct ctx *c, off_t data, unsigned method, unsigned csize, unsigned usize, const char *dest) {
    if (mkdirs(dest)) return -1;
    int out = open(dest, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (out < 0) return -1;
    u8 in[65536], buf[65536];
    z_stream z; memset(&z, 0, sizeof z);
    if (method == 8 && inflateInit2(&z, -MAX_WBITS) != Z_OK) { close(out); return -1; }
    unsigned left = csize; off_t pos = data; int rc = 0; unsigned written = 0;
    while (left) {
        size_t n = left < sizeof in ? left : sizeof in;
        ssize_t got = pread(c->fd, in, n, pos);
        if (got <= 0) { rc = -1; break; }
        pos += got; left -= got;
        if (method == 0) { if (write(out, in, got) != got) { rc = -1; break; } written += got; continue; }
        z.next_in = in; z.avail_in = got;
        do {
            z.next_out = buf; z.avail_out = sizeof buf;
            int r = inflate(&z, Z_NO_FLUSH);
            if (r != Z_OK && r != Z_STREAM_END && r != Z_BUF_ERROR) { rc = -1; break; }
            size_t have = sizeof buf - z.avail_out;
            if (have && write(out, buf, have) != (ssize_t)have) { rc = -1; break; }
            written += have;
        } while (z.avail_out == 0 && rc == 0);
        if (rc) break;
    }
    if (method == 8) inflateEnd(&z);
    if (close(out)) rc = -1;
    if (!rc && written != usize) rc = -1;
    return rc;
}

static int walk(struct ctx *c, off_t base, off_t size, int depth) {
    // find the end-of-central-directory record in the last 64 KiB
    size_t tail = size < 65557 ? size : 65557;
    u8 *t = malloc(tail);
    if (pread(c->fd, t, tail, base + size - tail) != (ssize_t)tail) { free(t); return -1; }
    long eocd = -1;
    for (long i = tail - 22; i >= 0; i--) if (r32(t + i) == 0x06054b50) { eocd = i; break; }
    if (eocd < 0) { free(t); snprintf(c->err, c->errlen, "not a zip archive"); return -1; }
    unsigned entries = r16(t + eocd + 10), cdsize = r32(t + eocd + 12), cdoff = r32(t + eocd + 16);
    free(t);
    u8 *cd = malloc(cdsize);
    if (pread(c->fd, cd, cdsize, base + cdoff) != (ssize_t)cdsize) { free(cd); return -1; }
    u8 *p = cd;
    char prefix_lib[64]; snprintf(prefix_lib, sizeof prefix_lib, "lib/%s/libhafas.so", c->abi);
    for (unsigned i = 0; i < entries && p + 46 <= cd + cdsize; i++) {
        if (r32(p) != 0x02014b50) break;
        unsigned method = r16(p + 10), csize = r32(p + 20), usize = r32(p + 24);
        unsigned nl = r16(p + 28), xl = r16(p + 30), cl = r16(p + 32), lho = r32(p + 42);
        char name[512]; size_t k = nl < sizeof name - 1 ? nl : sizeof name - 1;
        memcpy(name, p + 46, k); name[k] = 0;
        p += 46 + nl + xl + cl;
        u8 lh[30];
        if (pread(c->fd, lh, 30, base + lho) != 30 || r32(lh) != 0x04034b50) continue;
        off_t data = base + lho + 30 + r16(lh + 26) + r16(lh + 28);
        char dest[2048];
        size_t L = strlen(name);
        if (L > 4 && !strcmp(name + L - 4, ".apk") && depth == 0) {
            if (method != 0) { snprintf(c->err, c->errlen, "inner %s is compressed", name); free(cd); return -1; }
            if (walk(c, data, csize, 1)) { free(cd); return -1; }
        } else if (!strcmp(name, prefix_lib)) {
            snprintf(dest, sizeof dest, "%s/lib/libhafas.so", c->tmp);
            if (extract(c, data, method, csize, usize, dest)) goto ioerr;
            c->have_lib = 1; c->files++;
        } else if (!strncmp(name, "lib/", 4) && strstr(name, "/libhafas.so")) {
            sscanf(name + 4, "%31[^/]", c->other_abi);
        } else if (!strncmp(name, "assets/plan_eurail/", 19) && name[L - 1] != '/') {
            snprintf(dest, sizeof dest, "%s/hafas/%s", c->tmp, name + 19);
            if (extract(c, data, method, csize, usize, dest)) goto ioerr;
            if (!strcmp(name + 19, "plan/planini")) c->have_plan = 1;
            c->files++;
        }
        continue;
    ioerr:
        snprintf(c->err, c->errlen, "cannot write %s: %s", dest, strerror(errno ? errno : EIO));
        free(cd); return -1;
    }
    free(cd);
    return 0;
}

// No "rm -rf" via system(): inside Sailjail only the app's own binary may run.
static int rm_one(const char *p, const struct stat *sb, int flag, struct FTW *ftw) {
    (void)sb; (void)flag; (void)ftw;
    return remove(p);
}
static void rmtree(const char *p) { nftw(p, rm_one, 16, FTW_DEPTH | FTW_PHYS); }

int rp_import(const char *path, const char *abi, const char *datadir, char *err, size_t errlen) {
    struct ctx c; memset(&c, 0, sizeof c);
    c.abi = abi; c.err = err; c.errlen = errlen;
    c.fd = open(path, O_RDONLY);
    if (c.fd < 0) { snprintf(err, errlen, "cannot open %s: %s", path, strerror(errno)); return -1; }
    struct stat st; fstat(c.fd, &st);
    char tmp[1200]; snprintf(tmp, sizeof tmp, "%s/import.tmp", datadir);
    rmtree(tmp);
    c.tmp = tmp;
    int r = walk(&c, 0, st.st_size, 0);
    close(c.fd);
    if (r == 0 && !c.have_lib) {
        if (c.other_abi[0]) snprintf(err, errlen, "this package is the %s variant; this phone needs %s", c.other_abi, abi);
        else snprintf(err, errlen, "no HAFAS kernel (lib/%s/libhafas.so) in this package", abi);
        r = -1;
    }
    if (r == 0 && !c.have_plan) { snprintf(err, errlen, "no timetable (assets/plan_eurail) in this package"); r = -1; }
    if (r) { rmtree(tmp); return -1; }
    char a[1200], b[1200];
    snprintf(a, sizeof a, "%s/hafas", datadir); rmtree(a);
    snprintf(b, sizeof b, "%s/hafas", tmp); rename(b, a);
    snprintf(a, sizeof a, "%s/lib", datadir); rmtree(a);
    snprintf(b, sizeof b, "%s/lib", tmp); rename(b, a);
    rmtree(tmp);
    return c.files;
}
