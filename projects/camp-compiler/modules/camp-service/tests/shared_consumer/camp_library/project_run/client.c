#include "camp.h"

#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

struct Tracker {
    CampAllocator *methods;
    unsigned live;
};

static void * tracked_alloc(void *ctx, uintptr_t size)
{
    struct Tracker *tracker = ctx;
    void *memory = malloc(size);
    if (memory != NULL)
        ++tracker->live;
    return memory;
}

static void * tracked_realloc(void *ctx, void *memory, uintptr_t size)
{
    if (memory == NULL)
        return tracked_alloc(ctx, size);
    return realloc(memory, size);
}

static void tracked_free(void *ctx, void *memory)
{
    struct Tracker *tracker = ctx;
    if (memory != NULL)
        --tracker->live;
    free(memory);
}

struct Log {
    char text[16];
    unsigned calls;
};

static uint8_t capture(void *context, const char *record, uintptr_t length)
{
    struct Log *log = context;
    if (length >= sizeof log->text)
        return 0;
    memcpy(log->text, record, length);
    log->text[length] = 0;
    ++log->calls;
    return 1;
}

static int run_case(CampCompilerService *service, const char *path, int64_t expected, const char *record,
    struct Tracker *tracker)
{
    CampCompilerDiagnosticSet *diagnostics = NULL;
    CampOperationStatus status;
    CampProject *project = Camp_openProject(service, path, strlen(path), NULL, &status, &diagnostics, &tracker->methods);
    if (project == NULL || status != CampOperationStatus_OK || diagnostics != NULL)
        return 1;
    char executable[] = "project-run-client";
    char argument[] = "alpha";
    void *command[] = {executable, argument};
    struct Log log = {{0}, 0};
    CampInterpretedRunResult result = CampProject_runInterpreted(project, command, 2, 0,
        record == NULL ? NULL : capture, &log, &diagnostics, &tracker->methods);
    if (record == NULL) {
        CampProject_destroy(project);
        if (result.status == CampOperationStatus_OK || diagnostics == NULL || CampCompilerDiagnosticSet_count(diagnostics) == 0)
            return 2;
        CampCompilerDiagnosticSet_destroy(diagnostics);
        return 0;
    }
    if (result.status != CampOperationStatus_OK || diagnostics != NULL || result.exitCode != expected
        || log.calls != 1 || strcmp(log.text, record) != 0) {
        CampProject_destroy(project);
        fprintf(stderr, "%s: result %u, exit %lld, diagnostic %u, log %s\n", path, result.status,
            (long long)result.exitCode, result.runtimeDiagnostic, log.text);
        return 3;
    }
    CampMetadataArtifact *artifact = CampProject_compilePortableModule(project, NULL, 0,
        &status, &diagnostics, &tracker->methods);
    CampProject_destroy(project);
    if (artifact == NULL || status != CampOperationStatus_OK || diagnostics != NULL)
        return 4;
    log = (struct Log){{0}, 0};
    result = CampCompilerService_runPortableImage(service, CampMetadataArtifact_getImage(artifact), path, strlen(path),
        NULL, 0, command, 2, 1, 0, capture, &log, &tracker->methods);
    CampMetadataArtifact_destroy(artifact);
    if (result.status != CampOperationStatus_OK || result.exitCode != expected
        || log.calls != 1 || strcmp(log.text, record) != 0) {
        fprintf(stderr, "%s portable: status %u, exit %lld, diagnostic %u, log %s\n", path, result.status,
            (long long)result.exitCode, result.runtimeDiagnostic, log.text);
        return 6;
    }
    return 0;
}

int main(void)
{
    CampAllocator methods = {tracked_alloc, tracked_realloc, tracked_free};
    struct Tracker tracker = {&methods, 0};
    CampOperationStatus status;
    CampCompilerService *service = CampCompilerService_begin((CampServiceOptions){0}, &status, &tracker.methods);
    if (service == NULL || status != CampOperationStatus_OK)
        return 1;
    int result = run_case(service, "arguments.campbuild", 2, "2", &tracker);
    if (result == 0)
        result = run_case(service, "void-main.campbuild", 0, "17", &tracker);
    if (result == 0)
        result = run_case(service, "bad.campbuild", 0, NULL, &tracker);
    CampCompilerService_destroy(service);
    if (result == 0 && tracker.live != 0)
        return 5;
    if (result == 0)
        puts("shared Camp: arguments, void main, callback output and retained diagnostics passed");
    return result;
}
