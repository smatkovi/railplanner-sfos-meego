// bionic -> glibc ABI shims for the imports of libhafas.so
#define _GNU_SOURCE
#include <ctype.h>
#include <errno.h>
#include <locale.h>
#include <pthread.h>
#include <setjmp.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <link.h>
#include <stdint.h>
#include <elf.h>
#include "soloader.h"

// ---- stdio: bionic exports __sF[3] (FILE is 152 bytes on LP64, 84 on arm32)
#if defined(__aarch64__)
#define BIONIC_FILE_SZ 152
#else
#define BIONIC_FILE_SZ 84
#endif
static char fake_sF[3][BIONIC_FILE_SZ];
static FILE *b_stdin_p, *b_stdout_p, *b_stderr_p; // bionic: FILE* stdout etc.

static FILE *fx(FILE *f) {
    char *p = (char *)f;
    if (p >= fake_sF[0] && p < fake_sF[3]) {
        int i = (p - fake_sF[0]) / BIONIC_FILE_SZ;
        return i == 0 ? stdin : i == 1 ? stdout : stderr;
    }
    if (f == (FILE *)fake_sF) return stdin;
    return f;
}
static int s_fprintf(FILE *f, const char *fmt, ...) { va_list ap; va_start(ap, fmt); int r = vfprintf(fx(f), fmt, ap); va_end(ap); return r; }
static int s_vfprintf(FILE *f, const char *fmt, va_list ap) { return vfprintf(fx(f), fmt, ap); }
static int s_fputs(const char *s, FILE *f) { return fputs(s, fx(f)); }
static int s_fputc(int c, FILE *f) { return fputc(c, fx(f)); }
static size_t s_fwrite(const void *p, size_t a, size_t b, FILE *f) { return fwrite(p, a, b, fx(f)); }
static int s_fflush(FILE *f) { return fflush(f ? fx(f) : NULL); }
static int s_fileno(FILE *f) { return fileno(fx(f)); }
static void s_setbuf(FILE *f, char *b) { setbuf(fx(f), b); }
static int s_setvbuf(FILE *f, char *b, int m, size_t s) { return setvbuf(fx(f), b, m, s); }
static int s_getc(FILE *f) { return getc(fx(f)); }
static char *s_fgets(char *s, int n, FILE *f) { return fgets(s, n, fx(f)); }

// ---- ctype: bionic _ctype_ points to a 1+256 flag table (BSD style)
static char ctype_tab[257];
static void init_ctype(void) {
    for (int c = 0; c < 256; c++) {
        char v = 0;
        if (c < 128) {
            if (isupper(c)) v |= 0x01;
            if (islower(c)) v |= 0x02;
            if (isdigit(c)) v |= 0x04;
            if (isspace(c)) v |= 0x08;
            if (ispunct(c)) v |= 0x10;
            if (iscntrl(c)) v |= 0x20;
            if (isxdigit(c) && !isdigit(c)) v |= 0x40;
            if (c == ' ') v |= (char)0x80;
        }
        ctype_tab[c + 1] = v;
    }
}
static const char *b_ctype_ = ctype_tab;

// ---- errno
static int *s_errno(void) { return &errno; }

// ---- pthread mutex: bionic object is smaller (40/4 bytes) -> side table
#define MTX_SLOTS 65536
static struct { void *key; pthread_mutex_t *m; } mtx_tab[MTX_SLOTS];
static pthread_mutex_t mtx_tab_lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_mutex_t *mtx_get(void *b, int create_type) {
    size_t h = ((size_t)b >> 3) % MTX_SLOTS;
    pthread_mutex_lock(&mtx_tab_lock);
    for (size_t i = 0; i < MTX_SLOTS; i++) {
        size_t j = (h + i) % MTX_SLOTS;
        if (mtx_tab[j].key == b) { pthread_mutex_unlock(&mtx_tab_lock); return mtx_tab[j].m; }
        if (!mtx_tab[j].key) {
            pthread_mutex_t *m = malloc(sizeof *m);
            pthread_mutexattr_t a; pthread_mutexattr_init(&a);
            int type = create_type;
            // bionic static recursive initializer: state word 0x4000
            if (type < 0) type = (*(int *)b & 0xc000) == 0x4000 ? PTHREAD_MUTEX_RECURSIVE
                               : (*(int *)b & 0xc000) == 0x8000 ? PTHREAD_MUTEX_ERRORCHECK : PTHREAD_MUTEX_NORMAL;
            pthread_mutexattr_settype(&a, type);
            pthread_mutex_init(m, &a);
            mtx_tab[j].key = b; mtx_tab[j].m = m;
            pthread_mutex_unlock(&mtx_tab_lock);
            return m;
        }
    }
    abort();
}
static void mtx_drop(void *b) {
    size_t h = ((size_t)b >> 3) % MTX_SLOTS;
    pthread_mutex_lock(&mtx_tab_lock);
    for (size_t i = 0; i < MTX_SLOTS; i++) {
        size_t j = (h + i) % MTX_SLOTS;
        if (mtx_tab[j].key == b) {
            pthread_mutex_destroy(mtx_tab[j].m); free(mtx_tab[j].m);
            // re-insert following cluster (open addressing delete)
            mtx_tab[j].key = NULL;
            for (size_t k = (j + 1) % MTX_SLOTS; mtx_tab[k].key; k = (k + 1) % MTX_SLOTS) {
                void *kk = mtx_tab[k].key; pthread_mutex_t *mm = mtx_tab[k].m;
                mtx_tab[k].key = NULL;
                size_t hh = ((size_t)kk >> 3) % MTX_SLOTS;
                while (mtx_tab[hh].key) hh = (hh + 1) % MTX_SLOTS;
                mtx_tab[hh].key = kk; mtx_tab[hh].m = mm;
            }
            break;
        }
        if (!mtx_tab[j].key) break;
    }
    pthread_mutex_unlock(&mtx_tab_lock);
}
static int s_mutex_init(void *b, const pthread_mutexattr_t *a) {
    int type = PTHREAD_MUTEX_NORMAL;
    if (a) pthread_mutexattr_gettype(a, &type);
    mtx_drop(b);
    mtx_get(b, type);
    return 0;
}
static int s_mutex_destroy(void *b) { mtx_drop(b); return 0; }
static int s_mutex_lock(void *b) { return pthread_mutex_lock(mtx_get(b, -1)); }
static int s_mutex_trylock(void *b) { return pthread_mutex_trylock(mtx_get(b, -1)); }
static int s_mutex_unlock(void *b) { return pthread_mutex_unlock(mtx_get(b, -1)); }
static int s_cond_wait(pthread_cond_t *c, void *b) { return pthread_cond_wait(c, mtx_get(b, -1)); }
static int s_cond_timedwait(pthread_cond_t *c, void *b, const struct timespec *t) { return pthread_cond_timedwait(c, mtx_get(b, -1), t); }
// mutexattr: bionic is a long/int, glibc an int-sized union -> fits
static int s_mutexattr_init(void *a) { memset(a, 0, sizeof(long)); return pthread_mutexattr_init(a); }
#if !defined(__aarch64__)
// arm32: bionic pthread_cond_t is 4 bytes, glibc's 48 -> heap object per address
#define CND_SLOTS 4096
static struct { void *key; pthread_cond_t *c; } cnd_tab[CND_SLOTS];
static pthread_cond_t *cnd_get(void *b) {
    size_t h = ((size_t)b >> 2) % CND_SLOTS;
    pthread_mutex_lock(&mtx_tab_lock);
    for (size_t i = 0; i < CND_SLOTS; i++) {
        size_t j = (h + i) % CND_SLOTS;
        if (cnd_tab[j].key == b) { pthread_mutex_unlock(&mtx_tab_lock); return cnd_tab[j].c; }
        if (!cnd_tab[j].key) {
            pthread_cond_t *c = malloc(sizeof *c); pthread_cond_init(c, NULL);
            cnd_tab[j].key = b; cnd_tab[j].c = c;
            pthread_mutex_unlock(&mtx_tab_lock); return c;
        }
    }
    abort();
}
static int a_cond_wait(void *c, void *b) { return pthread_cond_wait(cnd_get(c), mtx_get(b, -1)); }
static int a_cond_timedwait(void *c, void *b, const struct timespec *t) { return pthread_cond_timedwait(cnd_get(c), mtx_get(b, -1), t); }
static int a_cond_signal(void *c) { return pthread_cond_signal(cnd_get(c)); }
static int a_cond_broadcast(void *c) { return pthread_cond_broadcast(cnd_get(c)); }
static int a_cond_destroy(void *c) { (void)c; return 0; }
static int a_cond_init(void *c, void *a) { (void)a; cnd_get(c); return 0; }

// ARM EHABI: the module's own unwinder asks for its .ARM.exidx table
typedef unsigned long _Unwind_Ptr;
extern _Unwind_Ptr __gnu_Unwind_Find_exidx(_Unwind_Ptr pc, int *count);
extern so_module *so_current(void);
static _Unwind_Ptr a_find_exidx(_Unwind_Ptr pc, int *count) {
    so_module *m = so_current();
    if (pc >= (_Unwind_Ptr)m->base && pc < (_Unwind_Ptr)m->base + m->size) {
        Elf32_Phdr *ph = m->phdr;
        for (int i = 0; i < m->phnum; i++)
            if (ph[i].p_type == PT_ARM_EXIDX) { *count = ph[i].p_memsz / 8; return (_Unwind_Ptr)m->base + ph[i].p_vaddr; }
    }
    return __gnu_Unwind_Find_exidx(pc, count);
}
struct stat64;
extern int __xstat64(int, const char *, struct stat64 *);
extern int __fxstat64(int, int, struct stat64 *);
static int a_stat(const char *p, struct stat64 *b) { return __xstat64(3, p, b); }
static int a_fstat(int fd, struct stat64 *b) { return __fxstat64(3, fd, b); }
static void a_assert2(const char *f, int l, const char *fn, const char *msg) {
    fprintf(stderr, "assert %s:%d %s: %s\n", f, l, fn, msg); abort();
}
uintptr_t a_stack_chk_guard = 0x5a17c0de;
// bionic arm jmp_buf is 256 bytes; glibc's _setjmp writes 260 -> own pair
int a_setjmp(void *);
void a_longjmp(void *, int);
__asm__(
    ".text\n.arm\n.fpu vfp\n.global a_setjmp\n.type a_setjmp,%function\na_setjmp:\n"
    "  mov r1, sp\n  stmia r0!, {r1, r4-r11, lr}\n  vstmia r0, {d8-d15}\n  mov r0, #0\n  bx lr\n"
    ".global a_longjmp\n.type a_longjmp,%function\na_longjmp:\n"
    "  ldmia r0!, {r2, r4-r11, lr}\n  vldmia r0, {d8-d15}\n  mov sp, r2\n"
    "  movs r0, r1\n  moveq r0, #1\n  bx lr\n");
#endif

// ---- bionic-only checked functions
static size_t s_strlen_chk(const char *s, size_t n) { (void)n; return strlen(s); }
static char *s_strchr_chk(const char *s, int c, size_t n) { (void)n; return strchr(s, c); }
static char *s_strrchr_chk(const char *s, int c, size_t n) { (void)n; return strrchr(s, c); }
static char *s_strncpy_chk2(char *d, const char *s, size_t n, size_t dn, size_t sn) { (void)dn; (void)sn; return strncpy(d, s, n); }
static char *s_strncpy_chk(char *d, const char *s, size_t n, size_t dn) { (void)dn; return strncpy(d, s, n); }
static char *s_strcpy_chk(char *d, const char *s, size_t dn) { (void)dn; return strcpy(d, s); }
static char *s_strcat_chk(char *d, const char *s, size_t dn) { (void)dn; return strcat(d, s); }
static char *s_strncat_chk(char *d, const char *s, size_t n, size_t dn) { (void)dn; return strncat(d, s, n); }
static void *s_memcpy_chk(void *d, const void *s, size_t n, size_t dn) { (void)dn; return memcpy(d, s, n); }
static void *s_memmove_chk(void *d, const void *s, size_t n, size_t dn) { (void)dn; return memmove(d, s, n); }
static void *s_memset_chk(void *d, int c, size_t n, size_t dn) { (void)dn; return memset(d, c, n); }
static int s_vsnprintf_chk(char *d, size_t n, int fl, size_t dn, const char *fmt, va_list ap) { (void)fl; (void)dn; return vsnprintf(d, n, fmt, ap); }
static int s_vsprintf_chk(char *d, int fl, size_t dn, const char *fmt, va_list ap) { (void)fl; (void)dn; return vsprintf(d, fmt, ap); }

// ---- android specifics
static int s_android_log_vprint(int prio, const char *tag, const char *fmt, va_list ap) {
    if (!getenv("HAFAS_LOG")) return 0;
    fprintf(stderr, "[%d %s] ", prio, tag ? tag : ""); vfprintf(stderr, fmt, ap); fputc('\n', stderr); return 0;
}
static void s_set_abort_message(const char *m) { fprintf(stderr, "abort: %s\n", m); }
static int s_system_property_get(const char *n, char *v) { (void)n; v[0] = 0; return 0; }
static void s_stack_chk_fail(void) { fprintf(stderr, "stack smashing\n"); abort(); }

// sysconf: bionic constant numbering differs from glibc
static long s_sysconf(int n) {
    switch (n) {
    case 0x27: return sysconf(_SC_PAGESIZE);        // bionic _SC_PAGESIZE 0x27
    case 0x28: return sysconf(_SC_PAGESIZE);        // _SC_PAGE_SIZE
    case 0x60: return sysconf(_SC_NPROCESSORS_CONF);
    case 0x61: return sysconf(_SC_NPROCESSORS_ONLN);
    case 0x62: return sysconf(_SC_PHYS_PAGES);
    case 0x63: return sysconf(_SC_AVPHYS_PAGES);
    case 0x06: return sysconf(_SC_CLK_TCK);
    }
    fprintf(stderr, "sysconf(%#x) unknown\n", n);
    return -1;
}

// locale: bionic only really supports C/C.UTF-8
static locale_t s_newlocale(int mask, const char *name, locale_t base) {
    (void)mask; (void)base; (void)name;
    return newlocale(LC_ALL_MASK, "C", (locale_t)0);
}
static char *s_setlocale(int cat, const char *name) { (void)cat; (void)name; return "C"; }

extern int _setjmp(struct __jmp_buf_tag *);

struct shim { const char *name; void *fn; };
static struct shim shims[] = {
    {"__sF", fake_sF}, {"stdin", &b_stdin_p}, {"stdout", &b_stdout_p}, {"stderr", &b_stderr_p},
    {"fprintf", s_fprintf}, {"vfprintf", s_vfprintf}, {"fputs", s_fputs}, {"fputc", s_fputc},
    {"fwrite", s_fwrite}, {"fflush", s_fflush}, {"fileno", s_fileno}, {"setbuf", s_setbuf},
    {"setvbuf", s_setvbuf}, {"getc", s_getc}, {"fgets", s_fgets},
    {"_ctype_", &b_ctype_}, {"__errno", s_errno},
    {"pthread_mutex_init", s_mutex_init}, {"pthread_mutex_destroy", s_mutex_destroy},
    {"pthread_mutex_lock", s_mutex_lock}, {"pthread_mutex_trylock", s_mutex_trylock},
    {"pthread_mutex_unlock", s_mutex_unlock}, {"pthread_mutexattr_init", s_mutexattr_init},
#if defined(__aarch64__)
    {"pthread_cond_wait", s_cond_wait}, {"pthread_cond_timedwait", s_cond_timedwait},
#endif
    {"__strlen_chk", s_strlen_chk}, {"__strchr_chk", s_strchr_chk}, {"__strrchr_chk", s_strrchr_chk},
    {"__strncpy_chk2", s_strncpy_chk2}, {"__strncpy_chk", s_strncpy_chk}, {"__strcpy_chk", s_strcpy_chk},
    {"__strcat_chk", s_strcat_chk}, {"__strncat_chk", s_strncat_chk}, {"__memcpy_chk", s_memcpy_chk},
    {"__memmove_chk", s_memmove_chk}, {"__memset_chk", s_memset_chk},
    {"__vsnprintf_chk", s_vsnprintf_chk}, {"__vsprintf_chk", s_vsprintf_chk},
    {"__android_log_vprint", s_android_log_vprint}, {"android_set_abort_message", s_set_abort_message},
    {"__system_property_get", s_system_property_get}, {"__stack_chk_fail", s_stack_chk_fail},
    {"sysconf", s_sysconf}, {"newlocale", s_newlocale}, {"setlocale", s_setlocale},
#if defined(__aarch64__)
    {"setjmp", _setjmp}, {"longjmp", _longjmp},
    {"dl_iterate_phdr", so_dl_iterate_phdr},
#else
    {"setjmp", a_setjmp}, {"longjmp", a_longjmp},
    {"pthread_cond_wait", a_cond_wait}, {"pthread_cond_timedwait", a_cond_timedwait},
    {"pthread_cond_signal", a_cond_signal}, {"pthread_cond_broadcast", a_cond_broadcast},
    {"pthread_cond_destroy", a_cond_destroy}, {"pthread_cond_init", a_cond_init},
    {"dl_unwind_find_exidx", a_find_exidx}, {"__assert2", a_assert2},
    {"__stack_chk_guard", &a_stack_chk_guard}, {"stat", a_stat}, {"fstat", a_fstat},
#endif
    {NULL, NULL}};

void *shim_lookup(const char *name) {
    static int inited;
    if (!inited) {
        inited = 1; init_ctype();
        b_stdin_p = (FILE *)fake_sF[0]; b_stdout_p = (FILE *)fake_sF[1]; b_stderr_p = (FILE *)fake_sF[2];
    }
    for (struct shim *s = shims; s->name; s++)
        if (!strcmp(s->name, name)) return s->fn;
    return NULL;
}
