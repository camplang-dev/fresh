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

/* Goes on from the end of each slice, which leaves the step that it interrupted in progress. */
static CampDebugStop finish_slices(CampDebugSession *session, CampDebugStop stop, CampCharWriter writer,
    unsigned *slices, CampAllocator **allocator)
{
    while (stop.status == CampOperationStatus_OK && stop.reason == CampDebugStopReason_SLICE && *slices < 100000) {
        ++*slices;
        stop = CampDebugSession_advance(session, CampDebugAdvance_CONTINUE, writer, NULL, allocator);
    }
    return stop;
}

static int check_filtered_instruction_step(CampProject *project, const char *source, CampAllocator **allocator,
    uint64_t slice)
{
    const char edit[] = "int helper(int input)\n{\n    int value = input + 1;\n    return value;\n}\n"
                        "export int main()\n{\n    int before = 1;\n    int result = helper(before);\n    return result;\n}\n";
    CampDocumentId document;
    if (CampProject_setText(project, source, strlen(source), edit, sizeof edit - 1, slice == 0 ? 2 : 3, &document)
        != CampOperationStatus_OK)
        return 41;
    CampOperationStatus status;
    CampCompilerDiagnosticSet *diagnostics = NULL;
    CampDebugProgram *program = CampProject_prepareDebug(project, &status, &diagnostics, allocator);
    if (program == NULL || status != CampOperationStatus_OK || diagnostics != NULL)
        return 42;
    CampDebugSession *session = CampDebugProgram_openSession(program, &status, allocator);
    CampDebugProgram_destroy(program);
    if (session == NULL || status != CampOperationStatus_OK)
        return 43;
    CampDebugBreakpoint first = CampDebugSession_addStatementBreakpoint(session, document, 8);
    CampDebugBreakpoint logpoint = CampDebugSession_addStatementBreakpoint(session, document, 9);
    CampDebugBreakpoint inner = CampDebugSession_addStatementBreakpoint(session, document, 3);
    CampDebugEvaluationStatus problem;
    const char message[] = "before={before}";
    const char inner_message[] = "input={input}";
    if (first.status != CampOperationStatus_OK || logpoint.status != CampOperationStatus_OK ||
        inner.status != CampOperationStatus_OK ||
        CampDebugSession_configureBreakpoint(session, logpoint.identifier, NULL, 0, 0, 1,
            message, sizeof message - 1, &problem) != CampOperationStatus_OK || problem != CampDebugEvaluationStatus_OK ||
        CampDebugSession_configureBreakpoint(session, inner.identifier, NULL, 0, 0, 1,
            inner_message, sizeof inner_message - 1, &problem) != CampOperationStatus_OK || problem != CampDebugEvaluationStatus_OK)
        return 44;
    CampCharWriter writer = {0};
    unsigned slices = 0;
    CampDebugSession_limitSlice(session, slice);
    CampDebugStop stop = CampDebugSession_advance(session, CampDebugAdvance_START, writer, NULL, allocator);
    stop = finish_slices(session, stop, writer, &slices, allocator);
    if (stop.status != CampOperationStatus_OK || stop.reason != CampDebugStopReason_BREAKPOINT || stop.line != 8)
        return 45;
    int observed = 0;
    for (unsigned index = 0; index < 200 && observed < 2; ++index) {
        CampDebugAdvance step = observed == 0 ? CampDebugAdvance_STEP_IN : CampDebugAdvance_STEP_OVER;
        stop = CampDebugSession_advance(session, step, writer, NULL, allocator);
        stop = finish_slices(session, stop, writer, &slices, allocator);
        if (stop.status != CampOperationStatus_OK || stop.reason != CampDebugStopReason_STEP ||
            CampDebugSession_stopBreakpoint(session, stop.identifier) != 0)
            return 46;
        char output[64];
        uintptr_t length = 0;
        if (CampDebugSession_takeBreakpointLog(session, output, sizeof output, &length) != CampOperationStatus_OK)
            return 47;
        if (length != 0) {
            const char expected_first[] = "before=1\n";
            const char expected_inner[] = "input=1\n";
            if (observed == 0) {
                if (stop.line != 9 || length != sizeof expected_first - 1 || memcmp(output, expected_first, length) != 0)
                    return 48;
            } else {
                CampDebugFrame frames[4];
                uint32_t count, total;
                if (length != sizeof expected_inner - 1 || memcmp(output, expected_inner, length) != 0 ||
                    CampDebugSession_readFrames(session, stop.identifier, 0, frames, 4, &count, &total, allocator)
                        != CampOperationStatus_OK || count != 1)
                    return 48;
            }
            ++observed;
        }
    }
    CampDebugSession_destroy(session);
    if (slice != 0 && slices == 0)
        return 50;
    return observed == 2 ? 0 : 49;
}

static int check_structured_expressions(CampProject *project, const char *source, CampAllocator **allocator)
{
    const char edit[] =
        "struct Pair { int first; int second; }\n"
        "struct Box { Pair pair; fixed int[3] values; bool flag; }\n"
        "export int main() {\n"
        "    Box box = default;\n"
        "    box.pair.first = 4;\n"
        "    box.pair.second = 9;\n"
        "    box.values[1] = 7;\n"
        "    box.flag = true;\n"
        "    long wide = 5000000000;\n"
        "    double ratio = 2.5;\n"
        "    uint count = 7;\n"
        "    int total = box.pair.first + box.pair.second;\n"
        "    Box* link = &box;\n"
        "    return total;\n"
        "}\n";
    CampOperationStatus status;
    CampDocumentId document;
    if (CampProject_setText(project, source, strlen(source), edit, sizeof edit - 1, 1, &document)
        != CampOperationStatus_OK || document == 0)
        return 31;
    CampCompilerDiagnosticSet *diagnostics = NULL;
    CampDebugProgram *program = CampProject_prepareDebug(project, &status, &diagnostics, allocator);
    if (program == NULL || status != CampOperationStatus_OK || diagnostics != NULL)
        return 32;
    CampDebugSession *session = CampDebugProgram_openSession(program, &status, allocator);
    CampDebugProgram_destroy(program);
    if (session == NULL || status != CampOperationStatus_OK)
        return 33;
    CampDebugBreakpoint breakpoint = CampDebugSession_addBreakpoint(session, document, 14);
    if (breakpoint.status != CampOperationStatus_OK || breakpoint.identifier == 0)
        return 34;
    CampCharWriter writer = {0};
    CampDebugStop stop = CampDebugSession_advance(session, CampDebugAdvance_START, writer, NULL, allocator);
    if (stop.status != CampOperationStatus_OK || stop.reason != CampDebugStopReason_BREAKPOINT || stop.line != 14)
        return 35;

    static const struct {
        const char *text;
        CampDebugScalarKind kind;
        int64_t bits;
    } values[] = {
        {"total", CampDebugScalarKind_INT, 13},
        {"box.pair.first + box.pair.second", CampDebugScalarKind_INT, 13},
        {"box.values[1] * 2", CampDebugScalarKind_INT, 14},
        {"link.pair.second", CampDebugScalarKind_INT, 9},
        {"(*link).pair.first", CampDebugScalarKind_INT, 4},
        {"link == null", CampDebugScalarKind_BOOL, 0},
        {"wide + 1", CampDebugScalarKind_LONG, 5000000001LL},
        {"count - 8", CampDebugScalarKind_LONG, -1},
        {"count + 1u", CampDebugScalarKind_UINT, 8},
        {"(int)ratio", CampDebugScalarKind_INT, 2},
        {"ratio > 2", CampDebugScalarKind_BOOL, 1},
        {"box.flag && total == 13", CampDebugScalarKind_BOOL, 1},
        {"!box.flag || total < 0", CampDebugScalarKind_BOOL, 0},
        {"box.flag ? 1 : 2", CampDebugScalarKind_INT, 1},
        {"-total", CampDebugScalarKind_INT, -13},
        {"7 / 2 + 1 << 2", CampDebugScalarKind_INT, 16},
        {"2 + 3 * 4", CampDebugScalarKind_INT, 14},
        {"(2 + 3) * 4", CampDebugScalarKind_INT, 20},
        {"0x10 | 1", CampDebugScalarKind_INT, 17},
    };
    static const struct {
        const char *text;
        CampDebugEvaluationStatus status;
    } failures[] = {
        {"total = 3", CampDebugEvaluationStatus_SIDE_EFFECT},
        {"total++", CampDebugEvaluationStatus_SIDE_EFFECT},
        {"--total", CampDebugEvaluationStatus_SIDE_EFFECT},
        {"box.pair.first = 1", CampDebugEvaluationStatus_SIDE_EFFECT},
        {"main()", CampDebugEvaluationStatus_SIDE_EFFECT},
        {"new Pair()", CampDebugEvaluationStatus_SIDE_EFFECT},
        {"1 + (total += 2)", CampDebugEvaluationStatus_SIDE_EFFECT},
        {"false ? (total = 1) : 2", CampDebugEvaluationStatus_SIDE_EFFECT},
        {"&box", CampDebugEvaluationStatus_UNSUPPORTED},
        {"\"text\"", CampDebugEvaluationStatus_UNSUPPORTED},
        {"nothing", CampDebugEvaluationStatus_UNKNOWN_NAME},
        {"box.nothing", CampDebugEvaluationStatus_UNKNOWN_NAME},
        {"box + 1", CampDebugEvaluationStatus_TYPE_ERROR},
        {"box.flag + 1", CampDebugEvaluationStatus_TYPE_ERROR},
        {"total / 0", CampDebugEvaluationStatus_DIVIDE_BY_ZERO},
        {"box.values[3]", CampDebugEvaluationStatus_OUT_OF_RANGE},
        {"box.values[-1]", CampDebugEvaluationStatus_OUT_OF_RANGE},
        {"1 +", CampDebugEvaluationStatus_SYNTAX_ERROR},
        {"", CampDebugEvaluationStatus_SYNTAX_ERROR},
        {"1; 2", CampDebugEvaluationStatus_SYNTAX_ERROR},
        {"1); (2", CampDebugEvaluationStatus_SYNTAX_ERROR},
    };
    CampDebugExpressionResult expression = {0};
    int failed = 0;
    for (size_t index = 0; index < sizeof values / sizeof values[0]; ++index) {
        const char *text = values[index].text;
        status = CampDebugSession_evaluate(session, stop.identifier, 0, text, strlen(text), &expression, allocator);
        if (status != CampOperationStatus_OK || expression.status != CampDebugEvaluationStatus_OK
            || expression.value.kind != values[index].kind || (int64_t)expression.value.bits != values[index].bits) {
            fprintf(stderr, "expression %s: status %d/%d, kind %d, value %lld\n", text,
                (int)status, (int)expression.status, (int)expression.value.kind, (long long)expression.value.bits);
            failed = 1;
        }
    }
    for (size_t index = 0; index < sizeof failures / sizeof failures[0]; ++index) {
        const char *text = failures[index].text;
        status = CampDebugSession_evaluate(session, stop.identifier, 0, text, strlen(text), &expression, allocator);
        if (status != CampOperationStatus_OK || expression.status != failures[index].status) {
            fprintf(stderr, "expression %s: status %d/%d, expected evaluation status %d\n", text,
                (int)status, (int)expression.status, (int)failures[index].status);
            failed = 1;
        }
    }
    CampDebugStop done = CampDebugSession_advance(session, CampDebugAdvance_CONTINUE, writer, NULL, allocator);
    CampDebugSession_destroy(session);
    if (done.status != CampOperationStatus_OK || done.reason != CampDebugStopReason_RETURNED || done.returnValue != 13)
        return 36;
    return failed ? 37 : 0;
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
    int structured = check_structured_expressions(project, source, &session_memory.methods);
    if (structured != 0)
        return structured;
    int stepping = check_filtered_instruction_step(project, source, &session_memory.methods, 0);
    if (stepping != 0)
        return stepping;
    /* The same steps, each interrupted by slices, still end where they did. */
    stepping = check_filtered_instruction_step(project, source, &session_memory.methods, 1);
    if (stepping != 0)
        return stepping;
    const char edit[] = "public int add() {\n    int value = 35;\n    return value + 2;\n}\n"
                        "export int main() {\n    return add();\n}\n";
    CampDocumentId document;
    char logical[128];
    uintptr_t logical_length;
    if (CampProject_setText(project, source, strlen(source), edit, strlen(edit), 4, &document)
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
