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


static const char first[] =
	"struct Pair { int left; int right; } Pair shared = { .left = 4, .right = 6 }; "
    "public int value() {\n    int oldValue = 35 + shared.left - 4;\n    return oldValue;\n}\n"
    "export int main() {\n    int before = value();\n    return before + value();\n}\n";

static const char second[] =
	"struct Pair { int left; int right; } Pair shared = { .left = 4, .right = 6 }; "
    "public int value() {\n\n    int newValue = 7 + shared.left - 4;\n    return newValue;\n}\n"
    "export int main() {\n    int before = value();\n    return before + value();\n}\n";

static const char incompatible[] =
	"struct Pair { int left; int right; } Pair shared = { .left = 4, .right = 6 }; "
    "public int value() {\n    return 7;\n}\n"
    "public int extra() => 9;\n"
    "export int main() {\n    int before = value();\n    return before + value() + extra();\n}\n";

static CampDebugProgram *prepare(CampProject *project, const char *source, uint64_t version,
    CampDocumentId *document, struct Tracker *memory)
{
    const char path[] = "project/src/main.camp";
    if (CampProject_setText(project, path, strlen(path), source, strlen(source), version, document)
        != CampOperationStatus_OK)
        return NULL;
    CampOperationStatus status;
    CampCompilerDiagnosticSet *diagnostics = NULL;
    CampDebugProgram *program = CampProject_prepareDebug(project, &status, &diagnostics, &memory->methods);
    if (status != CampOperationStatus_OK || diagnostics != NULL) {
        fprintf(stderr, "prepare revision %llu status %d\n", (unsigned long long)version, (int)status);
        CampCompilerDiagnosticSet_destroy(diagnostics);
        return NULL;
    }
    return program;
}

int main(int argc, char **argv)
{
    if (argc != 2)
        return 1;
    CampAllocator methods = {allocate, resize, release};
    struct Tracker project_memory = {&methods, 0}, initial_memory = {&methods, 0}, candidate_memory = {&methods, 0};
    struct Tracker session_memory = {&methods, 0};
    CampOperationStatus status;
    CampServiceOptions options = {CampServiceProfile_IDE_BASIC, 0, NULL, 0};
    CampCompilerService *service = CampCompilerService_begin(options, &status, &project_memory.methods);
    if (service == NULL || status != CampOperationStatus_OK)
        return 2;
    CampCompilerDiagnosticSet *diagnostics = NULL;
    CampProject *project = Camp_openProject(service, argv[1], strlen(argv[1]), NULL, &status,
        &diagnostics, &project_memory.methods);
    CampCompilerService_destroy(service);
    if (project == NULL || status != CampOperationStatus_OK || diagnostics != NULL)
        return 3;
    CampDocumentId document;
    CampDebugProgram *program = prepare(project, first, 1, &document, &initial_memory);
    if (program == NULL)
        return 4;
    CampDebugSession *session = CampDebugProgram_openSession(program, &status, &session_memory.methods);
    CampDebugProgram_destroy(program);
    if (session == NULL || status != CampOperationStatus_OK)
        return 5;
    CampDebugBreakpoint breakpoint = CampDebugSession_addBreakpoint(session, document, 3);
    if (breakpoint.status != CampOperationStatus_OK)
        return 6;
    CampCharWriter writer = {0};
    CampDebugStop stop = CampDebugSession_advance(session, CampDebugAdvance_START, writer, NULL, &session_memory.methods);
    if (stop.status != CampOperationStatus_OK || stop.reason != CampDebugStopReason_BREAKPOINT
        || stop.identifier == 0 || stop.generation != 1)
        return 7;
    CampDebugExpressionResult evaluated;
    const char aggregate_expression[] = "shared";
    CampOperationStatus aggregate_status = CampDebugSession_evaluate(session, stop.identifier, 0, aggregate_expression,
        strlen(aggregate_expression), &evaluated, &session_memory.methods);
    if (aggregate_status != CampOperationStatus_OK || evaluated.status != CampDebugEvaluationStatus_OK
        || evaluated.aggregate == 0) {
        fprintf(stderr, "aggregate status %d, evaluation %d, id %u\n", (int)aggregate_status,
            (int)evaluated.status, evaluated.aggregate);
        return 24;
    }
    uint32_t old_aggregate = evaluated.aggregate;
    CampDebugProgram *bad = prepare(project, incompatible, 2, &document, &candidate_memory);
    if (bad == NULL)
        return 8;
    CampDebugReplacementIssue issues[8];
    CampDebugReplacement invalid = CampDebugSession_replaceCode(session, bad, issues, 8);
    CampDebugProgram_destroy(bad);
    if (invalid.status != CampDebugReplacementStatus_RESTART_REQUIRED || invalid.generation != 1
        || invalid.issueCount == 0 || candidate_memory.live != 0) {
        fprintf(stderr, "invalid status %d generation %u issues %u\n", (int)invalid.status,
            invalid.generation, invalid.issueCount);
        return 9;
    }
    CampDebugProgram *candidate = prepare(project, second, 3, &document, &candidate_memory);
    if (candidate == NULL)
        return 10;
    CampDebugReplacement changed = CampDebugSession_replaceCode(session, candidate, issues, 8);
    if (changed.status != CampDebugReplacementStatus_REPLACED || changed.previousGeneration != 1
        || changed.generation != 2 || changed.replacedFunctions == 0) {
        fprintf(stderr, "changed status %d generations %u %u issues %u\n", (int)changed.status,
            changed.previousGeneration, changed.generation, changed.issueCount);
        return 11;
    }
    CampDebugValueInfo old_value;
    uint32_t child = 0;
    char name[64], type[64];
    if (CampDebugSession_readEvaluatedPath(session, stop.identifier, old_aggregate, &child, 1,
            name, sizeof name, type, sizeof type, &old_value, &session_memory.methods) != CampOperationStatus_NOT_FOUND)
        return 25;
    CampDebugReplacement again = CampDebugSession_replaceCode(session, candidate, issues, 8);
    CampDebugProgram_destroy(candidate);
    CampProject_destroy(project);
    /* The session retains the accepted candidate's lookup for the new generation. */
    if (again.status != CampDebugReplacementStatus_NO_CHANGE || again.generation != 2
        || project_memory.live != 0 || candidate_memory.live == 0) {
        fprintf(stderr, "repeat replacement: status %d, generation %u, project allocations %u, candidate allocations %u\n",
            (int)again.status, again.generation, project_memory.live, candidate_memory.live);
        return 12;
    }
    CampDebugFrame frames[4];
    uint32_t count, total;
    if (CampDebugSession_readFrames(session, stop.identifier, 0, frames, 4, &count, &total, &session_memory.methods)
        != CampOperationStatus_OK || count != 2 || frames[0].generation != 1 || frames[0].line != 3)
        return 13;
    const char old_expression[] = "oldValue + 1";
    if (CampDebugSession_evaluate(session, stop.identifier, 0, old_expression, strlen(old_expression),
            &evaluated, &session_memory.methods) != CampOperationStatus_OK ||
        evaluated.status != CampDebugEvaluationStatus_OK || evaluated.value.bits != 36)
        return 20;
    CampDebugBreakpoint new_breakpoint = CampDebugSession_addBreakpoint(session, document, 4);
    if (new_breakpoint.status != CampOperationStatus_OK)
        return 14;
    CampDebugStop rebound = CampDebugSession_advance(session, CampDebugAdvance_CONTINUE, writer, NULL, &session_memory.methods);
    if (rebound.status != CampOperationStatus_OK || rebound.reason != CampDebugStopReason_BREAKPOINT
        || rebound.generation != 2 || rebound.line != 3)
        return 23;
    CampDebugStop updated = CampDebugSession_advance(session, CampDebugAdvance_CONTINUE, writer, NULL, &session_memory.methods);
    if (updated.status != CampOperationStatus_OK || updated.reason != CampDebugStopReason_BREAKPOINT
        || updated.generation != 2 || updated.line != 4 || updated.document != document) {
        fprintf(stderr, "updated status %d reason %d generation %u line %u\n", (int)updated.status,
            (int)updated.reason, updated.generation, updated.line);
        return 17;
    }
    if (CampDebugSession_readFrames(session, updated.identifier, 0, frames, 4, &count, &total, &session_memory.methods)
        != CampOperationStatus_OK || count != 2 || frames[0].generation != 2 || frames[0].line != 4
        || frames[1].generation != 1)
        return 18;
    const char new_expression[] = "newValue + 1";
    if (CampDebugSession_evaluate(session, updated.identifier, 0, new_expression, strlen(new_expression),
            &evaluated, &session_memory.methods) != CampOperationStatus_OK ||
        evaluated.status != CampDebugEvaluationStatus_OK || evaluated.value.bits != 8)
        return 21;
    if (CampDebugSession_evaluate(session, updated.identifier, 0, old_expression, strlen(old_expression),
            &evaluated, &session_memory.methods) != CampOperationStatus_OK ||
        evaluated.status != CampDebugEvaluationStatus_UNKNOWN_NAME)
        return 22;
    if (!CampDebugSession_removeBreakpoint(session, breakpoint.identifier)
        || !CampDebugSession_removeBreakpoint(session, new_breakpoint.identifier))
        return 19;
    CampDebugStop end = CampDebugSession_advance(session, CampDebugAdvance_CONTINUE, writer, NULL, &session_memory.methods);
    if (end.status != CampOperationStatus_OK || end.reason != CampDebugStopReason_RETURNED || end.returnValue != 42) {
        fprintf(stderr, "ended status %d reason %d value %lld\n", (int)end.status,
            (int)end.reason, (long long)end.returnValue);
        return 15;
    }
    CampDebugSession_destroy(session);
    return initial_memory.live == 0 && candidate_memory.live == 0 && session_memory.live == 0 ? 0 : 16;
}
