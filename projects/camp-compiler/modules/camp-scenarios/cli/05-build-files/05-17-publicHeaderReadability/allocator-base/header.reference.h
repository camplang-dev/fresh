#ifndef EXPORTED_CONTEXT_H
#define EXPORTED_CONTEXT_H

#ifndef WSTN_PUBLIC_C_PRELUDE_V1
#define WSTN_PUBLIC_C_PRELUDE_V1

#include <stddef.h>
#include <stdint.h>

#if defined(_MSC_VER)
#define WSTN_STDCALL __stdcall
#define WSTN_CDECL __cdecl
#elif defined(__i386__)
#define WSTN_STDCALL __attribute__((__stdcall__))
#define WSTN_CDECL __attribute__((__cdecl__))
#else
#define WSTN_STDCALL
#define WSTN_CDECL
#endif

#define WSTN_SIGN(t) ((uint64_t)1 << (8 * sizeof(t) - 1))
#define WSTN_U(t, v) ((uint64_t)(v) & ((WSTN_SIGN(t) << 1) - 1))
#define WSTN_S(t, v) ((int64_t)((WSTN_U(t, v) ^ WSTN_SIGN(t)) - WSTN_SIGN(t)))

#endif

#if defined(_WIN32)
#define WSTN_DLLIMPORT __declspec(dllimport)
#else
#define WSTN_DLLIMPORT
#endif

typedef struct Allocator Allocator;
struct Allocator {
    void * (* alloc)(void * this, uintptr_t size);
    void * (* realloc)(void * this, void * ptr, uintptr_t size);
    void (* free)(void * this, void * ptr);
};
typedef struct Host Host;
WSTN_DLLIMPORT Host * Host_create(int32_t code, Allocator ** allocator);
WSTN_DLLIMPORT void Host_destroy(Host * this, Allocator ** arg1);
typedef struct Plain Plain;
WSTN_DLLIMPORT Plain * Plain_create(Allocator ** allocator);

#endif
