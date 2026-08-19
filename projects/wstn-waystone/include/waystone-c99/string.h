#ifndef WAYSTONE_C99_STRING_H
#define WAYSTONE_C99_STRING_H

#include <stddef.h>

extern void* memcpy(void* dest, const void* src, size_t count);
extern void* memmove(void* dest, const void* src, size_t count);
extern void* memset(void* dest, int value, size_t count);
extern int memcmp(const void* left, const void* right, size_t count);
extern size_t strlen(const char* text);
extern int strcmp(const char* left, const char* right);
extern int strncmp(const char* left, const char* right, size_t count);
extern char* strcpy(char* dest, const char* src);
extern char* strncpy(char* dest, const char* src, size_t count);
extern char* strchr(const char* text, int ch);

#endif
