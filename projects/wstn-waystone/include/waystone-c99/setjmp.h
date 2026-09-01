#ifndef WAYSTONE_C99_SETJMP_H
#define WAYSTONE_C99_SETJMP_H

typedef int jmp_buf[8];
extern int setjmp(jmp_buf env);
extern void longjmp(jmp_buf env, int value);

#endif
