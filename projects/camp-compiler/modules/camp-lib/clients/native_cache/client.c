#include "camp.h"
#include "waystone.h"

#include <stdlib.h>
#include <string.h>

struct Tracker {
    CampAllocator *methods;
    unsigned live;
};

static void *allocate(void *context, uintptr_t bytes)
{
    struct Tracker *tracker = context;
    void *memory = malloc(bytes);
    if (memory != NULL)
        ++tracker->live;
    return memory;
}

static void *resize(void *context, void *memory, uintptr_t bytes)
{
    return memory == NULL ? allocate(context, bytes) : realloc(memory, bytes);
}

static void release(void *context, void *memory)
{
    struct Tracker *tracker = context;
    if (memory != NULL)
        --tracker->live;
    free(memory);
}

#include <stdio.h>

static int check_source(char *source, const char *path, long expected, int invalid)
{
    CampAllocator methods = {allocate, resize, release};
    struct Tracker service_memory = {&methods, 0};
    struct Tracker result_memory = {&methods, 0};
    char manifest[] = "--nostdlib\n--artifact exec\nsrc/main.camp\n";
    char build_path[] = "work/app.campbuild";
    char source_path[] = "work/src/main.camp";
    CampBuildInput documents[] = {
        {build_path, sizeof build_path - 1, (const uint8_t *)manifest, sizeof manifest - 1, CampBuildInputKind_MANIFEST},
        {source_path, sizeof source_path - 1, (const uint8_t *)source, strlen(source), CampBuildInputKind_SOURCE}
    };
    CampServiceOptions options = {CampServiceProfile_IDE_BASIC, 0, NULL, 0};
    CampOperationStatus status;
    CampCompilerService *service = CampCompilerService_begin(options, &status, &service_memory.methods);
    if (service == NULL || status != CampOperationStatus_OK)
        return 1;
    CampCompilerDiagnosticSet *diagnostics = NULL;
    CampProject *project = Camp_openInputs(service, "work", 4, build_path, sizeof build_path - 1,
        documents, sizeof documents / sizeof documents[0], NULL, &status, &diagnostics, &service_memory.methods);
    if (project == NULL || status != CampOperationStatus_OK || diagnostics != NULL)
        return 2;
    CampBuildOptions *build = CampCompilerService_newBuildOptions(service, &result_memory.methods);
    CampCompilerService_destroy(service);
    if (build == NULL
        || CampBuildOptions_setOutput(build, path, strlen(path)) != CampOperationStatus_OK
        || CampBuildOptions_setProfile(build, CampBuildProfile_RELEASE) != CampOperationStatus_OK)
        return 3;
    CampBuildOptions_setRebuild(build, getenv("CAMP_TEST_REFRESH_NATIVE_OBJECTS") != NULL);
    CampBuildResult *result = CampProject_build(project, build, &status, &result_memory.methods);
    CampBuildOptions_destroy(build);
    CampProject_destroy(project);
    if (result == NULL)
        return 4;
    if (invalid)
    {
        CampCompilerDiagnostic diagnostic;
        const CampCompilerDiagnosticSet *errors = CampBuildResult_diagnostics(result);
        if (status == CampOperationStatus_OK || CampBuildResult_succeeded(result) || errors == NULL
            || !CampCompilerDiagnosticSet_read(errors, 0, &diagnostic)
            || diagnostic.code != CampCompilerDiagnosticCode_ENTRY_INVALID)
            return 5;
    }
    else
    {
        const WstnWirModuleImage *image = CampBuildResult_getRootImage(result);
        if (status != CampOperationStatus_OK || !CampBuildResult_succeeded(result)
            || image == NULL)
        {
            uintptr_t needed = 0;
            const char *detail = CampBuildResult_toolchainDetail(result, &needed);
            fprintf(stderr, "build status %d: %.*s\n", (int)status, (int)needed, detail);
            return 6;
        }
        uintptr_t image_length = 0;
        const uint8_t *image_bytes = WstnWirModuleImage_getBytes(image, &image_length);
        if (image_bytes == NULL || image_length == 0)
            return 9;
        int code = -1;
        void *args[] = { "spaces & shell-like text", "", "a\"b" };
        if (CampBuildResult_run(result, args, 3, &code, &result_memory.methods) != CampOperationStatus_OK
            || code != expected)
            return 7;
    }
    CampBuildResult_destroy(result);
    /* The build result retains the service core until the result is destroyed. */
    if (service_memory.live != 0)
        return 4;
    return result_memory.live == 0 ? 0 : 8;
}

int main(void)
{
    const char *path = "out/native app";
    int status = check_source(
        "const int LEFT = 12; struct Pair { int a; int b; } "
        "export int main() { Pair p = { LEFT, 25 }; return p.a + p.b; }", path, 37, 0);
    if (status != 0)
        return status;
    status = check_source("export char main() { return 'x'; }", path, 0, 1);
    if (status != 0)
        return 10 + status;
    status = check_source("export void main() {}", "out/native-void", 0, 0);
    return status == 0 ? 0 : 20 + status;
}
