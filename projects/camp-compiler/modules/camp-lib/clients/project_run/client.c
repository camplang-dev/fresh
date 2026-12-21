#include "camp.h"

#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

struct Tracker {
    CampAllocator *methods;
    unsigned live;
    unsigned allocations_left;
    unsigned denied;
    int limit_allocations;
};

static int allow_allocation(struct Tracker *tracker)
{
    if (!tracker->limit_allocations)
        return 1;
    if (tracker->allocations_left != 0) {
        --tracker->allocations_left;
        return 1;
    }
    ++tracker->denied;
    return 0;
}

static void * tracked_alloc(void *ctx, uintptr_t size)
{
    struct Tracker *tracker = ctx;
    if (!allow_allocation(tracker))
        return NULL;
    void *memory = malloc(size);
    if (memory != NULL)
        ++tracker->live;
    return memory;
}

static void * tracked_realloc(void *ctx, void *memory, uintptr_t size)
{
    if (memory == NULL)
        return tracked_alloc(ctx, size);
    if (!allow_allocation(ctx))
        return NULL;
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

static CampBuildInput build_input(const char *path, const char *text, CampBuildInputKind kind)
{
    return (CampBuildInput){(void *)path, strlen(path), (void *)text, strlen(text), kind};
}

static CampProject *open_transient(CampCompilerService *service, const char *source,
    CampOperationStatus *status, CampCompilerDiagnosticSet **diagnostics, struct Tracker *tracker)
{
    const char root[] = "request/app.campbuild";
    CampBuildInput inputs[] = {
        build_input(root, "--nostdlib\nsrc/main.camp\n", CampBuildInputKind_MANIFEST),
        build_input("request/src/main.camp", source, CampBuildInputKind_SOURCE),
    };
    return Camp_openInputs(service, "request", 7, root, strlen(root), inputs, 2, NULL,
        status, diagnostics, &tracker->methods);
}

static int check_transient_requests(CampCompilerService *service, struct Tracker *tracker)
{
    const char source[] = "extern void __intrinsic_log_string(string value); "
        "public int main() { __intrinsic_log_string(\"hello\"); return 42; }";
    CampCompilerDiagnosticSet *diagnostics = NULL;
    CampOperationStatus status;
    CampProject *project = open_transient(service, source, &status, &diagnostics, tracker);
    if (project == NULL || status != CampOperationStatus_OK || diagnostics != NULL)
        return 7;
    struct Log log = {{0}, 0};
    CampInterpretedRunResult result = CampProject_runInterpreted(project, NULL, 0, 0,
        capture, &log, &diagnostics, &tracker->methods);
    CampProject_destroy(project);
    if (result.status != CampOperationStatus_OK || diagnostics != NULL || result.exitCode != 42
        || log.calls != 1 || strcmp(log.text, "hello") != 0)
        return 8;

    const char *failures[] = {
        "public int main() { return missing; }",
        "scoped(a, c) int* choose(int* a, int* b, int* c) => b; "
        "public int main() { int value = 0; return *choose(&value, &value, &value); }",
    };
    for (size_t index = 0; index < sizeof failures / sizeof failures[0]; ++index) {
        project = open_transient(service, failures[index], &status, &diagnostics, tracker);
        if (project == NULL || status != CampOperationStatus_OK || diagnostics != NULL)
            return 9;
        result = CampProject_runInterpreted(project, NULL, 0, 0, NULL, NULL, &diagnostics, &tracker->methods);
        CampProject_destroy(project);
        CampCompilerDiagnostic diagnostic;
        int valid = result.status != CampOperationStatus_OK && diagnostics != NULL
            && CampCompilerDiagnosticSet_count(diagnostics) > 0
            && CampCompilerDiagnosticSet_read(diagnostics, 0, &diagnostic)
            && diagnostic.code != CampCompilerDiagnosticCode_NONE;
        if (valid && index == 1) {
            const char suggestion[] = "scoped(a, c, b)";
            const char message[] = "This return keeps data from 'b', but the result names only 'a' and 'c'. "
                "Write 'scoped(a, c, b)' on the result.";
            char text[256];
            uint32_t length;
            valid = CampCompilerDiagnosticSet_count(diagnostics) == 1
                && diagnostic.code == CampCompilerDiagnosticCode_SEMANTIC_LIFETIME_RESULT_ANCHOR
                && diagnostic.argumentCount == 3
                && diagnostic.thirdArgument.textLength == sizeof suggestion - 1
                && memcmp(diagnostic.thirdArgument.text, suggestion, sizeof suggestion - 1) == 0
                && CampCompilerDiagnosticSet_format(diagnostics, 0, text, sizeof text, &length)
                    == CampOperationStatus_OK
                && length == sizeof message - 1 && memcmp(text, message, length) == 0;
        }
        CampCompilerDiagnosticSet_destroy(diagnostics);
        diagnostics = NULL;
        if (!valid)
            return 10 + (int)index;
    }

    const char root[] = "request/app.campbuild";
    const char nested[] = "request/nested.campbuild";
    CampBuildInput inputs[] = {
        build_input(root, "@nested.campbuild", CampBuildInputKind_MANIFEST),
        build_input(nested, "@missing.campbuild", CampBuildInputKind_RESPONSE),
    };
    project = Camp_openInputs(service, "request", 7, root, strlen(root), inputs, 2, NULL,
        &status, &diagnostics, &tracker->methods);
    CampCompilerDiagnostic missing, include;
    char path[64];
    uintptr_t length;
    int valid = project == NULL && status != CampOperationStatus_OK && diagnostics != NULL
        && CampCompilerDiagnosticSet_count(diagnostics) == 2
        && CampCompilerDiagnosticSet_read(diagnostics, 0, &missing)
        && missing.code == CampCompilerDiagnosticCode_BUILD_RESPONSE_MISSING_INPUT
        && CampCompilerDiagnosticSet_copyPath(diagnostics, missing.primary.document, path, sizeof path, &length)
            == CampOperationStatus_OK
        && length == sizeof nested - 1 && memcmp(path, nested, length) == 0
        && CampCompilerDiagnosticSet_read(diagnostics, 1, &include)
        && include.code == CampCompilerDiagnosticCode_BUILD_RESPONSE_INCLUDED_FROM;
    if (project != NULL)
        CampProject_destroy(project);
    if (diagnostics != NULL)
        CampCompilerDiagnosticSet_destroy(diagnostics);
    return valid ? 0 : 12;
}

static int check_metadata_parity(CampCompilerService *service, struct Tracker *tracker)
{
    const char source_path[] = "metadata.camp";
    const char artifact_path[] = "metadata-cli.wir";
    FILE *file = fopen(source_path, "rb");
    if (file == NULL)
        return 13;
    uint8_t source[128];
    size_t source_length = fread(source, 1, sizeof source, file);
    int complete = feof(file) && !ferror(file) && source_length != 0;
    if (fclose(file) != 0 || !complete)
        return 13;

    CampOperationStatus status;
    CampCompilerDiagnosticSet *diagnostics = NULL;
    CampSourceAnalysis *analysis = CampCompilerService_analyzeSourceSnapshot(service, source_path,
        sizeof source_path - 1, source, source_length, &status, &diagnostics, &tracker->methods);
    int analyzed = analysis != NULL && status == CampOperationStatus_OK && diagnostics == NULL;
    if (diagnostics != NULL)
        CampCompilerDiagnosticSet_destroy(diagnostics);
    CampMetadataArtifact *direct = analyzed ? CampSourceAnalysis_metadata(analysis, source_path,
        sizeof source_path - 1, &status, &tracker->methods) : NULL;
    if (analysis != NULL)
        CampSourceAnalysis_destroy(analysis);
    if (direct == NULL || status != CampOperationStatus_OK) {
        if (direct != NULL)
            CampMetadataArtifact_destroy(direct);
        return 14;
    }

    uintptr_t direct_length;
    const uint8_t *direct_bytes = WstnWirModuleImage_getBytes(CampMetadataArtifact_getImage(direct), &direct_length);
    uint8_t *emitted_bytes = malloc(direct_length);
    file = fopen(artifact_path, "rb");
    int same = file != NULL && direct_bytes != NULL && emitted_bytes != NULL && direct_length != 0
        && fread(emitted_bytes, 1, direct_length, file) == direct_length && fgetc(file) == EOF && !ferror(file)
        && memcmp(direct_bytes, emitted_bytes, direct_length) == 0;
    if (file != NULL && fclose(file) != 0)
        same = 0;
    free(emitted_bytes);
    if (!same)
        fprintf(stderr, "CLI metadata does not match the %" PRIuPTR " bytes emitted by the shared library\n", direct_length);
    CampMetadataArtifact_destroy(direct);
    return same ? 0 : 15;
}

enum ProjectOwner { OWNER_SERVICE, OWNER_PROJECT, OWNER_ANALYSIS };

static int check_release_order(struct Tracker *tracker, const enum ProjectOwner order[3])
{
    static const char manifest[] = "arguments.campbuild";
    static const char source[] = "arguments.camp";
    unsigned initial = tracker->live;
    CampOperationStatus status;
    CampCompilerDiagnosticSet *diagnostics = NULL;
    CampCompilerService *service = CampCompilerService_begin((CampServiceOptions){0}, &status, &tracker->methods);
    CampProject *project = NULL;
    CampProjectAnalysis *analysis = NULL;
    int result = 16;
    if (service == NULL || status != CampOperationStatus_OK)
        goto cleanup;
    project = Camp_openProject(service, manifest, sizeof manifest - 1, NULL, &status, &diagnostics, &tracker->methods);
    if (project == NULL || status != CampOperationStatus_OK || diagnostics != NULL)
        goto cleanup;
    CampProjectRevision revision = CampProject_revision(project);
    analysis = CampProject_analyze(project, &status, &diagnostics, &tracker->methods);
    if (analysis == NULL || status != CampOperationStatus_OK || diagnostics != NULL)
        goto cleanup;
    CampDocumentId document = CampProjectAnalysis_sourceDocumentForPath(analysis, source, sizeof source - 1, &tracker->methods);
    if (document == 0)
        goto cleanup;
    for (unsigned index = 0; index < 3; ++index) {
        switch (order[index]) {
        case OWNER_SERVICE:
            CampCompilerService_destroy(service);
            service = NULL;
            break;
        case OWNER_PROJECT:
            CampProject_destroy(project);
            project = NULL;
            break;
        case OWNER_ANALYSIS:
            CampProjectAnalysis_destroy(analysis);
            analysis = NULL;
            break;
        }
        if ((project != NULL && CampProject_revision(project) != revision)
            || (analysis != NULL && CampProjectAnalysis_sourceDocumentForPath(
                analysis, source, sizeof source - 1, &tracker->methods) != document))
            goto cleanup;
    }
    result = 0;

cleanup:
    if (analysis != NULL)
        CampProjectAnalysis_destroy(analysis);
    if (project != NULL)
        CampProject_destroy(project);
    if (service != NULL)
        CampCompilerService_destroy(service);
    if (diagnostics != NULL)
        CampCompilerDiagnosticSet_destroy(diagnostics);
    return tracker->live == initial ? result : 17;
}

static int check_release_orders(struct Tracker *tracker)
{
    static const enum ProjectOwner orders[][3] = {
        {OWNER_SERVICE, OWNER_PROJECT, OWNER_ANALYSIS}, {OWNER_SERVICE, OWNER_ANALYSIS, OWNER_PROJECT},
        {OWNER_PROJECT, OWNER_SERVICE, OWNER_ANALYSIS}, {OWNER_PROJECT, OWNER_ANALYSIS, OWNER_SERVICE},
        {OWNER_ANALYSIS, OWNER_SERVICE, OWNER_PROJECT}, {OWNER_ANALYSIS, OWNER_PROJECT, OWNER_SERVICE}
    };
    for (size_t index = 0; index < sizeof orders / sizeof orders[0]; ++index) {
        int result = check_release_order(tracker, orders[index]);
        if (result != 0) {
            fprintf(stderr, "project owner release order %zu failed with %d\n", index, result);
            return result;
        }
    }
    return 0;
}

static int check_allocation_failures(struct Tracker *tracker)
{
    static const enum ProjectOwner order[3] = {OWNER_SERVICE, OWNER_PROJECT, OWNER_ANALYSIS};
    for (unsigned allowed = 0; allowed < 8; ++allowed) {
        tracker->allocations_left = allowed;
        tracker->denied = 0;
        tracker->limit_allocations = 1;
        int result = check_release_order(tracker, order);
        tracker->limit_allocations = 0;
        if (tracker->denied == 0 || (result != 0 && result != 16)) {
            fprintf(stderr, "allocation failure after %u successful calls left outcome %d\n", allowed, result);
            return 18;
        }
    }
    return 0;
}

static int check_request_cancellation(struct Tracker *tracker)
{
    unsigned initial = tracker->live;
    CampRequestCancellation *request = CampRequestCancellation_begin(&tracker->methods);
    if (request == NULL)
        return 19;
    if (CampRequestCancellation_getCancelled(request)) {
        CampRequestCancellation_destroy(request);
        return 19;
    }
    CampRequestCancellation_requestCancellation(request);
    CampRequestCancellation_requestCancellation(request);
    int cancelled = CampRequestCancellation_getCancelled(request);
    CampRequestCancellation_destroy(request);
    return cancelled && tracker->live == initial ? 0 : 19;
}

int main(void)
{
    CampAllocator methods = {tracked_alloc, tracked_realloc, tracked_free};
    struct Tracker tracker = {.methods = &methods};
    CampOperationStatus status;
    CampCompilerService *service = CampCompilerService_begin((CampServiceOptions){0}, &status, &tracker.methods);
    if (service == NULL || status != CampOperationStatus_OK)
        return 1;
    /* The CLI emits metadata as the first request on a newly opened service. */
    int result = check_metadata_parity(service, &tracker);
    if (result == 0)
        result = run_case(service, "arguments.campbuild", 2, "2", &tracker);
    if (result == 0)
        result = run_case(service, "void-main.campbuild", 0, "17", &tracker);
    if (result == 0)
        result = run_case(service, "bad.campbuild", 0, NULL, &tracker);
    if (result == 0)
        result = check_transient_requests(service, &tracker);
    if (result == 0)
        result = check_release_orders(&tracker);
    if (result == 0)
        result = check_allocation_failures(&tracker);
    if (result == 0)
        result = check_request_cancellation(&tracker);
    CampCompilerService_destroy(service);
    if (result == 0 && tracker.live != 0)
        return 5;
    if (result == 0)
        puts("shared Camp: arguments, void main, transient inputs, callback output, retained diagnostics and metadata parity passed");
    return result;
}
