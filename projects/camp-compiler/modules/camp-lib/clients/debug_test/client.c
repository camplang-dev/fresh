#include <stdio.h>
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

static uintptr_t print_record(void *context, const char *text, uintptr_t length, CampIoError *error)
{
    (void)context;
    *error = CampIoError_OK;
    return fwrite(text, 1, length, stdout);
}

int main(void)
{
    CampAllocator methods = {allocate, resize, release};
    struct Tracker project_memory = {&methods, 0}, program_memory = {&methods, 0}, session_memory = {&methods, 0};
    CampServiceOptions options = {CampServiceProfile_IDE_BASIC, 0, NULL, 0};
    CampOperationStatus status;
    CampCompilerDiagnosticSet *diagnostics = NULL;
    CampCompilerService *service = CampCompilerService_begin(options, &status, &project_memory.methods);
    if (service == NULL || status != CampOperationStatus_OK)
        return 2;
    const char build_path[] = "project/app.campbuild";
    CampProject *project = Camp_openProject(service, build_path, strlen(build_path), NULL, &status, &diagnostics,
        &project_memory.methods);
    CampCompilerService_destroy(service);
    if (project == NULL || status != CampOperationStatus_OK || diagnostics != NULL)
        return 3;
    const char source[] = "project/src/main.camp";
    CampDocumentId document;
    FILE *stream = fopen(source, "r");
    if (stream == NULL)
        return 4;
    char text[4096];
    size_t length = fread(text, 1, sizeof text, stream);
    fclose(stream);
    if (CampProject_setText(project, source, strlen(source), text, length, 1, &document) != CampOperationStatus_OK ||
        document == 0)
        return 5;
    const char *invalid[] = {"Fixture::unknown", "Fixture::skipped"};
    const CampOperationStatus expected[] = {CampOperationStatus_NOT_FOUND, CampOperationStatus_INCOMPATIBLE};
    for (size_t i = 0; i < sizeof invalid / sizeof invalid[0]; ++i) {
        CampDebugProgram *bad = CampProject_prepareDebugTest(project, invalid[i], strlen(invalid[i]), &status,
            &diagnostics, &program_memory.methods);
        if (bad != NULL || status != expected[i] || diagnostics == NULL ||
            CampCompilerDiagnosticSet_count(diagnostics) == 0) {
            fprintf(stderr, "invalid test %s status %d\n", invalid[i], (int)status);
            return 6;
        }
        CampCompilerDiagnosticSet_destroy(diagnostics);
        diagnostics = NULL;
    }
    const char chosen[] = "Fixture::chosen";
    CampDebugProgram *program = CampProject_prepareDebugTest(project, chosen, strlen(chosen), &status, &diagnostics,
        &program_memory.methods);
    if (program == NULL || status != CampOperationStatus_OK || diagnostics != NULL) {
        fprintf(stderr, "prepare status %d\n", (int)status);
        if (diagnostics != NULL) {
            for (uint32_t i = 0; i < CampCompilerDiagnosticSet_count(diagnostics); i++) {
                CampCompilerDiagnostic row;
                if (!CampCompilerDiagnosticSet_read(diagnostics, i, &row))
                    continue;
                char detail[1024];
                uint32_t needed = 0;
                CampCompilerDiagnosticSet_format(diagnostics, i, detail, sizeof detail, &needed);
                fprintf(stderr, "%.*s\n", (int)needed, detail);
            }
        }
        return 7;
    }
    const char other[] = "Fixture::other";
    CampDebugProgram *candidate = CampProject_prepareDebugTest(project, other, strlen(other), &status, &diagnostics,
        &program_memory.methods);
    if (candidate == NULL || status != CampOperationStatus_OK || diagnostics != NULL)
        return 8;
    CampProject_destroy(project);
    if (project_memory.live != 0)
        return 9;
    CampDebugSession *session = CampDebugProgram_openSession(program, &status, &session_memory.methods);
    CampDebugProgram_destroy(program);
    if (session == NULL || status != CampOperationStatus_OK) {
        fprintf(stderr, "open session status %d\n", (int)status);
        return 10;
    }
    CampDebugReplacement replacement = CampDebugSession_replaceCode(session, candidate, NULL, 0);
    CampDebugProgram_destroy(candidate);
    if (replacement.status != CampDebugReplacementStatus_INVALID_CANDIDATE)
        return 11;
    CampDebugBreakpoint breakpoint = CampDebugSession_addBreakpoint(session, document, 8);
    if (breakpoint.status != CampOperationStatus_OK || breakpoint.identifier == 0)
        return 12;
    CampDebugStop stop = CampDebugSession_advance(session, CampDebugAdvance_START, print_record, NULL,
        &session_memory.methods);
    if (stop.status != CampOperationStatus_OK || stop.reason != CampDebugStopReason_BREAKPOINT ||
        stop.document != document || stop.line != 8) {
        fprintf(stderr, "start status %d reason %d line %u\n", (int)stop.status, (int)stop.reason, stop.line);
        return 13;
    }
    const char expression[] = "value + 3";
    CampDebugExpressionResult evaluation;
    if (CampDebugSession_evaluate(session, stop.identifier, 0, expression, strlen(expression), &evaluation,
            &session_memory.methods) != CampOperationStatus_OK || evaluation.status != CampDebugEvaluationStatus_OK ||
        evaluation.value.bits != 37)
        return 14;
    /* A host with one thread runs in slices: the first one ends in the called function, and becomes a pause. */
    CampDebugSession_limitSlice(session, 1);
    CampDebugStop sliced = CampDebugSession_advance(session, CampDebugAdvance_CONTINUE, print_record, NULL,
        &session_memory.methods);
    if (sliced.reason != CampDebugStopReason_SLICE || !CampDebugSession_requestPause(session))
        return 17;
    /* A step goes on across the slices that interrupt it. */
    CampDebugStop stepped = CampDebugSession_stepSource(session, CampDebugAdvance_STEP_OUT, print_record, NULL,
        &session_memory.methods);
    unsigned slices = 0;
    while (stepped.reason == CampDebugStopReason_SLICE && slices < 100000) {
        ++slices;
        stepped = CampDebugSession_advance(session, CampDebugAdvance_CONTINUE, print_record, NULL,
            &session_memory.methods);
    }
    if (slices == 0 || stepped.reason != CampDebugStopReason_STEP || stepped.document != document ||
        CampDebugSession_requestPause(session)) {
        fprintf(stderr, "step status %d reason %d line %u slices %u\n", (int)stepped.status, (int)stepped.reason,
            stepped.line, slices);
        return 18;
    }
    CampDebugSession_limitSlice(session, 0);
    CampDebugStop end = CampDebugSession_advance(session, CampDebugAdvance_CONTINUE, print_record, NULL,
        &session_memory.methods);
    if (end.status != CampOperationStatus_OK || end.reason != CampDebugStopReason_RETURNED || end.returnValue != 0) {
        fprintf(stderr, "end status %d reason %d value %lld\n", (int)end.status,
            (int)end.reason, (long long)end.returnValue);
        return 15;
    }
    CampDebugSession_destroy(session);
    return program_memory.live == 0 && session_memory.live == 0 ? 0 : 16;
}
