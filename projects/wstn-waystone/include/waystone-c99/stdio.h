#ifndef WAYSTONE_C99_STDIO_H
#define WAYSTONE_C99_STDIO_H

typedef struct FILE FILE;
extern int printf(const char* format, ...);
extern int fprintf(FILE* stream, const char* format, ...);
extern int snprintf(char* buffer, unsigned long count, const char* format, ...);

#endif
