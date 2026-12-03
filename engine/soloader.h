#pragma once
#include <stddef.h>
#include <link.h>
typedef struct {
    char *base; size_t size;
    void *phdr; int phnum;
    void *symtab; const char *strtab; size_t nsyms;
} so_module;
so_module *so_current(void);
so_module *so_load(const char *path);
void *so_sym(so_module *m, const char *name);
void *shim_lookup(const char *name);
int so_dl_iterate_phdr(int (*cb)(struct dl_phdr_info *, size_t, void *), void *data);
