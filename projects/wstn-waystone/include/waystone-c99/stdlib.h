#ifndef WAYSTONE_C99_STDLIB_H
#define WAYSTONE_C99_STDLIB_H

#include <stddef.h>

extern void* malloc(size_t size);
extern void free(void* pointer);
extern void* calloc(size_t count, size_t size);
extern void* realloc(void* pointer, size_t size);
extern int abs(int value);

#endif
