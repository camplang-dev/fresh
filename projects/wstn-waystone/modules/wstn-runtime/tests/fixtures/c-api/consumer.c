#include "wstn-runtime.h"
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>

typedef struct Probe { unsigned attempts, fail_at, denied, live; } Probe;
static void *allocate(void *context, uintptr_t size) {
    Probe *p = context; p->attempts++;
    if (p->fail_at == p->attempts) { p->denied++; return NULL; }
    void *value = malloc((size_t)size);
    if (value) { memset(value, 0x5a, (size_t)size); p->live++; }
    return value;
}
static void release(void *context, void *value) {
    Probe *p = context;
    if (value) { p->live--; free(value); }
}
static int host_abs(int value) { return value + 30; }
int main(int argc, char **argv) {
    if (argc != 2) return 9;
    FILE *file = fopen(argv[1], "rb");
    if (!file) return 10;
    if (fseek(file, 0, SEEK_END)) return 11;
    long length = ftell(file); rewind(file);
    if (length <= 0) return 12;
    unsigned char *image = malloc((size_t)length);
    if (!image || fread(image, 1, (size_t)length, file) != (size_t)length) return 13;
    fclose(file);
    if (wstn_runtime_abi_version() != WSTN_RUNTIME_ABI_VERSION) return 14;
    WstnRuntime *runtime = NULL;
    if (wstn_runtime_open(image, (uintptr_t)length, NULL, &runtime) != WSTN_RUNTIME_IMPORT_NOT_FOUND || runtime) return 15;
    WstnRuntimeImport entry = { "abs", (void (*)(void))host_abs, "i32()" };
    Probe probe = {0};
    WstnRuntimeOptions options = { allocate, release, &probe, 0, &entry, 1 };
    if (wstn_runtime_open(image, (uintptr_t)length, &options, &runtime) != WSTN_RUNTIME_SIGNATURE_MISMATCH || probe.live) return 16;
    entry.signature = "i32(i32)";
    probe.attempts = 0;
    if (wstn_runtime_open(image, (uintptr_t)length, &options, &runtime) != 0 || !runtime) return 17;
    unsigned allocation_count = probe.attempts;
    uint32_t id = 0;
    if (wstn_runtime_find_export(runtime, "member:entry", &id) != 0) return 18;
    int64_t result = 0;
    if (wstn_runtime_invoke(runtime, id, NULL, 0, &result) != 0 || result != 37) return 19;
    if (wstn_runtime_invoke(runtime, id, NULL, 0, &result) != 0 || result != 37) return 20;
    if (wstn_runtime_last_error(runtime) != 0) return 21;
    wstn_runtime_close(runtime);
    if (probe.live || allocation_count < 2) return 22;
    for (unsigned position = 1; position <= allocation_count; position++) {
        probe.attempts = 0; probe.fail_at = position; probe.denied = 0; runtime = NULL;
        int status = wstn_runtime_open(image, (uintptr_t)length, &options, &runtime);
        if (probe.denied != 1 || status != WSTN_RUNTIME_ALLOCATION_FAILED || runtime || probe.live) {
            fprintf(stderr, "allocation failure %u: status=%d denied=%u live=%u\n", position, status, probe.denied, probe.live);
            return 23;
        }
    }
    probe.fail_at = 0; probe.attempts = 0; options.memoryLimit = 1; runtime = NULL;
    if (wstn_runtime_open(image, (uintptr_t)length, &options, &runtime) != WSTN_RUNTIME_ALLOCATION_FAILED || runtime || probe.live) return 24;
    free(image);
    puts("public runtime C consumer passed");
    return 0;
}
