// Minimal loader for an Android (bionic) aarch64/arm shared object on glibc Linux.
// Maps PT_LOAD segments, applies relocations, resolves imports through a shim
// table (bionic ABI differences) or glibc, runs init_array.
#define _GNU_SOURCE
#include <elf.h>
#include <link.h>
#include <dlfcn.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>
#include "soloader.h"

#if defined(__aarch64__)
typedef Elf64_Ehdr Ehdr; typedef Elf64_Phdr Phdr; typedef Elf64_Dyn Dyn;
typedef Elf64_Sym Sym; typedef Elf64_Rela Rela; typedef Elf64_Addr Addr;
#define R_SYM ELF64_R_SYM
#define R_TYPE ELF64_R_TYPE
#define R_REL R_AARCH64_RELATIVE
#define R_ABS R_AARCH64_ABS64
#define R_GLOB R_AARCH64_GLOB_DAT
#define R_JUMP R_AARCH64_JUMP_SLOT
#else
typedef Elf32_Ehdr Ehdr; typedef Elf32_Phdr Phdr; typedef Elf32_Dyn Dyn;
typedef Elf32_Sym Sym; typedef Elf32_Rel Rela; typedef Elf32_Addr Addr;
#define R_SYM ELF32_R_SYM
#define R_TYPE ELF32_R_TYPE
#define R_REL R_ARM_RELATIVE
#define R_ABS R_ARM_ABS32
#define R_GLOB R_ARM_GLOB_DAT
#define R_JUMP R_ARM_JUMP_SLOT
#endif

static so_module g_mod;

static void *resolve(const char *name) {
    void *p = shim_lookup(name);
    if (p) return p;
    p = dlsym(RTLD_DEFAULT, name);
    if (!p) { fprintf(stderr, "soloader: unresolved %s\n", name); }
    return p;
}

static void missing_import(void) {
    fprintf(stderr, "soloader: called unresolved import\n");
    abort();
}

static void apply(char *base, Rela *r, size_t n, Sym *symtab, const char *strtab, int has_addend) {
    for (size_t i = 0; i < n; i++, r = (Rela *)((char *)r + (has_addend ? sizeof(Rela) : sizeof(Addr) * 2))) {
        Addr *where = (Addr *)(base + r->r_offset);
        unsigned type = R_TYPE(r->r_info), si = R_SYM(r->r_info);
#if defined(__aarch64__)
        Addr addend = r->r_addend;
#else
        Addr addend = 0; (void)has_addend;
#endif
        Addr sv = 0;
        if (si) {
            Sym *s = &symtab[si];
            if (s->st_shndx != SHN_UNDEF) sv = (Addr)(base + s->st_value);
            else {
                void *p = resolve(strtab + s->st_name);
                sv = p ? (Addr)p : (Addr)missing_import;
            }
        }
        switch (type) {
        case R_REL:
#if defined(__aarch64__)
            *where = (Addr)base + addend;
#else
            *where += (Addr)base;
#endif
            break;
        case R_ABS:
#if defined(__aarch64__)
            *where = sv + addend;
#else
            *where += sv;
#endif
            break;
        case R_GLOB: case R_JUMP: *where = sv + addend; break;
        default: fprintf(stderr, "soloader: reloc type %u\n", type); exit(1);
        }
    }
}

so_module *so_load(const char *path) {
    int fd = open(path, O_RDONLY);
    if (fd < 0) { perror(path); return NULL; }
    struct stat st; fstat(fd, &st);
    char *file = mmap(NULL, st.st_size, PROT_READ, MAP_PRIVATE, fd, 0);
    close(fd);
    Ehdr *eh = (Ehdr *)file;
    Phdr *ph = (Phdr *)(file + eh->e_phoff);
    size_t span = 0;
    for (int i = 0; i < eh->e_phnum; i++)
        if (ph[i].p_type == PT_LOAD && ph[i].p_vaddr + ph[i].p_memsz > span) span = ph[i].p_vaddr + ph[i].p_memsz;
    span = (span + 0xffff) & ~(size_t)0xffff;
    char *base = mmap(NULL, span, PROT_READ | PROT_WRITE | PROT_EXEC, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    Dyn *dyn = NULL;
    for (int i = 0; i < eh->e_phnum; i++) {
        if (ph[i].p_type == PT_LOAD) memcpy(base + ph[i].p_vaddr, file + ph[i].p_offset, ph[i].p_filesz);
        if (ph[i].p_type == PT_DYNAMIC) dyn = (Dyn *)(base + ph[i].p_vaddr);
    }
    // keep phdrs for dl_iterate_phdr (unwinder)
    g_mod.phdr = malloc(sizeof(Phdr) * eh->e_phnum);
    memcpy(g_mod.phdr, ph, sizeof(Phdr) * eh->e_phnum);
    g_mod.phnum = eh->e_phnum;
    g_mod.base = base; g_mod.size = span;

    Sym *symtab = NULL; const char *strtab = NULL; size_t nsyms = 0;
    Rela *rela = NULL, *jmprel = NULL; size_t relasz = 0, pltsz = 0;
    Addr *init_array = NULL; size_t init_sz = 0; Addr init_fn = 0;
    int plt_rela = 1;
    for (Dyn *d = dyn; d->d_tag != DT_NULL; d++) {
        switch (d->d_tag) {
        case DT_SYMTAB: symtab = (Sym *)(base + d->d_un.d_ptr); break;
        case DT_STRTAB: strtab = base + d->d_un.d_ptr; break;
        case DT_RELA: case DT_REL: rela = (Rela *)(base + d->d_un.d_ptr); break;
        case DT_RELASZ: case DT_RELSZ: relasz = d->d_un.d_val; break;
        case DT_JMPREL: jmprel = (Rela *)(base + d->d_un.d_ptr); break;
        case DT_PLTRELSZ: pltsz = d->d_un.d_val; break;
        case DT_PLTREL: plt_rela = d->d_un.d_val == DT_RELA; break;
        case DT_INIT_ARRAY: init_array = (Addr *)(base + d->d_un.d_ptr); break;
        case DT_INIT_ARRAYSZ: init_sz = d->d_un.d_val; break;
        case DT_INIT: init_fn = d->d_un.d_ptr; break;
        case DT_GNU_HASH: case DT_HASH: break;
        }
    }
    // symbol count: symtab is directly followed by strtab in these libs
    nsyms = ((char *)strtab - (char *)symtab) / sizeof(Sym);
    g_mod.symtab = symtab; g_mod.strtab = strtab; g_mod.nsyms = nsyms;
#if defined(__aarch64__)
    size_t esz = sizeof(Rela);
#else
    size_t esz = sizeof(Elf32_Rel);
#endif
    if (rela) apply(base, rela, relasz / esz, symtab, strtab, esz == sizeof(Rela) && sizeof(Rela) != 8);
    if (jmprel) apply(base, jmprel, pltsz / (plt_rela ? sizeof(Rela) : 8), symtab, strtab, plt_rela);
    __builtin___clear_cache(base, base + span);
    munmap(file, st.st_size);
    if (init_fn) ((void (*)(void))(base + init_fn))();
    for (size_t i = 0; i < init_sz / sizeof(Addr); i++)
        if (init_array[i] && init_array[i] != (Addr)-1) ((void (*)(void))init_array[i])();
    return &g_mod;
}

void *so_sym(so_module *m, const char *name) {
    Sym *s = m->symtab;
    for (size_t i = 0; i < m->nsyms; i++)
        if (s[i].st_shndx != SHN_UNDEF && s[i].st_name && !strcmp(m->strtab + s[i].st_name, name))
            return m->base + s[i].st_value;
    return NULL;
}

// Report the loaded module to the unwinder in addition to glibc's own list.
int so_dl_iterate_phdr(int (*cb)(struct dl_phdr_info *, size_t, void *), void *data) {
    struct dl_phdr_info info;
    memset(&info, 0, sizeof info);
    info.dlpi_addr = (ElfW(Addr))g_mod.base;
    info.dlpi_name = "libhafas.so";
    info.dlpi_phdr = g_mod.phdr;
    info.dlpi_phnum = g_mod.phnum;
    int r = cb(&info, sizeof info, data);
    if (r) return r;
    return dl_iterate_phdr(cb, data);
}

so_module *so_current(void) { return &g_mod; }
