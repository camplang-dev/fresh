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

int main(int argc, char **argv)
{
    if (argc != 2)
        return 1;
    CampAllocator methods = {allocate, resize, release};
    struct Tracker project_memory = {&methods, 0}, program_memory = {&methods, 0}, session_memory = {&methods, 0};
    CampServiceOptions options = {CampServiceProfile_IDE_BASIC, 0, NULL, 0};
    CampOperationStatus status;
    CampCompilerDiagnosticSet *diagnostics = NULL;
    CampCompilerService *service = CampCompilerService_begin(options, &status, &project_memory.methods);
    if (service == NULL || status != CampOperationStatus_OK)
        return 2;
    CampProject *project = Camp_openProject(service, argv[1], strlen(argv[1]), NULL, &status, &diagnostics,
        &project_memory.methods);
    CampCompilerService_destroy(service);
    if (project == NULL || status != CampOperationStatus_OK || diagnostics != NULL)
        return 3;
    const char source[] = "project/src/main.camp";
    const char edit[] = "public int add() {\n    int value = 35;\n    return value + 2;\n}\n"
                        "export int main() {\n    return add();\n}\n";
    CampDocumentId document;
    char logical[128];
    uintptr_t logical_length;
    if (CampProject_setText(project, source, strlen(source), edit, strlen(edit), 1, &document)
            != CampOperationStatus_OK || document == 0 ||
        CampProject_pathOf(project, document, logical, sizeof logical, &logical_length) != CampOperationStatus_OK) {
        fprintf(stderr, "missing project document %s\n", source);
        return 10;
    }
    CampDebugProgram *program = CampProject_prepareDebug(project, &status, &diagnostics, &program_memory.methods);
    if (program == NULL || status != CampOperationStatus_OK || diagnostics != NULL)
        return 4;
    CampProject_destroy(project);
    if (project_memory.live != 0)
        return 5;
    CampDebugSession *session = CampDebugProgram_openSession(program, &status, &session_memory.methods);
    CampDebugProgram_destroy(program);
    if (session == NULL || status != CampOperationStatus_OK)
        return 6;
    CampDebugBreakpoint breakpoint = CampDebugSession_addBreakpoint(session, document, 3);
    if (breakpoint.status != CampOperationStatus_OK || breakpoint.identifier == 0) {
        fprintf(stderr, "could not bind breakpoint (%d, id %u)\n", (int)breakpoint.status, breakpoint.identifier);
        return 11;
    }
    char path[128];
    uintptr_t required;
    if (CampDebugSession_copyDocumentPath(session, document, path, sizeof path, &required) != CampOperationStatus_OK
        || required != logical_length || memcmp(path, logical, required) != 0)
        return 12;
    CampCharWriter writer = {0};
    CampDebugStop start = CampDebugSession_advance(session, CampDebugAdvance_START, writer, NULL, &session_memory.methods);
    if (start.status != CampOperationStatus_OK || start.reason != CampDebugStopReason_BREAKPOINT ||
        start.line != 3 || start.document != document || start.identifier == 0) {
        fprintf(stderr, "unexpected stop (%d, reason %d, line %u, document %u, id %u)\n", (int)start.status,
            (int)start.reason, start.line, (unsigned)start.document, start.identifier);
        return 13;
    }
    CampDebugFrame frames[4];
    uint32_t count, total;
    if (CampDebugSession_readFrames(session, start.identifier, 0, frames, 4, &count, &total, &session_memory.methods)
        != CampOperationStatus_OK || count != 2 || total != 2 || frames[0].line != 3 ||
        frames[0].document != document || frames[1].document != document) {
        fprintf(stderr, "unexpected frames (%u of %u)\n", count, total);
        return 14;
    }
    CampDebugVariable variables[4];
    CampDebugVariableValue value;
    if (CampDebugSession_readVariables(session, start.identifier, 0, 0, variables, 4,
            &count, &total, &session_memory.methods) != CampOperationStatus_OK || count != 1 || total != 1
        || variables[0].parameter || variables[0].nameLength != 5) {
        fprintf(stderr, "unexpected variable count or metadata (%u of %u)\n", count, total);
        return 20;
    }
    uint32_t variable = variables[0].identifier;
    char name[5];
    if (CampDebugSession_copyVariableName(session, start.identifier, 0, variable, name, sizeof name,
            &required, &session_memory.methods) != CampOperationStatus_OK
        || required != sizeof name || memcmp(name, "value", sizeof name) != 0)
        return 21;
    char type[32];
    if (CampDebugSession_copyVariableType(session, start.identifier, 0, variable, type, sizeof type,
            &required, &session_memory.methods) != CampOperationStatus_OK
        || required != 3 || memcmp(type, "int", 3) != 0) {
        fprintf(stderr, "variable type of length %lu: %.*s\n", (unsigned long)required,
            required <= sizeof type ? (int)required : 0, type);
        return 24;
    }
    CampOperationStatus value_status = CampDebugSession_readVariableValue(session, start.identifier, 0,
        variable, &value, &session_memory.methods);
    if (value_status != CampOperationStatus_OK || value.availability != CampDebugVariableAvailability_AVAILABLE
        || !value.hasBytes || value.bits != 35) {
        fprintf(stderr, "variable status %d availability %d size %lu value %llu\n",
            (int)value_status, (int)value.availability, (unsigned long)value.byteSize,
            (unsigned long long)value.bits);
        return 22;
    }
    CampDebugExpressionResult expression;
    const char sum[] = "value * 2 + 7";
    if (CampDebugSession_evaluate(session, start.identifier, 0, sum, strlen(sum), &expression,
            &session_memory.methods) != CampOperationStatus_OK || expression.status != CampDebugEvaluationStatus_OK
        || expression.value.kind != CampDebugScalarKind_INT || expression.value.bits != 77) {
        fprintf(stderr, "arithmetic status %d, value %lld\n", (int)expression.status, (long long)expression.value.bits);
        return 25;
    }
    const char divide[] = "value / 0";
    if (CampDebugSession_evaluate(session, start.identifier, 0, divide, strlen(divide), &expression,
            &session_memory.methods) != CampOperationStatus_OK || expression.status != CampDebugEvaluationStatus_DIVIDE_BY_ZERO)
        return 26;
    const char missing[] = "unknown";
    if (CampDebugSession_evaluate(session, start.identifier, 0, missing, strlen(missing), &expression,
            &session_memory.methods) != CampOperationStatus_OK || expression.status != CampDebugEvaluationStatus_UNKNOWN_NAME)
        return 27;
    const char assignment[] = "value = 100";
    if (CampDebugSession_evaluate(session, start.identifier, 0, assignment, strlen(assignment), &expression,
            &session_memory.methods) != CampOperationStatus_OK || expression.status != CampDebugEvaluationStatus_SIDE_EFFECT)
        return 28;
    const char call[] = "false && add()";
    if (CampDebugSession_evaluate(session, start.identifier, 0, call, strlen(call), &expression,
            &session_memory.methods) != CampOperationStatus_OK || expression.status != CampDebugEvaluationStatus_SIDE_EFFECT)
        return 29;
    if (!CampDebugSession_removeBreakpoint(session, breakpoint.identifier))
        return 15;
    CampDebugStop end = CampDebugSession_advance(session, CampDebugAdvance_CONTINUE, writer, NULL, &session_memory.methods);
    if (end.status != CampOperationStatus_OK || end.reason != CampDebugStopReason_RETURNED || end.returnValue != 37)
        return 16;
    if (CampDebugSession_readFrames(session, start.identifier, 0, frames, 4, &count, &total, &session_memory.methods)
        != CampOperationStatus_STALE)
        return 17;
    if (CampDebugSession_readVariableValue(session, start.identifier, 0, variable, &value,
            &session_memory.methods) != CampOperationStatus_STALE)
        return 23;
    if (CampDebugSession_evaluate(session, start.identifier, 0, sum, strlen(sum), &expression,
            &session_memory.methods) != CampOperationStatus_STALE)
        return 30;
    CampDebugSession_destroy(session);
    return program_memory.live == 0 && session_memory.live == 0 ? 0 : 9;
}
