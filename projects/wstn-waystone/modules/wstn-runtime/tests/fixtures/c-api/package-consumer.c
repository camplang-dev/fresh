#include "package.h"
#include "peer.h"
#include <stdio.h>

#define CHECK(condition) do { if (!(condition)) { fprintf(stderr, "package check failed at %d\n", __LINE__); return 1; } } while (0)

static int32_t host_abs(int32_t value) { return value + 30; }
static unsigned callback_calls;
static int32_t host_callback(int32_t (*callback)(int32_t)) { callback_calls++; return callback(7); }

int main(void)
{
    WstnRuntimeImport imports[] = {
        {"abs", (void (*)(void))host_abs, "i32(i32)"},
        {"use_callback", (void (*)(void))host_callback, "i32(^i32(i32))"}
    };
    WstnRuntimeOptions options = {0};
    WstnRuntime *first = NULL, *second = NULL, *peer = NULL;
    int32_t value = 99;
    CHECK(image_open(NULL, &first) == WSTN_RUNTIME_IMPORT_NOT_FOUND && first == NULL);
    options.imports = imports;
    options.importCount = 2;
    CHECK(image_open(&options, &first) == 0);
    CHECK(image_open(&options, &second) == 0);
    CHECK(peer_open(&options, &peer) == 0);
    CHECK(member_entry(first, &value) == 0 && value == 37);
    CHECK(member_entry(first, &value) == 0 && value == 37);
    value = 99;
#if defined(_M_IX86) || defined(__i386__)
    CHECK(member_withCallback(first, &value) == WSTN_RUNTIME_UNSUPPORTED_NATIVE_SIGNATURE && value == 99);
    CHECK(image_last_error(first) == WSTN_RUNTIME_UNSUPPORTED_NATIVE_SIGNATURE && callback_calls == 0);
#else
    CHECK(member_withCallback(first, &value) == 0 && value == 14 && callback_calls == 1);
#endif
    CHECK(member_next(first, &value) == 0 && value == 1);
    CHECK(member_next(first, &value) == 0 && value == 2);
    CHECK(member_next(second, &value) == 0 && value == 1);
    value = 99;
    CHECK(member_divide(first, 0, &value) == WSTN_RUNTIME_DIVIDE_BY_ZERO && value == 99);
    CHECK(image_last_error(first) == WSTN_RUNTIME_DIVIDE_BY_ZERO);
    CHECK(image_last_error(second) == 0);
    CHECK(member_next(first, &value) == 0 && value == 3 && image_last_error(first) == 0);
    value = 99;
#if defined(_M_IX86) || defined(__i386__)
    CHECK(member_withCallbackTrap(first, &value) == WSTN_RUNTIME_UNSUPPORTED_NATIVE_SIGNATURE && value == 99);
    CHECK(image_last_error(first) == WSTN_RUNTIME_UNSUPPORTED_NATIVE_SIGNATURE && callback_calls == 0);
#else
    /* The runtime reports a trapped synchronous callback as a failed native invocation. */
    CHECK(member_withCallbackTrap(first, &value) == WSTN_RUNTIME_NATIVE_INVOCATION_FAILED && value == 99);
    CHECK(image_last_error(first) == WSTN_RUNTIME_NATIVE_INVOCATION_FAILED);
#endif
    CHECK(member_next(first, NULL) == WSTN_RUNTIME_INVALID_ARGUMENT);
    CHECK(image_last_error(first) == WSTN_RUNTIME_INVALID_ARGUMENT);
    CHECK(member_next(first, &value) == 0 && value == 4 && image_last_error(first) == 0);
    CHECK(member_reset(first) == 0);
    CHECK(member_next(first, &value) == 0 && value == 1);
    image_close(first);
    image_close(second);
    peer_close(peer);
    image_close(NULL);
    return 0;
}
